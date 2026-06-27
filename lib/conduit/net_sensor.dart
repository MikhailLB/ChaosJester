import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

// ============================================================
// NET SENSOR — connectivity probe
// ============================================================
// VPN, bluetooth and "other" transports count as real links
// (a VPN tunnel is connectivity, not the lack of it). The DNS
// probe waits a generous 7s because genuine offline cases throw
// a SocketException instantly, so the longer window only helps
// slow VPN tunnels and costs nothing on a truly dead network.
// ============================================================

class NetSensor {
  NetSensor({Connectivity? plugin}) : _plugin = plugin ?? Connectivity();

  final Connectivity _plugin;

  static const Set<ConnectivityResult> _live = {
    ConnectivityResult.wifi,
    ConnectivityResult.mobile,
    ConnectivityResult.ethernet,
    ConnectivityResult.vpn,
    ConnectivityResult.bluetooth,
    ConnectivityResult.other,
  };

  static const List<String> _probeHosts = [
    'cloudflare.com',
    'google.com',
  ];

  Future<bool> online() async {
    final transports = await _plugin.checkConnectivity();
    if (!transports.any(_live.contains)) return false;

    for (final host in _probeHosts) {
      try {
        final answer = await InternetAddress.lookup(host)
            .timeout(const Duration(seconds: 7));
        if (answer.isNotEmpty && answer.first.rawAddress.isNotEmpty) {
          return true;
        }
      } on SocketException {
        return false;
      } catch (_) {
        // Try the next host before giving up.
      }
    }
    return false;
  }

  Stream<List<ConnectivityResult>> get transportStream =>
      _plugin.onConnectivityChanged;

  static bool allDown(List<ConnectivityResult> transports) =>
      transports.every((t) => t == ConnectivityResult.none);
}
