import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences key holding the PS4 host / IP address.
const String kPrefIp = 'ps4_ip';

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
