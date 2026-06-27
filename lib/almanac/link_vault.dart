import '../cipher/mask.dart';

// ============================================================
// LINK VAULT — masked verdict endpoint
// ============================================================
// The verdict endpoint is the most sensitive string in the
// build: it ties this app to the backend that routes traffic.
// It is stored split into origin + path masked byte lists and
// reassembled at runtime via unmask().
//
// Regenerate after changing the passphrase in cipher/mask.dart:
//   dart run tool/forge_keys.dart
// then paste the printed `origin` / `path` lists below.
// ============================================================

/// Returns the full verdict endpoint, e.g. https://host.tld/route.php
String resolveVerdictEndpoint() {
  // Masked: https://chaosjesters.com
  const origin = <int>[
    242, 186, 12, 174, 67, 90, 45, 199, 216, 55, 227, 199,
    42, 213, 55, 203, 9, 123, 141, 133, 236, 227, 110, 144,
  ];
  // Masked: /config.php
  const path = <int>[
    181, 173, 23, 176, 86, 9, 101, 198, 203, 55, 242,
  ];
  if (origin.isEmpty) return '';
  return unmask(origin) + unmask(path);
}
