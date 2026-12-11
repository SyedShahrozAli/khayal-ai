import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class InkEmbersGame extends StatefulWidget {
  const InkEmbersGame({super.key});

  @override
  State<InkEmbersGame> createState() => _InkEmbersGameState();
}

class _InkDot {
  const _InkDot(this.position, this.createdAt);

  final Offset position;
  final int createdAt;
}

class _InkStroke {
  _InkStroke(this.color, this.accentColor);

  final Color color;
  final Color accentColor;
  final List<_InkDot> dots = [];
}

class _InkEmbersGameState extends State<InkEmbersGame>
    with SingleTickerProviderStateMixin {
  static const _trailLifetime = 5000;
  static const _palette = [
    Color(0xFFFF824F),
    Color(0xFFB98AFF),
    Color(0xFF36E4D0),
    Color(0xFFFFD15C),
    Color(0xFFFF5E9F),
  ];

  final Stopwatch _clock = Stopwatch()..start();
  final List<_InkStroke> _strokes = [];
  late final AnimationController _ticker;
  _InkStroke? _activeStroke;
  int _lastPrune = 0;
  int _colorIndex = 0;

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_ageTrails);
    _ticker.repeat();
  }

  void _ageTrails() {
    final now = _clock.elapsedMilliseconds;
    if (now - _lastPrune < 250) return;
    _lastPrune = now;
    var changed = false;
    for (final stroke in _strokes) {
      final oldLength = stroke.dots.length;
      stroke.dots.removeWhere((dot) => now - dot.createdAt > _trailLifetime);
      changed = changed || oldLength != stroke.dots.length;
    }
    final oldStrokeCount = _strokes.length;
    _strokes.removeWhere((stroke) => stroke.dots.isEmpty);
    changed = changed || oldStrokeCount != _strokes.length;
    if (changed && mounted) setState(() {});
  }

  void _startStroke(Offset position) {
    final stroke = _InkStroke(
      _palette[_colorIndex % _palette.length],
      _palette[(_colorIndex + 2) % _palette.length],
    );
    _colorIndex++;
    stroke.dots.add(_InkDot(position, _clock.elapsedMilliseconds));
    setState(() {
      _strokes.add(stroke);
      _activeStroke = stroke;
    });
  }

  void _continueStroke(Offset position) {
    final stroke = _activeStroke;
    if (stroke == null) return;
    final previous = stroke.dots.isEmpty ? position : stroke.dots.last.position;
    final distance = (position - previous).distance;
    if (distance < 3) return;
    final steps = math.min(48, (distance / 12).ceil());
    final now = _clock.elapsedMilliseconds;
    for (var step = 1; step <= steps; step++) {
      stroke.dots.add(
        _InkDot(Offset.lerp(previous, position, step / steps)!, now),
      );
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
      backgroundColor: const Color(0xFF171522),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (details) => _startStroke(details.localPosition),
                onPanUpdate: (details) =>
                    _continueStroke(details.localPosition),
                onPanEnd: (_) => _activeStroke = null,
                child: CustomPaint(
                  painter: _InkPainter(
                    strokes: _strokes,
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
                icon: const Icon(Icons.close_rounded, color: Colors.white70),
              ),
            ),
            const Positioned(
              left: 24,
              right: 24,
              top: 26,
              child: IgnorePointer(
                child: Text(
                  'Ink & Embers',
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
              bottom: 28,
              child: IgnorePointer(
                child: Text(
                  'Draw slowly. Watch each trace soften and drift away.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, height: 1.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InkPainter extends CustomPainter {
  _InkPainter({
    required this.strokes,
    required this.clock,
    required super.repaint,
  });

  final List<_InkStroke> strokes;
  final Stopwatch clock;

  @override
  void paint(Canvas canvas, Size size) {
    final now = clock.elapsedMilliseconds;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.15),
          radius: 1.2,
          colors: [Color(0xFF2A2339), Color(0xFF171522)],
        ).createShader(Offset.zero & size),
    );
    for (final stroke in strokes) {
      final points = <Offset>[];
      final fades = <double>[];
      for (final dot in stroke.dots) {
        final age = now - dot.createdAt;
        if (age < 0 || age > _InkEmbersGameState._trailLifetime) continue;
        final fade = math
            .pow(1 - age / _InkEmbersGameState._trailLifetime, 1.15)
            .toDouble();
        points.add(dot.position.translate(0, -age / 900));
        fades.add(fade);
      }
      if (points.isEmpty) continue;

      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (var index = 1; index < points.length; index++) {
        final previous = points[index - 1];
        final current = points[index];
        final midpoint = Offset.lerp(previous, current, 0.5)!;
        path.quadraticBezierTo(
          previous.dx,
          previous.dy,
          midpoint.dx,
          midpoint.dy,
        );
      }
      path.lineTo(points.last.dx, points.last.dy);

      final averageFade =
          fades.reduce((total, fade) => total + fade) / fades.length;
      canvas.drawPath(
        path,
        Paint()
          ..color = stroke.color.withValues(alpha: 0.26 * averageFade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 30
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
      );

      for (var index = 0; index < points.length; index++) {
        final point = points[index];
        final wave = (math.sin(now / 520 - index * 0.18) + 1) * 0.5;
        final color = Color.lerp(stroke.color, stroke.accentColor, wave)!;
        final fade = fades[index];

        if (index > 0) {
          final previousPoint = points[index - 1];
          final segmentFade = math.min(fades[index - 1], fade);
          final previousWave =
              (math.sin(now / 520 - (index - 1) * 0.18) + 1) * 0.5;
          final previousColor = Color.lerp(
            stroke.color,
            stroke.accentColor,
            previousWave,
          )!;
          final segmentColor = Color.lerp(previousColor, color, 0.5)!;
          canvas.drawLine(
            previousPoint,
            point,
            Paint()
              ..color = segmentColor.withValues(alpha: 0.38 * segmentFade)
              ..strokeWidth = 24
              ..strokeCap = StrokeCap.round
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
          );
          canvas.drawLine(
            previousPoint,
            point,
            Paint()
              ..color = segmentColor.withValues(alpha: 0.96 * segmentFade)
              ..strokeWidth = 5.5
              ..strokeCap = StrokeCap.round,
          );
        }

        canvas.drawCircle(
          point,
          13,
          Paint()
            ..color = color.withValues(alpha: 0.45 * fade)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
        );
        canvas.drawCircle(
          point,
          3.2,
          Paint()
            ..color = Color.lerp(
              color,
              Colors.white,
              0.58,
            )!.withValues(alpha: fade),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _InkPainter oldDelegate) {
    return oldDelegate.strokes != strokes || oldDelegate.clock != clock;
  }
}
