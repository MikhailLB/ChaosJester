// ============================================================
// FORGE KEYS — turn plaintext secrets into masked byte lists
// ============================================================
// Mirrors the masking scheme in lib/cipher/mask.dart so the
// lists printed here decode correctly at runtime via unmask().
//
// Usage:
//   1. edit the values in `_secrets` below
//   2. run:  dart run tool/forge_keys.dart
//   3. paste each printed list into the matching almanac file
//
// ALWAYS run with `dart run` — PowerShell integer math overflows
// at 32 bits on Windows and would corrupt the bytes.
// ============================================================

// ignore_for_file: avoid_print

import 'dart:typed_data';

const String _passphrase = 'jstr-ch4os-veil';

Uint8List _buildStream() {
  final seedBytes = _passphrase.codeUnits;
  var hash = 0x811C9DC5;
  for (final b in seedBytes) {
    hash = (hash ^ b) & 0xFFFFFFFF;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  if (hash == 0) hash = 0x1A0A2E;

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

List<int> mask(String text) {
  final raw = text.codeUnits;
  final out = List<int>.filled(raw.length, 0);
  for (var i = 0; i < raw.length; i++) {
    out[i] = raw[i] ^ _stream[i % _stream.length];
  }
  return out;
}

String _format(String label, String value) {
  final bytes = mask(value);
  final rows = <String>[];
  for (var i = 0; i < bytes.length; i += 12) {
    final slice = bytes.sublist(i, (i + 12).clamp(0, bytes.length));
    rows.add('  ${slice.join(', ')},');
  }
  return '// $label  ->  "$value"\nconst <int>[\n${rows.join('\n')}\n];\n';
}

// Fill these in, then re-run. Leave blank to skip.
const Map<String, String> _secrets = {
  'verdict origin': 'https://chaosjesters.com',
  'verdict path': '/config.php',
  'gcd origin': 'https://gcdsdk.appsflyer.com',
  'gcd path': '/install_data/v4.0/',
  'attribution key': '',
  'messaging number': '',
  'chrome fragment': '139.0.0.0',
};

void main() {
  print('// ===== forged masked byte lists =====');
  _secrets.forEach((label, value) {
    if (value.isEmpty) return;
    print(_format(label, value));
  });
}
