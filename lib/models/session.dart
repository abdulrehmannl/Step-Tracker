class Session {
  final int? id;
  final String activityType;
  final DateTime startTime;
  final DateTime? endTime;
  final int totalActiveDurationSeconds;
  final int totalSteps;
  final double totalDistanceMeters;

  /// The calendar date of this session, stored as "YYYY-MM-DD".
  /// Always derived from [startTime] so a walk starting at 11 PM
  /// is attributed to that day even if it ends after midnight.
  final String sessionDate;

  Session({
    this.id,
    this.activityType = "Walking",
    required this.startTime,
    this.endTime,
    required this.totalActiveDurationSeconds,
    required this.totalSteps,
    required this.totalDistanceMeters,
    String? sessionDate,
  }) : sessionDate = sessionDate ?? dateOnly(startTime);

  /// Returns a "YYYY-MM-DD" string from a DateTime (always local time).
  static String dateOnly(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'activityType': activityType,
      'startTime': startTime.toIso8601String(),
      'endTime': endTime?.toIso8601String(),
      'totalActiveDurationSeconds': totalActiveDurationSeconds,
      'totalSteps': totalSteps,
      'totalDistanceMeters': totalDistanceMeters,
      'sessionDate': sessionDate,
    };
  }

  factory Session.fromMap(Map<String, dynamic> map) {
    final start = DateTime.parse(map['startTime']);
    return Session(
      id: map['id'],
      activityType: map['activityType'] ?? 'Walking',
      startTime: start,
      endTime: map['endTime'] != null ? DateTime.parse(map['endTime']) : null,
      totalActiveDurationSeconds: map['totalActiveDurationSeconds'],
      totalSteps: map['totalSteps'],
      totalDistanceMeters: (map['totalDistanceMeters'] as num).toDouble(),
      // Fall back to computing from startTime if old DB row lacks the column
      sessionDate: map['sessionDate'] as String? ?? Session.dateOnly(start),
    );
  }
}
