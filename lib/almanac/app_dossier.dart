import 'link_vault.dart';
import 'signal_keys.dart';

// ============================================================
// APP DOSSIER — single facade for app-wide constants
// ============================================================
// Identity strings live here in plaintext (they are public
// anyway). Everything sensitive resolves lazily through the
// masked resolvers in link_vault.dart / signal_keys.dart.
// ============================================================

class AppDossier {
  AppDossier._();

  /// Play Store package name — must equal android applicationId.
  static const String bundleId = 'com.chaosjest.jesterchaos';

  /// Same value as [bundleId] on Android.
  static const String storeId = 'com.chaosjest.jesterchaos';

  /// Human-facing app name.
  static const String displayName = 'Chaos Jesters';

  /// App Store numeric id — iOS only, unused on Android.
  static const String storeNumericId = '';

  /// Public legal/help pages (also linked from the game menu).
  static const String privacyUrl =
      'https://chaosjesters.com/privacy-policy.html';
  static const String supportUrl = 'https://chaosjesters.com/support.html';

  /// Verdict endpoint (masked) — decides portal vs game.
  static String get verdictEndpoint => resolveVerdictEndpoint();

  /// Attribution dev key (masked).
  static String get attributionKey => resolveAttributionKey();

  /// Messaging sender number (masked).
  static String get messagingNumber => resolveMessagingNumber();

  /// How long to hide the push promo after a Skip / silent deny (3 days).
  static const Duration promoCooldown = Duration(days: 3);

  /// Delay before re-pulling attribution when the first callback lies
  /// with af_status == "Organic".
  static const Duration organicRecheckDelay = Duration(seconds: 5);

  /// Hard ceiling on the verdict request round trip.
  static const Duration verdictTimeout = Duration(seconds: 15);
}
