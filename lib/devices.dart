/// A PS4 that the app knows about, so the user can switch to it with one tap
/// without typing its address again.
class GuardDevice {
  const GuardDevice({
    required this.id,
    required this.label,
    required this.host,
  });

  /// Stable identifier that survives IP / label edits.
  final String id;

  /// User-facing name, e.g. «جهاز الصالة».
  final String label;

  /// Bare host / IP address of the device.
  final String host;

  GuardDevice copyWith({String? label, String? host}) {
    return GuardDevice(
      id: id,
      label: label ?? this.label,
      host: host ?? this.host,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'label': label,
        'host': host,
      };

  static GuardDevice? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final dynamic rawId = raw['id'];
    final dynamic rawLabel = raw['label'];
    final dynamic rawHost = raw['host'];
    if (rawLabel is! String || rawHost is! String) return null;
    final String label = rawLabel.trim();
    final String host = rawHost.trim();
    if (label.isEmpty || host.isEmpty) return null;
    final String id = rawId is String && rawId.trim().isNotEmpty
        ? rawId.trim()
        : 'dev-$host';
    return GuardDevice(id: id, label: label, host: host);
  }
}

/// Devices that are pre-registered on a fresh install.
const List<GuardDevice> kDefaultDevices = <GuardDevice>[
  GuardDevice(id: 'device-1', label: 'جهاز 1', host: '192.168.1.112'),
  GuardDevice(id: 'device-2', label: 'جهاز 2', host: '192.168.1.114'),
];

final RegExp _arabicDeviceLabel = RegExp(r'^جهاز\s*(\d+)$');

/// Next free «جهاز N» label for a newly discovered / added device.
String nextDeviceLabel(List<GuardDevice> devices) {
  int max = 0;
  for (final GuardDevice device in devices) {
    final RegExpMatch? match = _arabicDeviceLabel.firstMatch(device.label.trim());
    if (match != null) {
      final int? number = int.tryParse(match.group(1)!);
      if (number != null && number > max) max = number;
    }
  }
  return 'جهاز ${max + 1}';
}

int _deviceIdCounter = 0;

/// Generates a device id that is not used in [devices] yet.
String newDeviceId(List<GuardDevice> devices) {
  int seed = DateTime.now().microsecondsSinceEpoch + _deviceIdCounter++;
  String id = 'dev-$seed';
  while (devices.any((GuardDevice d) => d.id == id)) {
    seed++;
    id = 'dev-$seed';
  }
  return id;
}
