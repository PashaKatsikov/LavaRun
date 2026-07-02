import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

// ------------------------------------------------------------------
// NetProbe — connectivity truth source.
//
// A raw interface signal is not enough (captive portals, dead Wi-Fi),
// so a real reachability answer also performs a DNS lookup. VPN,
// bluetooth and "other" interfaces count as live links, and the DNS
// probe is given a generous window so a slow tunnel is not mistaken
// for an outage.
// ------------------------------------------------------------------

const Set<ConnectivityResult> _liveLinks = {
  ConnectivityResult.wifi,
  ConnectivityResult.mobile,
  ConnectivityResult.ethernet,
  ConnectivityResult.vpn,
  ConnectivityResult.bluetooth,
  ConnectivityResult.other,
};

class NetProbe {
  NetProbe._();

  static final NetProbe instance = NetProbe._();

  final Connectivity _conn = Connectivity();

  Stream<List<ConnectivityResult>> get changes => _conn.onConnectivityChanged;

  /// Whether any interface reports a live link right now (no DNS check).
  Future<bool> hasLiveLink() async {
    final links = await _conn.checkConnectivity();
    return links.any(_liveLinks.contains);
  }

  /// Full reachability answer: a live link plus a successful DNS lookup.
  Future<bool> reachable() async {
    if (!await hasLiveLink()) return false;
    try {
      final answer = await InternetAddress.lookup('cloudflare.com')
          .timeout(const Duration(seconds: 7));
      return answer.isNotEmpty && answer.first.rawAddress.isNotEmpty;
    } on SocketException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
