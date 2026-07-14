import 'package:intl/intl.dart';

class Formatters {
  static final NumberFormat _stepFormat = NumberFormat('#,###');
  
  static String steps(int steps) => _stepFormat.format(steps);
  
  static String distance(double meters) => (meters / 1000).toStringAsFixed(2);
  
  static String duration(int seconds) {
    final int hours = seconds ~/ 3600;
    final int minutes = (seconds % 3600) ~/ 60;
    final int secs = seconds % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  static String friendlyDuration(int seconds) {
    final int hours = seconds ~/ 3600;
    final int minutes = (seconds % 3600) ~/ 60;
    final int secs = seconds % 60;
    if (hours > 0) return '$hours hr $minutes min';
    if (minutes > 0) return '$minutes min';
    return '$secs sec';
  }

  static String date(DateTime date) => DateFormat.yMMMd().format(date);
  
  static String timeRange(DateTime start, DateTime? end) {
    final format = DateFormat.jm();
    final startStr = format.format(start);
    if (end == null) return startStr;
    final endStr = format.format(end);
    return '$startStr - $endStr';
  }
}
