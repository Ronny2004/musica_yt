import 'package:shared_preferences/shared_preferences.dart';

class UserPrefs {
  static const _kUsername = 'username';

  static Future<String?> getUsername() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kUsername);
  }

  static Future<void> setUsername(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kUsername, name.trim());
  }
}
