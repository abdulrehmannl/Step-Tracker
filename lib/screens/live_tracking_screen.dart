import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:step_tracker/providers/tracking_provider.dart';
import 'package:step_tracker/services/tracking_state.dart';
import 'package:step_tracker/screens/history_screen.dart';
import 'package:step_tracker/utils/formatters.dart';
import 'package:step_tracker/widgets/step_circular_progress.dart';
import 'package:step_tracker/widgets/milestone_celebration_dialog.dart';

class LiveTrackingScreen extends StatefulWidget {
  const LiveTrackingScreen({super.key});

  @override
  State<LiveTrackingScreen> createState() => _LiveTrackingScreenState();
}

class _LiveTrackingScreenState extends State<LiveTrackingScreen> {
  double _lastMilestoneDistance = 0.0;
  final double _milestoneTarget = 1000.0; // 1000 meters (1 km)

  void _checkMilestones(TrackingProvider provider) {
    if (provider.status == SessionStatus.inactive) {
      _lastMilestoneDistance = 0.0;
      return;
    }

    if (provider.currentDistance >= _lastMilestoneDistance + _milestoneTarget) {
      _lastMilestoneDistance += _milestoneTarget;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          MilestoneCelebration.show(context, _lastMilestoneDistance / 1000);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Step Tracker', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const HistoryScreen()),
              );
            },
          )
        ],
      ),
      body: Consumer<TrackingProvider>(
        builder: (context, provider, child) {
          _checkMilestones(provider);
          
          final bool isActive = provider.status == SessionStatus.active;
          final bool isPaused = provider.status == SessionStatus.paused;
          final bool isInactive = provider.status == SessionStatus.inactive;

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: CustomScrollView(
                slivers: [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                  const SizedBox(height: 20),
                  // Main Circular Widget
                  Center(
                    child: StepCircularProgress(
                      currentSteps: provider.currentSteps,
                    ),
                  ),
                  const SizedBox(height: 40),

                  // Data Cards
                  Row(
                    children: [
                      Expanded(
                        child: _buildInfoCard(
                          context,
                          icon: Icons.map_rounded,
                          title: 'Distance',
                          value: '${Formatters.distance(provider.currentDistance)} km',
                          color: Colors.blueAccent,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildInfoCard(
                          context,
                          icon: Icons.timer_rounded,
                          title: 'Time',
                          value: Formatters.duration(provider.currentDuration),
                          color: Colors.purpleAccent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildInfoCard(
                          context,
                          title: 'Daily Streak',
                          value: '${provider.currentStreak} 🔥',
                          color: Colors.orangeAccent,
                          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                        ),
                      ),
                    ],
                  ),
                  
                  const Spacer(),
                  
                  // Status Indicator
                  if (!isInactive) ...[
                    Text(
                      isActive ? 'Tracking Active' : 'Tracking Paused',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.2,
                        color: isActive ? Colors.greenAccent : Colors.orangeAccent,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                  ],


                        // Controls
                        _buildControls(context, provider, isActive, isPaused, isInactive),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInfoCard(BuildContext context, {IconData? icon, required String title, required String value, required Color color, EdgeInsetsGeometry padding = const EdgeInsets.all(16.0)}) {
    return Card(
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 12),
            ],
            Text(
              title,
              style: TextStyle(fontSize: 14, color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.7)),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControls(BuildContext context, TrackingProvider provider, bool isActive, bool isPaused, bool isInactive) {
    if (isInactive) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            colors: [Colors.cyanAccent, Colors.blueAccent],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.blueAccent.withValues(alpha: 0.4),
              blurRadius: 16,
              spreadRadius: 2,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () async => await provider.startTracking(),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Text(
                    'READY TO START',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: Colors.black87,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        if (isActive)
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () => provider.pauseTracking(),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.all(20),
                backgroundColor: Colors.orangeAccent.withValues(alpha: 0.2),
                foregroundColor: Colors.orangeAccent,
                elevation: 0,
              ),
              icon: const Icon(Icons.pause_rounded),
              label: const Text('PAUSE', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          )
        else if (isPaused)
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () => provider.resumeTracking(),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.all(20),
                backgroundColor: Colors.greenAccent.withValues(alpha: 0.2),
                foregroundColor: Colors.greenAccent,
                elevation: 0,
              ),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('RESUME', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        
        const SizedBox(width: 16),
        
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () => _confirmStop(context, provider),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.all(20),
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.stop_rounded),
            label: const Text('STOP & SAVE', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmStop(BuildContext context, TrackingProvider provider) async {
    final bool? shouldStop = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('End Session?'),
        content: const Text('Are you sure you want to stop and save this walk?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Stop & Save'),
          ),
        ],
      ),
    );

    if (shouldStop == true) {
      provider.stopTracking();
    }
  }
}
