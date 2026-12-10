import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

class BreathTideGame extends StatefulWidget {
  const BreathTideGame({super.key});

  @override
  State<BreathTideGame> createState() => _BreathTideGameState();
}

class _BreathTideGameState extends State<BreathTideGame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _breath;
  bool _isHolding = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..addStatusListener(_onPhaseChanged);
    _breath = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOutSine,
      reverseCurve: Curves.easeInOutSine,
    );
    _controller.repeat(reverse: true);
  }

  void _onPhaseChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      HapticFeedback.selectionClick();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF20223A),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _breath,
                builder: (context, _) {
                  final t = _breath.value;
                  final color = t < 0.5
                      ? Color.lerp(
                          const Color(0xFF394775),
                          const Color(0xFF638F9A),
                          t * 2,
                        )!
                      : Color.lerp(
                          const Color(0xFF638F9A),
                          const Color(0xFFE0A77D),
                          (t - 0.5) * 2,
                        )!;
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.15),
                        radius: 1.15,
                        colors: [color, const Color(0xFF20223A)],
                      ),
                    ),
                    child: const SizedBox.expand(),
                  );
                },
              ),
            ),
            Positioned(
              top: 4,
              left: 8,
              child: IconButton(
                onPressed: () => context.pop(),
                tooltip: 'Close',
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
            Center(
              child: AnimatedBuilder(
                animation: _breath,
                builder: (context, _) {
                  final inhale = _controller.status != AnimationStatus.reverse;
                  final scale = 0.76 + (_breath.value * 0.42);
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.scale(
                        scale: scale,
                        child: Container(
                          width: 220,
                          height: 220,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.13),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.55),
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.white.withValues(alpha: 0.12),
                                blurRadius: 38,
                                spreadRadius: 12,
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              inhale ? 'Inhale' : 'Exhale',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 46),
                      GestureDetector(
                        onLongPressDown: (_) =>
                            setState(() => _isHolding = true),
                        onLongPressUp: () => setState(() => _isHolding = false),
                        onLongPressCancel: () =>
                            setState(() => _isHolding = false),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 350),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(
                              alpha: _isHolding ? 0.28 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            _isHolding
                                ? 'Rest your hand here'
                                : 'Touch and hold, if you like',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const Positioned(
              left: 28,
              right: 28,
              bottom: 34,
              child: Text(
                'Follow the tide at a comfortable pace. You can leave whenever you like.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, height: 1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
