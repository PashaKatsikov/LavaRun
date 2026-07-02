import '../cipher/scrambler.dart';

// Veiled verdict endpoint. The full POST URL is assembled at call time
// from a host + path pair so neither appears as a readable literal.
// Regenerate with tool/scramble_secrets.dart after any seed change.

const List<int> _host = <int>[
  0x02, 0xb9, 0xa3, 0xb6, 0xdb, 0x2a, 0x71, 0x79, 0xf5, 0xf8,
  0xd9, 0xe3, 0x15, 0x9d, 0x49, 0x35, 0x33, 0xbf, 0xe3, 0xb4,
];

const List<int> _path = <int>[
  0x45, 0xae, 0xb8, 0xa8, 0xce, 0x79, 0x39, 0x78, 0xe9, 0xf1, 0xdf,
];

/// Full verdict endpoint URL (POST target that returns the routing JSON).
String revealVerdictUrl() {
  if (_host.isEmpty) return '';
  return unveil(_host) + unveil(_path);
}
