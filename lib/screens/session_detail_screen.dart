import 'package:flutter/material.dart';
import 'package:step_tracker/models/session.dart';
import 'package:step_tracker/utils/formatters.dart';
import 'package:step_tracker/database/database_helper.dart';

class SessionDetailScreen extends StatelessWidget {
  final Session session;

  const SessionDetailScreen({super.key, required this.session});

  Future<void> _deleteSession(BuildContext context) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Session?'),
        content: const Text('Are you sure you want to delete this session permanently?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true && session.id != null) {
      await DatabaseHelper.instance.delete(session.id!);
      if (context.mounted) {
        Navigator.of(context).pop(); // Go back to history list
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Session Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () => _deleteSession(context),
          )
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              Formatters.date(session.startTime),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              Formatters.timeRange(session.startTime, session.endTime),
              style: const TextStyle(fontSize: 18, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 48),

            _buildDetailRow(Icons.directions_walk, 'Steps', Formatters.steps(session.totalSteps)),
            const Divider(height: 32),
            _buildDetailRow(Icons.place, 'Distance', '${Formatters.distance(session.totalDistanceMeters)} km'),
            const Divider(height: 32),
            _buildDetailRow(Icons.timer, 'Active Time', Formatters.friendlyDuration(session.totalActiveDurationSeconds)),
            const Divider(height: 32),
            _buildDetailRow(Icons.directions_run, 'Activity', session.activityType),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 32, color: Colors.blueGrey),
        const SizedBox(width: 16),
        Text(label, style: const TextStyle(fontSize: 20, color: Colors.white)),
        const Spacer(),
        Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
