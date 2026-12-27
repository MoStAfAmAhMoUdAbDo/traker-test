import 'package:shared_preferences/shared_preferences.dart';

class OnboardingStore {
  static const _batterySeenKey = 'battery_onboarding_seen';

  Future<bool> batteryGuidanceSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_batterySeenKey) ?? false;
  }

  Future<void> markBatteryGuidanceSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_batterySeenKey, true);
  }
}
