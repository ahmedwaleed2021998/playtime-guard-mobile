import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'devices.dart';

/// SharedPreferences key holding the currently selected PS4 host / IP address.
const String kPrefIp = 'ps4_ip';

/// SharedPreferences key holding the PS4 parental-control PIN.
const String kPrefPin = 'ps4_guard_pin';

/// SharedPreferences key holding the saved device list (JSON array).
const String kPrefDevices = 'ps4_devices';

/// PIN used when the user has not changed it in the app.
const String kDefaultGuardPin = '1122';

Future<String?> loadSavedHost() async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final String? saved = prefs.getString(kPrefIp);
  if (saved == null || saved.trim().isEmpty) return null;
  return saved.trim();
}

Future<void> saveHost(String host) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setString(kPrefIp, host);
}

/// Returns the saved PS4 devices.
///
/// On first run (and when upgrading from the single-address version) the
/// built-in devices are returned, and a custom address saved previously is
/// kept as an extra device so the upgrade never loses the working device.
Future<List<GuardDevice>> loadDevices() async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final List<GuardDevice>? stored = _decodeDevices(prefs.getString(kPrefDevices));
  if (stored != null && stored.isNotEmpty) return stored;

  List<GuardDevice> devices = List<GuardDevice>.of(kDefaultDevices);
  final String? savedRaw = prefs.getString(kPrefIp);
  if (savedRaw != null) {
    final String saved = GuardApi.normalizeHost(savedRaw);
    if (GuardApi.isValidHost(saved) &&
        !devices.any((GuardDevice d) => d.host == saved)) {
      devices = <GuardDevice>[
        ...devices,
        GuardDevice(
          id: newDeviceId(devices),
          label: nextDeviceLabel(devices),
          host: saved,
        ),
      ];
    }
  }
  await _writeDevices(prefs, devices);
  return devices;
}

Future<void> saveDevices(List<GuardDevice> devices) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  await _writeDevices(prefs, devices);
}

/// Makes sure [rawHost] is part of the saved device list, adding it as a new
/// device with the next free «جهاز N» label when needed. Returns the updated
/// list.
Future<List<GuardDevice>> ensureDeviceSaved(String rawHost) async {
  final String host = GuardApi.normalizeHost(rawHost);
  List<GuardDevice> devices = await loadDevices();
  if (!GuardApi.isValidHost(host) ||
      devices.any((GuardDevice d) => d.host == host)) {
    return devices;
  }
  devices = <GuardDevice>[
    ...devices,
    GuardDevice(
      id: newDeviceId(devices),
      label: nextDeviceLabel(devices),
      host: host,
    ),
  ];
  await saveDevices(devices);
  return devices;
}

Future<void> _writeDevices(
  SharedPreferences prefs,
  List<GuardDevice> devices,
) async {
  await prefs.setString(
    kPrefDevices,
    jsonEncode(<Map<String, dynamic>>[
      for (final GuardDevice device in devices) device.toJson(),
    ]),
  );
}

List<GuardDevice>? _decodeDevices(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  try {
    final dynamic decoded = jsonDecode(raw);
    if (decoded is! List) return null;
    final List<GuardDevice> devices = <GuardDevice>[];
    final Set<String> hosts = <String>{};
    final Set<String> ids = <String>{};
    for (final dynamic item in decoded) {
      GuardDevice? device = GuardDevice.fromJson(item);
      if (device == null) continue;
      if (!GuardApi.isValidHost(device.host)) continue;
      if (!hosts.add(device.host)) continue;
      if (!ids.add(device.id)) {
        device = GuardDevice(
          id: newDeviceId(devices),
          label: device.label,
          host: device.host,
        );
        ids.add(device.id);
      }
      devices.add(device);
    }
    return devices;
  } catch (_) {
    return null;
  }
}

/// Returns the stored PS4 parental PIN, or [kDefaultGuardPin] if unset.
/// An explicitly saved empty string means "send no PIN".
Future<String> loadGuardPin() async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final String? saved = prefs.getString(kPrefPin);
  if (saved == null) return kDefaultGuardPin;
  return saved.trim();
}

Future<void> saveGuardPin(String pin) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setString(kPrefPin, pin.trim());
}
