import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'agent_client.dart';
import 'vault_keeper.dart';

// ============================================================
// SIGNAL RELAY — Firebase messaging + local display
// ============================================================
// Cold-start taps (app was killed) are persisted so the boot
// gate can open them on next launch. Warm taps (background /
// foreground) are delivered live through [onOpenTarget] and are
// deliberately NOT persisted — push targets are one-shot.
// ============================================================

@pragma('vm:entry-point')
Future<void> _backgroundSink(RemoteMessage message) async {
  // The OS renders background notifications; nothing to do here.
}

class SignalRelay {
  SignalRelay(this._vault);

  static const String _channelId = 'chaos_signal_channel';
  static const String _channelName = 'Chaos Jesters Alerts';
  static const String _iconRef = '@drawable/ic_stat_flame';

  final VaultKeeper _vault;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  FirebaseMessaging? _fcm;
  String? _token;
  bool _booted = false;

  /// Live target from a warm tap — the portal loads it without a relaunch.
  void Function(String url)? onOpenTarget;

  /// Fired when FCM rotates the token, so the verdict body can be refreshed.
  void Function(String token)? onTokenRotated;

  String? get token => _token;

  Future<void> boot() async {
    if (_booted) return;
    try {
      await Firebase.initializeApp();
      final fcm = FirebaseMessaging.instance;
      _fcm = fcm;

      FirebaseMessaging.onBackgroundMessage(_backgroundSink);
      await _wireLocal();

      _token = await fcm.getToken();
      fcm.onTokenRefresh.listen((t) {
        _token = t;
        onTokenRotated?.call(t);
      });

      FirebaseMessaging.onMessage.listen(_onForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_onWarmTap);

      final cold = await fcm.getInitialMessage();
      if (cold != null) _onColdTap(cold);

      _booted = true;
    } catch (_) {
      // Firebase not provisioned yet — push stays dormant, app runs on.
    }
  }

  Future<void> _wireLocal() async {
    const androidInit = AndroidInitializationSettings(_iconRef);
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _local.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: (response) {
        final raw = response.payload;
        if (raw == null) return;
        try {
          final data = jsonDecode(raw) as Map<String, dynamic>;
          final url = data['url'] as String?;
          if (url != null && url.isNotEmpty) onOpenTarget?.call(url);
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final androidImpl = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: 'Offers and updates from Chaos Jesters',
          importance: Importance.high,
        ),
      );
    }
  }

  /// Asks for the OS permission. On an explicit denial we set the hard-deny
  /// flag so the promo screen is never shown again (Android won't re-prompt).
  Future<bool> requestPermission() async {
    final fcm = _fcm;
    if (fcm == null) return false;

    final settings = await fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final status = settings.authorizationStatus;
    final granted = status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;

    await _vault.setPushAllowed(granted);
    if (status == AuthorizationStatus.denied) {
      await _vault.markPushHardDenied();
    }
    return granted;
  }

  Future<void> _onForeground(RemoteMessage message) async {
    if (!Platform.isAndroid) return;
    final notification = message.notification;
    if (notification == null) return;

    final imageUrl = notification.android?.imageUrl;
    AndroidNotificationDetails details;

    if (imageUrl != null && imageUrl.isNotEmpty) {
      final bytes = await _fetchImage(imageUrl);
      details = AndroidNotificationDetails(
        _channelId,
        _channelName,
        importance: Importance.high,
        priority: Priority.high,
        icon: _iconRef,
        styleInformation: bytes != null
            ? BigPictureStyleInformation(
                ByteArrayAndroidBitmap(bytes),
                largeIcon:
                    const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
              )
            : null,
      );
    } else {
      details = const AndroidNotificationDetails(
        _channelId,
        _channelName,
        importance: Importance.high,
        priority: Priority.high,
        icon: _iconRef,
      );
    }

    await _local.show(
      notification.hashCode,
      notification.title,
      notification.body,
      NotificationDetails(android: details),
      payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
    );
  }

  // Cold start: persist so the boot gate can consume it.
  void _onColdTap(RemoteMessage message) {
    final url = message.data['url'] as String?;
    if (url != null && url.isNotEmpty) _vault.stashPushUrl(url);
  }

  // Warm tap: hand off live, never persist.
  void _onWarmTap(RemoteMessage message) {
    final url = message.data['url'] as String?;
    if (url != null && url.isNotEmpty) onOpenTarget?.call(url);
  }

  Future<Uint8List?> _fetchImage(String url) async {
    try {
      final res =
          await netAgent.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return res.bodyBytes;
    } catch (_) {}
    return null;
  }
}
