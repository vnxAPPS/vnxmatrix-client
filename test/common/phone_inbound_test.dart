import 'package:fl_clash/common/phone_inbound.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('phoneInbound', () {
    // What a Remnawave Mihomo template hands every client.
    const subscription = PatchClashConfig(
      mixedPort: 7890,
      port: 7892,
      socksPort: 7891,
      redirPort: 7892,
      tproxyPort: 7893,
      allowLan: true,
      externalController: '0.0.0.0:9090',
    );

    test('keeps the mixed port only, on the phone itself', () {
      final phone = phoneInbound(subscription);
      expect(phone.mixedPort, 7890);
      expect(phone.port, 0);
      expect(phone.socksPort, 0);
      expect(phone.redirPort, 0);
      expect(phone.tproxyPort, 0);
      expect(phone.allowLan, isFalse);
      expect(phone.externalController, '127.0.0.1:9090');
    });

    test('leaves everything else as it was', () {
      const config = PatchClashConfig(
        mode: Mode.global,
        ipv6: true,
        logLevel: LogLevel.debug,
        tun: Tun(enable: true, mtu: 1400),
      );
      final phone = phoneInbound(config);
      expect(phone.mode, Mode.global);
      expect(phone.ipv6, isTrue);
      expect(phone.logLevel, LogLevel.debug);
      expect(phone.tun, config.tun);
      expect(phone.mixedPort, config.mixedPort);
    });

    test('is what the app defaults already are', () {
      const defaults = PatchClashConfig();
      expect(phoneInbound(defaults), defaults);
    });
  });

  group('loopbackController', () {
    test('keeps a controller that is off', () {
      expect(loopbackController(''), '');
      expect(loopbackController('   '), '');
    });

    test('keeps loopback addresses', () {
      for (final address in [
        '127.0.0.1:9090',
        '127.0.0.53:9090',
        'localhost:9090',
        'LOCALHOST:9090',
        '[::1]:9090',
      ]) {
        expect(loopbackController(address), address, reason: address);
      }
    });

    test('moves network addresses to 127.0.0.1', () {
      for (final address in [
        '0.0.0.0:9090',
        ':9090',
        '[::]:9090',
        '192.168.1.5:9090',
        'example.com:9090',
        ' 0.0.0.0:9090 ',
      ]) {
        expect(loopbackController(address), '127.0.0.1:9090', reason: address);
      }
    });

    test('turns off an address it cannot read', () {
      for (final address in [
        '9090',
        '0.0.0.0',
        '0.0.0.0:',
        '0.0.0.0:http',
        '0.0.0.0:0',
        '0.0.0.0:70000',
      ]) {
        expect(loopbackController(address), '', reason: address);
      }
    });
  });
}
