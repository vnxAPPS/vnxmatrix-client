// vnxMATRIX: what a phone keeps of the listening settings, whoever set them.
import 'package:fl_clash/models/models.dart';

/// [config] as a phone runs it: only the mixed port, only on the phone itself.
///
/// Redir and TProxy need root, so their bind fails and every reconnect shows
/// the error. The separate HTTP and SOCKS ports repeat the mixed one. With
/// allow-lan, a subscription would open all of them, without a password, to
/// everyone on the same Wi-Fi. A controller reachable from the network would
/// let them switch servers and read the connections.
PatchClashConfig phoneInbound(PatchClashConfig config) => config.copyWith(
  port: 0,
  socksPort: 0,
  redirPort: 0,
  tproxyPort: 0,
  allowLan: false,
  externalController: loopbackController(config.externalController),
);

const _loopbackHosts = {'localhost', '::1'};

/// [address] moved to 127.0.0.1 unless it already is a loopback address;
/// empty, which keeps the controller off, for an address without a port.
String loopbackController(String address) {
  final value = address.trim();
  if (value.isEmpty) {
    return '';
  }
  final colon = value.lastIndexOf(':');
  if (colon < 0) {
    return '';
  }
  final port = int.tryParse(value.substring(colon + 1));
  if (port == null || port < 1 || port > 65535) {
    return '';
  }
  var host = value.substring(0, colon).toLowerCase();
  if (host.startsWith('[') && host.endsWith(']')) {
    host = host.substring(1, host.length - 1);
  }
  final loopback =
      _loopbackHosts.contains(host) ||
      RegExp(r'^127(\.\d{1,3}){3}$').hasMatch(host);
  return loopback ? value : '127.0.0.1:$port';
}
