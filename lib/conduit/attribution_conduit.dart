import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';

import '../almanac/app_dossier.dart';
import '../almanac/signal_keys.dart';
import 'agent_client.dart';

// ============================================================
// ATTRIBUTION CONDUIT — AppsFlyer install attribution
// ============================================================
// Collects install attribution + deep-link data and folds it,
// together with device-side fields, into the body POSTed to the
// verdict endpoint. The backend reads that body to decide portal
// vs game routing.
//
// False-organic guard: AppsFlyer occasionally fires the first
// conversion callback with af_status == "Organic" even for paid
// installs. When that happens we wait, then re-pull the truth via
// the GCD endpoint and prefer that result.
//
// Attribution fields are forwarded verbatim — never filtered or
// renamed — because the backend depends on the full set.
// ============================================================

class AttributionConduit {
  AppsflyerSdk? _sdk;

  Map<String, dynamic> _install = {};
  Map<String, dynamic> _deepLink = {};
  Map<String, dynamic> _appOpen = {};

  final Completer<void> _installReady = Completer<void>();
  final Completer<void> _deepLinkReady = Completer<void>();

  bool _booted = false;

  Future<void> boot() async {
    if (_booted) return;
    _booted = true;

    final key = AppDossier.attributionKey;
    if (key.isEmpty) {
      // No dev key provisioned yet — let the flow continue immediately
      // instead of stalling on the attribution timeout.
      _settle(_installReady);
      _settle(_deepLinkReady);
      return;
    }

    final options = AppsFlyerOptions(
      afDevKey: key,
      appId: AppDossier.storeNumericId,
      showDebug: kDebugMode,
      timeToWaitForATTUserAuthorization: 10,
    );
    final sdk = AppsflyerSdk(options);
    _sdk = sdk;

    sdk.onInstallConversionData(_onConversion);
    sdk.onAppOpenAttribution(_onAppOpen);
    sdk.onDeepLinking(_onDeepLink);

    await sdk.initSdk(
      registerConversionDataCallback: true,
      registerOnAppOpenAttributionCallback: true,
      registerOnDeepLinkingCallback: true,
    );
  }

  void _onConversion(dynamic data) async {
    final payload = _extractPayload(data);
    if ((payload['af_status'] as String?)?.toLowerCase() == 'organic') {
      await Future.delayed(AppDossier.organicRecheckDelay);
      final fresh = await _repullAttribution();
      _install = fresh ?? payload;
    } else {
      _install = payload;
    }
    _settle(_installReady);
  }

  void _onAppOpen(dynamic data) {
    _appOpen = _extractPayload(data);
  }

  void _onDeepLink(DeepLinkResult result) {
    final click = result.deepLink?.clickEvent;
    if (click != null) {
      _deepLink = Map<String, dynamic>.from(click);
    }
    _settle(_deepLinkReady);
  }

  Map<String, dynamic> _extractPayload(dynamic data) {
    if (data is Map) {
      final inner = data['payload'];
      if (inner is Map) return Map<String, dynamic>.from(inner);
      return Map<String, dynamic>.from(data);
    }
    return <String, dynamic>{};
  }

  /// GCD re-pull when the first callback reports a false organic.
  Future<Map<String, dynamic>?> _repullAttribution() async {
    final uid = await uniqueId();
    if (uid == null) return null;
    final appId = Platform.isIOS ? AppDossier.storeNumericId : AppDossier.bundleId;
    final url = resolveSyncEndpoint(appId, uid);
    if (url.isEmpty) return null;
    try {
      final res = await netAgent.get(
        Uri.parse(url),
        headers: {'authorization': 'Bearer ${AppDossier.attributionKey}'},
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  /// Waits up to [limit] for the first install attribution callback.
  Future<void> awaitInstall({Duration limit = const Duration(seconds: 30)}) {
    return _installReady.future.timeout(limit, onTimeout: () {});
  }

  /// Waits briefly for a deferred deep link to resolve.
  Future<void> awaitDeepLink(
      {Duration limit = const Duration(seconds: 5)}) {
    return _deepLinkReady.future.timeout(limit, onTimeout: () {});
  }

  Future<String?> uniqueId() async {
    final sdk = _sdk;
    if (sdk == null) return null;
    try {
      return await sdk.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  /// Folds attribution + deep link + device fields into the verdict body.
  /// Attribution wins on key clashes; the rest only fill gaps.
  Future<Map<String, dynamic>> assembleBody({
    required String locale,
    String? pushToken,
  }) async {
    final body = <String, dynamic>{}..addAll(_install);
    _deepLink.forEach((k, v) => body.putIfAbsent(k, () => v));
    _appOpen.forEach((k, v) => body.putIfAbsent(k, () => v));

    body['af_id'] = await uniqueId() ?? '';
    body['bundle_id'] = AppDossier.bundleId;
    body['os'] = Platform.isAndroid ? 'Android' : 'iOS';
    body['store_id'] = AppDossier.storeId;
    body['locale'] = locale;

    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
    }
    if (AppDossier.messagingNumber.isNotEmpty) {
      body['firebase_project_id'] = AppDossier.messagingNumber;
    }

    if (kDebugMode) {
      debugPrint('[AttributionConduit] body -> ${jsonEncode(body)}');
    }
    return body;
  }

  void _settle(Completer<void> c) {
    if (!c.isCompleted) c.complete();
  }
}
