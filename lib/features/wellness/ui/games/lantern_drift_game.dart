import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

class LanternDriftGame extends StatefulWidget {
  const LanternDriftGame({super.key});

  @override
  State<LanternDriftGame> createState() => _LanternDriftGameState();
}

class _Lantern {
  _Lantern({
    required this.x,
    required this.radius,
    required this.speed,
    required this.color,
    required this.createdAt,
  });

  final double x;
  final double radius;
  final double speed;
  final Color color;
  final int createdAt;
  int? releasedAt;
}

class _LanternDriftGameState extends State<LanternDriftGame>
    with SingleTickerProviderStateMixin {
  static const _releaseFadeDurationMs = 1800;

  static const _colors = [
    Color(0xFFFFD6A0),
    Color(0xFFFFBFA8),
    Color(0xFFD8C2FF),
    Color(0xFFB5D9D0),
  ];

  final Stopwatch _clock = Stopwatch()..start();
  final math.Random _random = math.Random();
  final List<_Lantern> _lanterns = [];
  late final AnimationController _ticker;
  int _nextSpawnAt = 0;
  int _colorIndex = 0;

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_tick);
    _spawnLantern(0);
    _nextSpawnAt = 1200;
    _ticker.repeat();
  }

  void _spawnLantern(int now) {
    _lanterns.add(
      _Lantern(
        x: 0.18 + _random.nextDouble() * 0.64,
        radius: 22 + _random.nextDouble() * 13,
        speed: 16 + _random.nextDouble() * 13,
        color: _colors[_colorIndex % _colors.length],
        createdAt: now,
      ),
    );
    _colorIndex++;
  }

  void _tick() {
    final now = _clock.elapsedMilliseconds;
    if (now >= _nextSpawnAt) {
      _spawnLantern(now);
      _nextSpawnAt = now + 2800;
    }
    _lanterns.removeWhere((lantern) {
      final releasedAt = lantern.releasedAt;
      return releasedAt != null && now - releasedAt > _releaseFadeDurationMs;
    });
  }

  void _releaseAt(Offset position, Size size) {
    final now = _clock.elapsedMilliseconds;
    for (final lantern in _lanterns.reversed) {
      if (lantern.releasedAt != null) continue;
      final age = (now - lantern.createdAt) / 1000;
      final center = Offset(
        lantern.x * size.width,
        size.height + lantern.radius - age * lantern.speed,
      );
      if ((position - center).distance <= lantern.radius * 1.7) {
        lantern.releasedAt = now;
        HapticFeedback.selectionClick();
        return;
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF25253C),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(constraints.maxWidth, constraints.maxHeight);
            return Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) =>
                        _releaseAt(details.localPosition, size),
                    child: CustomPaint(
                      painter: _LanternPainter(
                        lanterns: _lanterns,
                        clock: _clock,
                        repaint: _ticker,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
                Positioned(
                  top: 4,
                  left: 8,
                  child: IconButton(
                    onPressed: () => context.pop(),
                    tooltip: 'Close',
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white70,
                    ),
                  ),
                ),
                const Positioned(
                  top: 26,
                  left: 24,
                  right: 24,
                  child: IgnorePointer(
                    child: Text(
                      'Lantern Drift',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const Positioned(
                  left: 24,
                  right: 24,
                  bottom: 30,
                  child: IgnorePointer(
                    child: Text(
                      'Tap a lantern to warm its light and let it drift away.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, height: 1.5),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LanternPainter extends CustomPainter {
  _LanternPainter({
    required this.lanterns,
    required this.clock,
    required super.repaint,
  });

  final List<_Lantern> lanterns;
  final Stopwatch clock;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF292944), Color(0xFF47405B), Color(0xFF25283D)],
        ).createShader(rect),
    );
    final moonPaint = Paint()..color = const Color(0xFFFFE6C6);
    canvas.drawCircle(
      Offset(size.width * 0.78, size.height * 0.2),
      28,
      moonPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.78 + 12, size.height * 0.2 - 7),
      27,
      Paint()..color = const Color(0xFF34334B),
    );

    final now = clock.elapsedMilliseconds;
    for (final lantern in lanterns) {
      final age = (now - lantern.createdAt) / 1000;
      final center = Offset(
        lantern.x * size.width,
        size.height + lantern.radius - age * lantern.speed,
      );
      if (center.dy < -lantern.radius * 2) continue;

      final releasedAt = lantern.releasedAt;
      var opacity = 1.0;
      if (releasedAt != null) {
        final pulse = (now - releasedAt) / 1000;
        final fadeDurationSeconds =
            _LanternDriftGameState._releaseFadeDurationMs /
            Duration.millisecondsPerSecond;
        opacity = (1 - pulse / fadeDurationSeconds).clamp(0.0, 1.0).toDouble();
        if (pulse < fadeDurationSeconds) {
          final ringPaint = Paint()
            ..color = lantern.color.withValues(alpha: 0.6 * opacity)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2;
          canvas.drawCircle(center, lantern.radius + pulse * 34, ringPaint);
        }
      }

      final glowPaint = Paint()
        ..shader =
            RadialGradient(
              colors: [
                lantern.color.withValues(alpha: 0.85 * opacity),
                lantern.color.withValues(alpha: 0.35 * opacity),
                lantern.color.withValues(alpha: 0),
              ],
            ).createShader(
              Rect.fromCircle(center: center, radius: lantern.radius * 2.2),
            );
      canvas.drawCircle(center, lantern.radius * 2.2, glowPaint);
      canvas.drawCircle(
        center,
        lantern.radius * 0.68,
        Paint()..color = lantern.color.withValues(alpha: 0.8 * opacity),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LanternPainter oldDelegate) {
    return oldDelegate.lanterns != lanterns || oldDelegate.clock != clock;
  }
}
