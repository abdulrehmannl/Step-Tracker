import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:step_tracker/database/database_helper.dart';
import 'package:step_tracker/models/session.dart';
import 'package:step_tracker/screens/session_detail_screen.dart';
import 'package:step_tracker/screens/permission_screen.dart';
import 'package:step_tracker/utils/formatters.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  _HistoryScreenState createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<Session>> _sessionsFuture;

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  void _loadSessions() {
    setState(() {
      _sessionsFuture = DatabaseHelper.instance.readAllSessions();
    });
  }

  Future<void> _deleteSession(Session session) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Session?'),
        content: const Text(
            'Are you sure you want to delete this session permanently?'),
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
      _loadSessions();
    }
  }

  /// Pretty-print a sessionDate string ("YYYY-MM-DD") as a header label.
  String _formatDateHeader(String sessionDate) {
    try {
      final date = DateTime.parse(sessionDate);
      return DateFormat('EEEE, MMM d, yyyy').format(date);
    } catch (_) {
      return sessionDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PermissionScreen(fromSettings: true)),
              );
            },
          ),
        ],
      ),
      body: FutureBuilder<List<Session>>(
        future: _sessionsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
                    const SizedBox(height: 16),
                    Text(
                      'Failed to load sessions:\n${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 15),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _loadSessions,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(
              child: Text('No past sessions found.',
                  style: TextStyle(fontSize: 18)),
            );
          }

          // Group sessions by sessionDate
          final sessions = snapshot.data!;
          final Map<String, List<Session>> grouped = {};
          for (final s in sessions) {
            grouped.putIfAbsent(s.sessionDate, () => []).add(s);
          }
          // Keys are already sorted DESC because readAllSessions returns DESC
          final dates = grouped.keys.toList();

          // Build flat list: [dateHeader, session, session, dateHeader, ...]
          final List<dynamic> items = [];
          for (final date in dates) {
            items.add(date); // header
            items.addAll(grouped[date]!); // sessions for that day
          }

          return ListView.builder(
            padding: const EdgeInsets.only(top: 8, bottom: 24),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];

              // Date header
              if (item is String) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
                  child: Text(
                    _formatDateHeader(item),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: Colors.blue.shade700,
                    ),
                  ),
                );
              }

              // Session card
              final session = item as Session;
              return Card(
                margin:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 10),
                  leading: CircleAvatar(
                    backgroundColor: Colors.blue.shade100,
                    child:
                        const Icon(Icons.directions_walk, color: Colors.blue),
                  ),
                  title: Text(
                    Formatters.timeRange(session.startTime, session.endTime),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6.0),
                    child: Text(
                      '${Formatters.steps(session.totalSteps)} steps'
                      '  •  ${Formatters.distance(session.totalDistanceMeters)} km'
                      '  •  ${Formatters.friendlyDuration(session.totalActiveDurationSeconds)}',
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ),
                  onTap: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (_) =>
                                SessionDetailScreen(session: session),
                          ),
                        )
                        .then((_) => _loadSessions());
                  },
                  onLongPress: () => _deleteSession(session),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.grey),
                    onPressed: () => _deleteSession(session),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
