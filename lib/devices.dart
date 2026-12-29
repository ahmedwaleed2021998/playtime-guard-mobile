/// A device address that is pre-registered in the app so the user never has
/// to type it again.
class GuardDevice {
  const GuardDevice(this.label, this.host);

  /// Arabic display name, e.g. «جهاز 1».
  final String label;

  /// Bare host / IP address of the device.
  final String host;
}

/// Fixed devices built into the app.
const List<GuardDevice> kPresetDevices = [
  GuardDevice('جهاز 1', '192.168.1.112'),
  GuardDevice('جهاز 2', '192.168.1.114'),
];

/// Returns the preset device matching [host], or null for a custom address.
GuardDevice? presetDeviceForHost(String host) {
  for (final GuardDevice device in kPresetDevices) {
    if (device.host == host) return device;
  }
  return null;
}
