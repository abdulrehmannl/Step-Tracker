import 'dart:math';
import 'package:flutter/material.dart';
import 'package:step_tracker/utils/formatters.dart';

class StepCircularProgress extends StatelessWidget {
  final int currentSteps;
  final int dailyGoal;

  const StepCircularProgress({
    super.key,
    required this.currentSteps,
    this.dailyGoal = 10000,
  });

  @override
  Widget build(BuildContext context) {
    double progress = (currentSteps / dailyGoal).clamp(0.0, 1.0);

    return Container(
      width: 250,
      height: 250,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
            blurRadius: 40,
            spreadRadius: 10,
          ),
        ],
      ),
      child: CustomPaint(
        painter: _StepProgressPainter(
          progress: progress,
          backgroundColor: Colors.white12,
          gradient: const SweepGradient(
            startAngle: -pi / 2,
            endAngle: 3 * pi / 2,
            colors: [
              Colors.cyanAccent,
              Colors.blueAccent,
              Colors.purpleAccent,
              Colors.cyanAccent,
            ],
            stops: [0.0, 0.4, 0.8, 1.0],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.directions_walk_rounded,
                size: 32,
                color: Colors.white70,
              ),
              const SizedBox(height: 8),
              Text(
                Formatters.steps(currentSteps),
                style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -1.5,
                  color: Colors.white,
                ),
              ),
              Text(
                '/ ${Formatters.steps(dailyGoal)} steps',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.white54,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepProgressPainter extends CustomPainter {
  final double progress;
  final Color backgroundColor;
  final Gradient gradient;

  _StepProgressPainter({
    required this.progress,
    required this.backgroundColor,
    required this.gradient,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width / 2, size.height / 2) - 10;
    
    // Draw background circle
    final bgPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, bgPaint);

    // Draw progress arc
    final progressPaint = Paint()
      ..shader = gradient.createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;

    // Start from top (-pi / 2)
    final startAngle = -pi / 2;
    final sweepAngle = 2 * pi * progress;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _StepProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
           oldDelegate.backgroundColor != backgroundColor ||
           oldDelegate.gradient != gradient;
  }
}
