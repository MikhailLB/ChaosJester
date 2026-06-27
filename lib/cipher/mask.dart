import 'dart:typed_data';

// ============================================================
// MASK — string de-obfuscation for Chaos Jester
// ============================================================
// Sensitive strings (verdict endpoint, attribution dev key,
// messaging sender number, browser version fragments) are kept
// as masked byte lists instead of plain literals so they never
// surface in a `strings`/grep scan of the binary.
//
// Scheme (intentionally different from any sibling project):
//   * A short ASCII passphrase seeds an FNV-1a 32-bit hash.
//   * That hash drives an xorshift32 generator producing a
//     24-byte rolling keystream.
//   * unmask() XORs each input byte against keystream[i % 24].
//
// The masking is symmetric: tool/forge_keys.dart applies the
// exact same XOR to turn plaintext into the byte lists pasted
// into the almanac files.
//
// To re-key this app: change `_passphrase`, then re-run
//   dart run tool/forge_keys.dart
// and paste the freshly printed lists back into the almanac.
// ============================================================

const String _passphrase = 'jstr-ch4os-veil';

Uint8List _buildStream() {
  final seedBytes = _passphrase.codeUnits;

  // FNV-1a 32-bit over the passphrase bytes.
  var hash = 0x811C9DC5;
  for (final b in seedBytes) {
    hash = (hash ^ b) & 0xFFFFFFFF;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  if (hash == 0) hash = 0x1A0A2E; // never seed xorshift with zero

  final stream = Uint8List(24);
  var state = hash;
  for (var i = 0; i < stream.length; i++) {
    state ^= (state << 13) & 0xFFFFFFFF;
    state ^= state >> 17;
    state ^= (state << 5) & 0xFFFFFFFF;
    state &= 0xFFFFFFFF;
    stream[i] = (state ^ (state >> 11)) & 0xFF;
  }
  return stream;
}

final Uint8List _stream = _buildStream();

/// Reverses the masking applied by tool/forge_keys.dart.
/// Returns the original UTF-8 text for a masked byte list.
String unmask(List<int> bytes) {
  if (bytes.isEmpty) return '';
  final raw = Uint8List(bytes.length);
  for (var i = 0; i < bytes.length; i++) {
    raw[i] = bytes[i] ^ _stream[i % _stream.length];
  }
  return String.fromCharCodes(raw);
}
