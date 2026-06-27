import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../almanac/app_dossier.dart';
import '../ledger/runtime_mode.dart';

// ============================================================
// VAULT KEEPER — persistence for the gray flow
// ============================================================
// Plain prefs hold non-sensitive flags (mode, expiry, promo
// timing). The secure store holds the resolved portal URL and
// any one-shot push URL so they never sit in plaintext prefs.
// ============================================================

class VaultKeeper {
  VaultKeeper({FlutterSecureStorage? secure})
      : _secure = secure ?? const FlutterSecureStorage();

  static const _kMode = 'rt_mode';
  static const _kExpiry = 'portal_valid_until';
  static const _kPromoGate = 'promo_gate_ts';
  static const _kPushAllowed = 'push_allowed';
  static const _kPushHardDenied = 'push_hard_denied';
  static const _kPortalUrl = 'pf_target';
  static const _kPushUrl = 'pf_push';

  final FlutterSecureStorage _secure;
  late final SharedPreferences _prefs;

  Future<void> warmUp() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ---- runtime mode -------------------------------------------------

  RuntimeMode get mode => RuntimeMode.decode(_prefs.getString(_kMode));

  Future<void> rememberMode(RuntimeMode mode) =>
      _prefs.setString(_kMode, mode.encode());

  // ---- portal target (secure) --------------------------------------

  Future<String?> readPortalTarget() => _secure.read(key: _kPortalUrl);

  Future<void> writePortalTarget(String url) =>
      _secure.write(key: _kPortalUrl, value: url);

  // ---- target expiry -----------------------------------------------

  int? get portalExpiry => _prefs.getInt(_kExpiry);

  Future<void> writePortalExpiry(int unixSeconds) =>
      _prefs.setInt(_kExpiry, unixSeconds);

  bool get portalExpired {
    final until = portalExpiry;
    if (until == null) return true;
    return _nowSeconds >= until;
  }

  // ---- push permission state ---------------------------------------

  bool get pushAllowed => _prefs.getBool(_kPushAllowed) ?? false;

  Future<void> setPushAllowed(bool value) =>
      _prefs.setBool(_kPushAllowed, value);

  /// True once the OS-level dialog was dismissed with a denial. Android
  /// will never surface that dialog again, so the promo must stay hidden
  /// forever even after the cooldown elapses.
  bool get pushHardDenied => _prefs.getBool(_kPushHardDenied) ?? false;

  Future<void> markPushHardDenied() =>
      _prefs.setBool(_kPushHardDenied, true);

  Future<void> deferPromo() {
    final until = _nowSeconds + AppDossier.promoCooldown.inSeconds;
    return _prefs.setInt(_kPromoGate, until);
  }

  bool get shouldOfferPromo {
    if (pushAllowed) return false;
    if (pushHardDenied) return false;
    final gate = _prefs.getInt(_kPromoGate);
    if (gate == null) return true;
    return _nowSeconds >= gate;
  }

  // ---- one-shot push URL (secure) ----------------------------------

  Future<void> stashPushUrl(String url) =>
      _secure.write(key: _kPushUrl, value: url);

  Future<String?> takePushUrl() async {
    final url = await _secure.read(key: _kPushUrl);
    if (url != null) await _secure.delete(key: _kPushUrl);
    return url;
  }

  int get _nowSeconds => DateTime.now().millisecondsSinceEpoch ~/ 1000;
}
