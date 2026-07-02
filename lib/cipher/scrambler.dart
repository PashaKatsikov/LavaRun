import 'dart:typed_data';

// ------------------------------------------------------------------
// Scrambler — lightweight byte-stream veil for embedded literals.
//
// Sensitive strings (the verdict endpoint host/path, the beacon dev
// key, the messaging project id, the browser build fragment) are kept
// in the binary as veiled byte lists rather than readable literals.
//
// The keystream is derived with an FNV-1a walk over a project-unique
// seed phrase, then folded with a per-index rotation. This derivation
// is intentionally distinct per project — swap `_seedGlyphs` and the
// whole keystream shifts, producing a fresh set of byte lists.
//
// Regenerate the veiled lists with tool/scramble_secrets.dart after any
// change to `_seedGlyphs`.
// ------------------------------------------------------------------

// Seed phrase glyphs for this title. Change these (and re-run the
// scramble tool) whenever a sibling app must not share a fingerprint.
const List<int> _seedGlyphs = <int>[
  0x76, 0x6C, 0x63, 0x6E, 0x5F, 0x72, 0x75, 0x6E, 0x39, // "vlcn_run9"
];

const int _streamLen = 24;

Uint8List _buildStream() {
  final stream = Uint8List(_streamLen);
  var acc = 0x811C9DC5; // FNV-1a offset basis
  for (var i = 0; i < _streamLen; i++) {
    acc ^= _seedGlyphs[i % _seedGlyphs.length];
    acc = (acc * 0x01000193) & 0xFFFFFFFF; // FNV-1a prime
    stream[i] = (acc ^ (acc >> 11) ^ (i * 0x1F + 0x2B)) & 0xFF;
  }
  return stream;
}

final Uint8List _stream = _buildStream();

/// Reveals a veiled byte list back into its plain string form.
String unveil(List<int> veiled) {
  final out = Uint8List(veiled.length);
  for (var i = 0; i < veiled.length; i++) {
    out[i] = veiled[i] ^ _stream[i % _stream.length];
  }
  return String.fromCharCodes(out);
}
