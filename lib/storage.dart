import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences key holding the PS4 host / IP address.
const String kPrefIp = 'ps4_ip';

/// SharedPreferences key holding the PS4 parental-control PIN.
const String kPrefPin = 'ps4_guard_pin';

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
