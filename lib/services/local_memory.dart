import 'package:shared_preferences/shared_preferences.dart';

class LocalMemory {
  static const _nameKey = 'robot_user_name';
  static const _prefsKey = 'robot_preferences';

  Future<String> getName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_nameKey) ?? '';
  }

  Future<void> setName(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nameKey, value.trim());
  }

  Future<String> getPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefsKey) ?? '';
  }

  Future<void> setPreferences(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, value.trim());
  }
}
