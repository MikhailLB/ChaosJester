import '../cipher/mask.dart';

// ============================================================
// SIGNAL KEYS — masked attribution + messaging credentials
// ============================================================
// Filled in once the AppsFlyer dev key and Firebase sender
// number are available. Until then the resolvers return empty
// strings and the runtime degrades gracefully (no attribution
// wait, push stays dormant).
//
// To populate:
//   1. put the plaintext values in tool/forge_keys.dart
//   2. run: dart run tool/forge_keys.dart
//   3. paste the printed lists into the consts below
//
// ⚠️ Use `dart run` — never PowerShell loops (32-bit overflow
//    on Windows yields wrong bytes -> "Invalid HTTP header").
// ============================================================

/// AppsFlyer dev key (masked).
String resolveAttributionKey() {
  const masked = <int>[
    223, 154, 12, 137, 126, 1, 78, 145, 201, 108, 211, 242,
    50, 220, 49, 219, 4, 71, 170, 193, 140, 215,
  ];
  if (masked.isEmpty) return '';
  return unmask(masked);
}

/// Firebase project / sender number (masked).
String resolveMessagingNumber() {
  const masked = <int>[
    175, 248, 77, 237, 1, 88, 55, 222, 137, 107, 176, 157,
  ];
  if (masked.isEmpty) return '';
  return unmask(masked);
}

/// Builds the GCD (Get Conversion Data) URL used to re-pull attribution
/// when the first AppsFlyer callback reports a false "Organic" status.
/// Final form: https://gcdsdk.appsflyer.com/install_data/v4.0/{appId}?device_id={id}
/// The dev key travels in the Authorization: Bearer header, not the query.
String resolveSyncEndpoint(String appId, String deviceId) {
  // Masked: https://gcdsdk.appsflyer.com
  const origin = <int>[
    242, 186, 12, 174, 67, 90, 45, 199, 220, 60, 230, 219,
    61, 212, 124, 217, 13, 110, 140, 144, 174, 249, 100, 143,
    180, 173, 23, 179,
  ];
  // Masked: /install_data/v4.0/
  const path = <int>[
    181, 167, 22, 173, 68, 1, 110, 132, 228, 59, 227, 220,
    56, 144, 36, 140, 83, 46, 208,
  ];
  if (origin.isEmpty) return '';
  return '${unmask(origin)}${unmask(path)}$appId?device_id=$deviceId';
}
