import 'package:flutter_test/flutter_test.dart';
import 'package:playtime_guard_mobile/api.dart';
import 'package:playtime_guard_mobile/devices.dart';
import 'package:playtime_guard_mobile/discovery.dart';

void main() {
  group('GuardDevice', () {
    test('survives a JSON round trip', () {
      const GuardDevice device = GuardDevice(
        id: 'dev-1',
        label: 'جهاز الصالة',
        host: '192.168.1.50',
      );
      final GuardDevice? decoded = GuardDevice.fromJson(device.toJson());
      expect(decoded, isNotNull);
      expect(decoded!.id, 'dev-1');
      expect(decoded.label, 'جهاز الصالة');
      expect(decoded.host, '192.168.1.50');
    });

    test('copyWith keeps the id and replaces only what is passed', () {
      const GuardDevice device = GuardDevice(
        id: 'dev-1',
        label: 'جهاز 1',
        host: '192.168.1.112',
      );
      final GuardDevice moved = device.copyWith(host: '192.168.1.60');
      expect(moved.id, 'dev-1');
      expect(moved.label, 'جهاز 1');
      expect(moved.host, '192.168.1.60');
      expect(moved.copyWith(label: 'جهاز الصالة').label, 'جهاز الصالة');
    });

    test('fromJson rejects malformed entries', () {
      expect(GuardDevice.fromJson(null), isNull);
      expect(GuardDevice.fromJson('x'), isNull);
      expect(
        GuardDevice.fromJson(<String, dynamic>{
          'label': '',
          'host': '192.168.1.5',
        }),
        isNull,
      );
      expect(
        GuardDevice.fromJson(<String, dynamic>{'label': 'جهاز', 'host': '  '}),
        isNull,
      );
      expect(
        GuardDevice.fromJson(<String, dynamic>{
          'label': 'جهاز',
          'host': '10.0.0.2',
        })!
            .id,
        'dev-10.0.0.2',
      );
    });

    test('nextDeviceLabel continues after the highest built-in number', () {
      expect(nextDeviceLabel(kDefaultDevices), 'جهاز 3');
      expect(nextDeviceLabel(const <GuardDevice>[]), 'جهاز 1');
      expect(
        nextDeviceLabel(const <GuardDevice>[
          GuardDevice(id: 'a', label: 'جهاز 1', host: '192.168.1.10'),
          GuardDevice(id: 'b', label: 'جهاز 7', host: '192.168.1.11'),
        ]),
        'جهاز 8',
      );
      expect(
        nextDeviceLabel(const <GuardDevice>[
          GuardDevice(id: 'a', label: 'جهاز الصالة', host: '192.168.1.10'),
        ]),
        'جهاز 1',
      );
    });

    test('newDeviceId is unique', () {
      const List<GuardDevice> existing = <GuardDevice>[
        GuardDevice(id: 'device-1', label: 'جهاز 1', host: '192.168.1.112'),
      ];
      final String a = newDeviceId(existing);
      final String b = newDeviceId(existing);
      expect(a, isNot('device-1'));
      expect(b, isNot(a));
    });
  });

  group('network helpers', () {
    test('isIpv4', () {
      expect(isIpv4('192.168.1.15'), isTrue);
      expect(isIpv4('10.0.0.1'), isTrue);
      expect(isIpv4('255.255.255.255'), isTrue);
      expect(isIpv4('192.168.1'), isFalse);
      expect(isIpv4('192.168.1.256'), isFalse);
      expect(isIpv4('192.168.01.5'), isFalse);
      expect(isIpv4('ps4.local'), isFalse);
      expect(isIpv4(''), isFalse);
    });

    test('isPrivateIpv4', () {
      expect(isPrivateIpv4('10.1.2.3'), isTrue);
      expect(isPrivateIpv4('172.16.0.1'), isTrue);
      expect(isPrivateIpv4('172.31.255.254'), isTrue);
      expect(isPrivateIpv4('192.168.1.112'), isTrue);
      expect(isPrivateIpv4('172.15.0.1'), isFalse);
      expect(isPrivateIpv4('172.32.0.1'), isFalse);
      expect(isPrivateIpv4('8.8.8.8'), isFalse);
      expect(isPrivateIpv4('192.169.1.1'), isFalse);
    });

    test('privateIpv4Slash24', () {
      expect(privateIpv4Slash24('192.168.1.114'), '192.168.1');
      expect(privateIpv4Slash24('10.0.5.9'), '10.0.5');
      expect(privateIpv4Slash24('8.8.8.8'), isNull);
      expect(privateIpv4Slash24('192.168.1'), isNull);
    });

    test('isLanInterfaceName prefers Wi-Fi and Ethernet', () {
      expect(isLanInterfaceName('wlan0'), isTrue);
      expect(isLanInterfaceName('swlan0'), isTrue);
      expect(isLanInterfaceName('eth0'), isTrue);
      expect(isLanInterfaceName('en0'), isTrue);
      expect(isLanInterfaceName('rmnet_data0'), isFalse);
      expect(isLanInterfaceName('tun0'), isFalse);
      expect(isLanInterfaceName('lo'), isFalse);
    });

    test('compareHosts sorts IPv4 numerically', () {
      final List<String> hosts = <String>[
        '192.168.1.100',
        '192.168.1.9',
        '192.168.1.20',
      ];
      hosts.sort(compareHosts);
      expect(
        hosts,
        <String>['192.168.1.9', '192.168.1.20', '192.168.1.100'],
      );
      expect(compareHosts('192.168.1.5', '192.168.1.5'), 0);
    });
  });

  group('GuardApi helpers', () {
    test('normalizeHost strips scheme, path and port', () {
      expect(
        GuardApi.normalizeHost(' http://192.168.1.20:34288/ '),
        '192.168.1.20',
      );
      expect(GuardApi.normalizeHost('ps4.local'), 'ps4.local');
      expect(
        GuardApi.normalizeHost('192.168.1.20/api/status'),
        '192.168.1.20',
      );
    });

    test('isValidHost', () {
      expect(GuardApi.isValidHost('192.168.1.20'), isTrue);
      expect(GuardApi.isValidHost('ps4.local'), isTrue);
      expect(GuardApi.isValidHost(''), isFalse);
      expect(GuardApi.isValidHost('..'), isFalse);
      expect(GuardApi.isValidHost('bad host'), isFalse);
    });

    test('isValidPin', () {
      expect(GuardApi.isValidPin('1122'), isTrue);
      expect(GuardApi.isValidPin(''), isTrue);
      expect(GuardApi.isValidPin('123'), isFalse);
      expect(GuardApi.isValidPin('123456789'), isFalse);
      expect(GuardApi.isValidPin('12ab'), isFalse);
    });
  });
}
