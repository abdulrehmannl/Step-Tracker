import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:step_tracker/screens/live_tracking_screen.dart';
import 'dart:io';

class PermissionScreen extends StatefulWidget {
  final bool fromSettings;
  const PermissionScreen({super.key, this.fromSettings = false});

  @override
  _PermissionScreenState createState() => _PermissionScreenState();
}

class _PermissionScreenState extends State<PermissionScreen> {
  bool _checking = true;

  bool _hasActivityLocation = false;
  bool _hasBgLocation = false;
  bool _isIgnoringBattery = false;

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions({bool forceContinue = false}) async {
    if (!Platform.isAndroid || forceContinue) {
      if (widget.fromSettings) {
        Navigator.of(context).pop();
      } else {
        _goToMain();
      }
      return;
    }

    final hasActivity = await Permission.activityRecognition.isGranted;
    final hasLocation = await Permission.location.isGranted;
    final hasBgLocation = await Permission.locationAlways.isGranted;
    final isIgnoringBattery = await Permission.ignoreBatteryOptimizations.isGranted;
    
    setState(() {
      _hasActivityLocation = hasActivity && hasLocation;
      _hasBgLocation = hasBgLocation;
      _isIgnoringBattery = isIgnoringBattery;
      _checking = false;
    });

    // Auto-navigate on initial check if permissions are granted AND we are not coming from settings
    if (_hasActivityLocation && _hasBgLocation && _isIgnoringBattery && !widget.fromSettings && !forceContinue) {
      _goToMain();
    }
  }

  void _goToMain() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LiveTrackingScreen()),
    );
  }

  Future<void> _requestActivityAndLocation() async {
    if (_hasActivityLocation) return;
    final activityStatus = await Permission.activityRecognition.request();
    final locationStatus = await Permission.location.request();
    
    if (activityStatus.isGranted && locationStatus.isGranted) {
      _checkPermissions();
    } else {
      _showErrorDialog('Activity and Location permissions are required to track your steps and distance.');
    }
  }

  Future<void> _requestBackgroundLocation() async {
    if (_hasBgLocation) return;
    // Android 10+ requires background location explicitly
    final status = await Permission.locationAlways.request();
    if (status.isGranted) {
      _checkPermissions();
    } else {
      _showErrorDialog('Background location is required to keep tracking while your phone is in your pocket.');
    }
  }

  Future<void> _requestBatteryOptimization() async {
    if (_isIgnoringBattery) return;
    try {
      final isIgnoring = await FlutterForegroundTask.isIgnoringBatteryOptimizations;
      if (!isIgnoring) {
        await FlutterForegroundTask.requestIgnoreBatteryOptimization();
      }
      _checkPermissions();
    } catch (e) {
      try {
        await FlutterForegroundTask.openIgnoreBatteryOptimizationSettings();
      } catch (e2) {
        openAppSettings();
      }
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Permission Required'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              openAppSettings();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent),
            child: const Text('Open Settings', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isGranted,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isGranted ? Colors.greenAccent.withValues(alpha: 0.5) : Colors.white.withValues(alpha: 0.1),
          width: 1.5,
        ),
        boxShadow: isGranted
            ? [
                BoxShadow(
                  color: Colors.greenAccent.withValues(alpha: 0.1),
                  blurRadius: 10,
                  spreadRadius: 1,
                )
              ]
            : [],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: isGranted ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isGranted ? Colors.greenAccent.withValues(alpha: 0.2) : Colors.blueAccent.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    color: isGranted ? Colors.greenAccent : Colors.blueAccent,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 14,
                          color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                if (isGranted)
                  const Icon(Icons.check_circle_rounded, color: Colors.greenAccent, size: 32)
                else
                  const Icon(Icons.arrow_forward_ios_rounded, color: Colors.grey, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final allGranted = _hasActivityLocation && _hasBgLocation && _isIgnoringBattery;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.fromSettings ? 'Permissions' : 'App Setup'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!widget.fromSettings) ...[
                const Icon(Icons.directions_walk_rounded, size: 48, color: Colors.blueAccent),
                const SizedBox(height: 16),
                const Text(
                  'Welcome to Step Tracker',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  'To track your walks accurately in the background, we need a few permissions.',
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
              ] else ...[
                Text(
                  'Manage Permissions',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).textTheme.bodyLarge?.color,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Ensure all permissions are granted for optimal tracking.',
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 24),
              ],

              Expanded(
                child: ListView(
                  children: [
                    _buildPermissionCard(
                      title: 'Step & GPS Tracking',
                      subtitle: 'Required to count your steps and measure distance.',
                      icon: Icons.location_on_rounded,
                      isGranted: _hasActivityLocation,
                      onTap: _requestActivityAndLocation,
                    ),
                    _buildPermissionCard(
                      title: 'Background Tracking',
                      subtitle: 'Keeps tracking active when your phone is locked.',
                      icon: Icons.history_toggle_off_rounded,
                      isGranted: _hasBgLocation,
                      onTap: _requestBackgroundLocation,
                    ),
                    _buildPermissionCard(
                      title: 'Battery Optimization',
                      subtitle: 'Prevents the system from killing the tracker.',
                      icon: Icons.battery_charging_full_rounded,
                      isGranted: _isIgnoringBattery,
                      onTap: _requestBatteryOptimization,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),
              
              // Continue Button
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    colors: allGranted 
                        ? [Colors.greenAccent, Colors.teal] 
                        : [Colors.blueAccent, Colors.cyan],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (allGranted ? Colors.greenAccent : Colors.blueAccent).withValues(alpha: 0.3),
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
                    onTap: () => _checkPermissions(forceContinue: true),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
                      child: Center(
                        child: Text(
                          widget.fromSettings ? 'DONE' : 'CONTINUE TO APP',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Colors.black87,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
