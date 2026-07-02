// Offline helper that turns plain secrets into veiled byte lists for the
// gray relay layer. Run with:
//
//   dart run tool/scramble_secrets.dart
//
// Then paste the printed lists into lib/env/gateway_endpoint.dart,
// lib/env/beacon_keys.dart and lib/relay/agent_client.dart.
//
// IMPORTANT: keep `_seedGlyphs` and `_streamLen` in sync with
// lib/cipher/scrambler.dart, otherwise the app cannot reveal them.

import 'dart:typed_data';

const List<int> _seedGlyphs = <int>[
  0x76, 0x6C, 0x63, 0x6E, 0x5F, 0x72, 0x75, 0x6E, 0x39, // "vlcn_run9"
];

const int _streamLen = 24;

Uint8List _buildStream() {
  final stream = Uint8List(_streamLen);
  var acc = 0x811C9DC5;
  for (var i = 0; i < _streamLen; i++) {
    acc ^= _seedGlyphs[i % _seedGlyphs.length];
    acc = (acc * 0x01000193) & 0xFFFFFFFF;
    stream[i] = (acc ^ (acc >> 11) ^ (i * 0x1F + 0x2B)) & 0xFF;
  }
  return stream;
}

final Uint8List _stream = _buildStream();

List<int> _veil(String plain) {
  final bytes = plain.codeUnits;
  return List<int>.generate(
    bytes.length,
    (i) => bytes[i] ^ _stream[i % _stream.length],
  );
}

String _fmt(String label, String plain) {
  final veiled = _veil(plain);
  final hex = veiled.map((b) => '0x${b.toRadixString(16).padLeft(2, '0')}');
  return '// $label  <= "$plain"\nconst <int>[\n  ${hex.join(', ')},\n];\n';
}

void main() {
  // ---- Fill these plaintext values, then run the tool ----
  const verdictHost = 'https://lavvarun.com';
  const verdictPath = '/config.php';

  // Beacon (AppsFlyer) dev key + messaging (Firebase) project number.
  const beaconKey = 'ZNC9pPcFxe8EqXh2HGRio';
  const messagingProject = '835415103849';

  // GCD base used to re-resolve attribution when the first callback is
  // reported as organic.
  const gcdHost = 'https://gcdsdk.appsflyer.com';
  const gcdPath = '/install_data/v4.0/';

  // Browser build fragment injected into the device User-Agent.
  const chromeBuild = '132.0.6834.163';

  final buffer = StringBuffer()
    ..writeln('// ==== gateway_endpoint.dart ====')
    ..writeln(_fmt('verdictHost', verdictHost))
    ..writeln(_fmt('verdictPath', verdictPath))
    ..writeln('// ==== beacon_keys.dart ====')
    ..writeln(_fmt('beaconKey', beaconKey))
    ..writeln(_fmt('messagingProject', messagingProject))
    ..writeln(_fmt('gcdHost', gcdHost))
    ..writeln(_fmt('gcdPath', gcdPath))
    ..writeln('// ==== agent_client.dart ====')
    ..writeln(_fmt('chromeBuild', chromeBuild));

  // ignore: avoid_print
  print(buffer.toString());
}
