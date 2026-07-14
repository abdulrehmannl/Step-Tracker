import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:step_tracker/providers/tracking_provider.dart';
import 'package:step_tracker/screens/live_tracking_screen.dart';

void main() {
  testWidgets('LiveTrackingScreen smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => TrackingProvider(),
        child: const MaterialApp(
          home: LiveTrackingScreen(),
        ),
      ),
    );
    expect(find.text('Step Tracker'), findsOneWidget);

  });
}
