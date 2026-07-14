import 'package:flutter/material.dart';

class MilestoneCelebration {
  static void show(BuildContext context, double distanceKm) {
    final overlay = Overlay.of(context);
    late OverlayEntry overlayEntry;

    overlayEntry = OverlayEntry(
      builder: (context) => _CelebrationPill(
        distanceKm: distanceKm,
        onDismiss: () {
          overlayEntry.remove();
        },
      ),
    );

    overlay.insert(overlayEntry);
  }
}

class _CelebrationPill extends StatefulWidget {
  final double distanceKm;
  final VoidCallback onDismiss;

  const _CelebrationPill({required this.distanceKm, required this.onDismiss});

  @override
  State<_CelebrationPill> createState() => _CelebrationPillState();
}

class _CelebrationPillState extends State<_CelebrationPill> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 6000));

    // Slide up from bottom, wait, then slide back down
    _slideAnimation = TweenSequence([
      TweenSequenceItem(tween: Tween(begin: const Offset(0, 5.0), end: const Offset(0, 0.0)).chain(CurveTween(curve: Curves.elasticOut)), weight: 10),
      TweenSequenceItem(tween: ConstantTween(const Offset(0, 0.0)), weight: 80), // Hold
      TweenSequenceItem(tween: Tween(begin: const Offset(0, 0.0), end: const Offset(0, 5.0)).chain(CurveTween(curve: Curves.easeIn)), weight: 10),
    ]).animate(_controller);

    // Little wiggle for the party popper
    _shakeAnimation = TweenSequence([
      TweenSequenceItem(tween: ConstantTween(0.0), weight: 10), // wait for slide in
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 0.2), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 0.2, end: -0.2), weight: 4),
      TweenSequenceItem(tween: Tween(begin: -0.2, end: 0.2), weight: 4),
      TweenSequenceItem(tween: Tween(begin: 0.2, end: 0.0), weight: 2),
      TweenSequenceItem(tween: ConstantTween(0.0), weight: 78),
    ]).animate(_controller);

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onDismiss();
      }
    });

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 175,
      left: 0,
      right: 0,
      child: SlideTransition(
        position: _slideAnimation,
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Colors.amberAccent.withValues(alpha: 0.3), width: 1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.amberAccent.withValues(alpha: 0.15),
                    blurRadius: 20,
                    spreadRadius: 2,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _shakeAnimation,
                    builder: (context, child) {
                      return Transform.rotate(
                        angle: _shakeAnimation.value,
                        child: child,
                      );
                    },
                    child: const Text('🎉', style: TextStyle(fontSize: 24)),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${widget.distanceKm.toStringAsFixed(2)} km Reached!',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
