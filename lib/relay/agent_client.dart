import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../cipher/scrambler.dart';
import '../env/runtime_config.dart';

// ------------------------------------------------------------------
// AgentClient — every outbound request (and the portal WebView) share
// one User-Agent modelled on the real handset. A generic Dart UA would
// stand out to the backend and attribution networks.
//
// The browser build fragment is veiled; the rest of the UA is built
// from live device facts. The identity suffix (appid/appname) is
// appended per the operator's UA spec so portal traffic stays
// consistent with the config request.
// ------------------------------------------------------------------

// Veiled Chrome build fragment (e.g. "132.0.6834.163").
const List<int> _buildFragment = <int>[
  0x5b, 0xfe, 0xe5, 0xe8, 0x98, 0x3e, 0x68, 0x6e,
  0xaa, 0xad, 0x81, 0xa4, 0x42, 0xdc,
];

String get _chromeBuild =>
    _buildFragment.isEmpty ? '132.0.6834.163' : unveil(_buildFragment);

class AgentClient extends http.BaseClient {
  AgentClient._();

  static final AgentClient instance = AgentClient._();

  final http.Client _delegate = http.Client();
  String _agent = 'Mozilla/5.0';

  String get agent => _agent;

  /// Resolve the device-flavoured User-Agent once, before runApp.
  Future<void> prime() async {
    final identity =
        ' appid/${RuntimeConfig.packageId} appname/${RuntimeConfig.agentTag}';
    try {
      final probe = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final a = await probe.androidInfo;
        final build = a.display.isNotEmpty ? a.display : a.id;
        // a.version.release is the user-facing OS version ("14"), whereas
        // sdkInt is the API level ("34") and does not belong in a UA string.
        final release =
            a.version.release.isNotEmpty ? a.version.release : '${a.version.sdkInt}';
        _agent = 'Mozilla/5.0 (Linux; Android $release; '
            '${a.brand} ${a.model} Build/$build) '
            'AppleWebKit/537.36 (KHTML, like Gecko) '
            'Chrome/$_chromeBuild Mobile Safari/537.36$identity';
      } else {
        final i = await probe.iosInfo;
        final ver = i.systemVersion.replaceAll('.', '_');
        _agent = 'Mozilla/5.0 (iPhone; CPU iPhone OS $ver like Mac OS X) '
            'AppleWebKit/537.36 (KHTML, like Gecko) '
            'Version/${i.systemVersion} Mobile/15E148 Safari/537.36$identity';
      }
    } catch (_) {
      _agent = 'Mozilla/5.0 (Linux; Android 14; Pixel 8 Build/UD1A.230803.041) '
          'AppleWebKit/537.36 (KHTML, like Gecko) '
          'Chrome/$_chromeBuild Mobile Safari/537.36$identity';
    }
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => _agent);
    return _delegate.send(request);
  }

  @override
  void close() => _delegate.close();
}
