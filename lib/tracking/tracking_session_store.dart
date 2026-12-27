import 'package:shared_preferences/shared_preferences.dart';

class TrackingSessionStore {
  static const _activeKey = 'tracking_session_active';

  Future<bool> isActive() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_activeKey) ?? false;
  }

  Future<void> setActive(bool active) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_activeKey, active);
  }
}
