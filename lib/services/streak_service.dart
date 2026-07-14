import 'package:shared_preferences/shared_preferences.dart';

class StreakService {
  static const String _streakCountKey = 'current_streak_count';
  static const String _lastActiveDateKey = 'last_active_date';

  static Future<int> getStreak() async {
    final prefs = await SharedPreferences.getInstance();
    final count = prefs.getInt(_streakCountKey) ?? 0;
    final lastActiveStr = prefs.getString(_lastActiveDateKey);

    if (count == 0 || lastActiveStr == null) {
      return 0;
    }

    final lastActive = DateTime.parse(lastActiveStr);
    final now = DateTime.now();
    
    // Check if the difference between now and last active is more than 1 day
    // We normalize to midnight to compare just the dates.
    final lastActiveDate = DateTime(lastActive.year, lastActive.month, lastActive.day);
    final todayDate = DateTime(now.year, now.month, now.day);
    
    final difference = todayDate.difference(lastActiveDate).inDays;

    if (difference > 1) {
      // Missed a day, streak is lost.
      return 0;
    }

    return count;
  }

  static Future<void> recordActivity() async {
    final prefs = await SharedPreferences.getInstance();
    final count = prefs.getInt(_streakCountKey) ?? 0;
    final lastActiveStr = prefs.getString(_lastActiveDateKey);

    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);

    if (lastActiveStr == null) {
      // First time ever
      await prefs.setInt(_streakCountKey, 1);
      await prefs.setString(_lastActiveDateKey, now.toIso8601String());
      return;
    }

    final lastActive = DateTime.parse(lastActiveStr);
    final lastActiveDate = DateTime(lastActive.year, lastActive.month, lastActive.day);
    final difference = todayDate.difference(lastActiveDate).inDays;

    if (difference == 0) {
      // Already recorded activity today, streak unchanged
      return;
    } else if (difference == 1) {
      // Activity recorded yesterday, streak continues!
      await prefs.setInt(_streakCountKey, count + 1);
      await prefs.setString(_lastActiveDateKey, now.toIso8601String());
    } else {
      // Missed a day (or more), streak resets to 1
      await prefs.setInt(_streakCountKey, 1);
      await prefs.setString(_lastActiveDateKey, now.toIso8601String());
    }
  }
}
