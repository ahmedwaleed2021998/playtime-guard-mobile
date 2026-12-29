import 'dart:async';
import 'dart:io';

import 'api.dart';

/// A PS4 running the Playtime Guard service that answered on the local
/// network.
class DiscoveredDevice {
  const DiscoveredDevice({required this.host, required this.status});

  final String host;
  final GuardStatus status;
}

/// Finds PS4s running the Playtime Guard service on the local network.
///
/// Every address in the phone's own IPv4 LAN subnet (/24) is probed on the
/// guard port, together with any previously saved hosts (so a device on
/// another subnet still shows up when it is reachable).
class DeviceDiscovery {
  DeviceDiscovery._();

  /// How many addresses are probed in parallel.
  static const int concurrency = 48;

  /// Per-address timeout: a PS4 on the same Wi-Fi answers in milliseconds.
  static const Duration probeTimeout = Duration(milliseconds: 800);

  /// Scans the local network and returns the devices that answered, sorted
  /// by IP address. Never throws: an unreachable network yields an empty list.
  static Future<List<DiscoveredDevice>> scan({
    Iterable<String> savedHosts = const <String>[],
    void Function(int done, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    List<String> hosts;
    try {
      hosts = await candidateHosts(savedHosts);
    } catch (_) {
      hosts = <String>[];
    }
    if (hosts.isEmpty) return <DiscoveredDevice>[];

    final List<DiscoveredDevice> found = <DiscoveredDevice>[];
    int next = 0;
    int done = 0;
    final int workers = concurrency < hosts.length ? concurrency : hosts.length;

    Future<void> worker() async {
      while (true) {
        if (isCancelled?.call() ?? false) return;
        if (next >= hosts.length) return;
        final String host = hosts[next++];
        final GuardStatus? status =
            await GuardApi.probe(host, timeout: probeTimeout);
        if (isCancelled?.call() ?? false) return;
        done++;
        onProgress?.call(done, hosts.length);
        if (status != null) {
          found.add(DiscoveredDevice(host: host, status: status));
        }
      }
    }

    await Future.wait(<Future<void>>[
      for (int i = 0; i < workers; i++) worker(),
    ]);
    found.sort(
      (DiscoveredDevice a, DiscoveredDevice b) => compareHosts(a.host, b.host),
    );
    return found;
  }

  /// Saved hosts first, then every address on the /24 subnet(s) of the
  /// phone's LAN interfaces.
  static Future<List<String>> candidateHosts(
    Iterable<String> savedHosts,
  ) async {
    final Set<String> seen = <String>{};
    final List<String> ordered = <String>[];
    void addHost(String host) {
      if (GuardApi.isValidHost(host) && seen.add(host)) ordered.add(host);
    }

    for (final String raw in savedHosts) {
      addHost(GuardApi.normalizeHost(raw));
    }

    List<NetworkInterface> interfaces = const <NetworkInterface>[];
    try {
      interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
        includeLinkLocal: false,
      );
    } catch (_) {
      interfaces = const <NetworkInterface>[];
    }

    final List<NetworkInterface> lanInterfaces = interfaces
        .where((NetworkInterface ni) => isLanInterfaceName(ni.name))
        .toList();
    final List<NetworkInterface> preferred =
        lanInterfaces.isNotEmpty ? lanInterfaces : interfaces;

    final List<String> prefixes = <String>[];
    void collectPrefixes(List<NetworkInterface> list) {
      for (final NetworkInterface ni in list) {
        for (final InternetAddress address in ni.addresses) {
          final String? prefix = privateIpv4Slash24(address.address);
          if (prefix != null && !prefixes.contains(prefix)) {
            prefixes.add(prefix);
          }
        }
      }
    }

    collectPrefixes(preferred);
    // Known LAN interfaces without a private IPv4 address (rare): fall back to
    // every interface instead of giving up on subnet discovery.
    if (prefixes.isEmpty && lanInterfaces.isNotEmpty) {
      collectPrefixes(interfaces);
    }

    for (final String prefix in prefixes) {
      for (int i = 1; i <= 254; i++) {
        addHost('$prefix.$i');
      }
    }
    return ordered;
  }
}

final RegExp _digits = RegExp(r'^\d{1,3}$');

/// True for canonical dotted-quad IPv4 addresses such as `192.168.1.15`.
bool isIpv4(String value) {
  final List<String> parts = value.split('.');
  if (parts.length != 4) return false;
  for (final String part in parts) {
    if (!_digits.hasMatch(part)) return false;
    if (part.length > 1 && part.startsWith('0')) return false;
    final int? number = int.tryParse(part);
    if (number == null || number > 255) return false;
  }
  return true;
}

/// True for private LAN addresses (10/8, 172.16/12, 192.168/16).
bool isPrivateIpv4(String value) {
  if (!isIpv4(value)) return false;
  final List<int> p = value.split('.').map(int.parse).toList();
  if (p[0] == 10) return true;
  if (p[0] == 192 && p[1] == 168) return true;
  if (p[0] == 172 && p[1] >= 16 && p[1] <= 31) return true;
  return false;
}

/// Returns the `a.b.c` /24 prefix of a private IPv4 address, or null.
String? privateIpv4Slash24(String address) {
  if (!isPrivateIpv4(address)) return null;
  final List<String> parts = address.split('.');
  return '${parts[0]}.${parts[1]}.${parts[2]}';
}

/// Wi-Fi / Ethernet interfaces are preferred over cellular, VPN and loopback
/// interfaces when picking the subnet to scan.
bool isLanInterfaceName(String name) {
  final String lower = name.toLowerCase();
  return lower.startsWith('wlan') ||
      lower.startsWith('swlan') ||
      lower.startsWith('eth') ||
      lower.startsWith('en') ||
      lower.contains('wifi');
}

/// Orders IPv4 addresses numerically and anything else alphabetically.
int compareHosts(String a, String b) {
  if (isIpv4(a) && isIpv4(b)) {
    final List<int> pa = a.split('.').map(int.parse).toList();
    final List<int> pb = b.split('.').map(int.parse).toList();
    for (int i = 0; i < 4; i++) {
      if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
    }
    return 0;
  }
  return a.compareTo(b);
}
