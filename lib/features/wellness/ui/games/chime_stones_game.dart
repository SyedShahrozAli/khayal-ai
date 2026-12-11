import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

class _ChimeStone {
  _ChimeStone({
    required this.center,
    required this.width,
    required this.height,
  });

  final Offset center;
  final double width;
  final double height;
  int colorIndex = 0;
  int? pulseStartedAt;
}

class ChimeStonesGame extends StatefulWidget {
  const ChimeStonesGame({super.key});

  @override
  State<ChimeStonesGame> createState() => _ChimeStonesGameState();
}

class _ChimeStonesGameState extends State<ChimeStonesGame>
    with SingleTickerProviderStateMixin {
  static const _colors = [
    Color(0xFFB4D3C7),
    Color(0xFFE2C4AE),
    Color(0xFFC5B9D8),
    Color(0xFFB6C7D9),
    Color(0xFFE3D8B6),
  ];

  final Stopwatch _clock = Stopwatch()..start();
  final List<_ChimeStone> _stones = [
    _ChimeStone(center: const Offset(0.26, 0.39), width: 0.30, height: 0.14),
    _ChimeStone(center: const Offset(0.67, 0.35), width: 0.25, height: 0.13),
    _ChimeStone(center: const Offset(0.49, 0.51), width: 0.36, height: 0.16),
    _ChimeStone(center: const Offset(0.24, 0.65), width: 0.26, height: 0.13),
    _ChimeStone(center: const Offset(0.72, 0.66), width: 0.31, height: 0.15),
  ];
  late final AnimationController _ticker;
  int? _lastTouchedStone;

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat();
  }

  void _touch(Offset point, Size size) {
    var touchedIndex = -1;
    for (var index = _stones.length - 1; index >= 0; index--) {
      if (_stonePath(_stones[index], size).contains(point)) {
        touchedIndex = index;
        break;
      }
    }
    if (touchedIndex < 0) {
      _lastTouchedStone = null;
      return;
    }
    if (_lastTouchedStone == touchedIndex) return;
    _lastTouchedStone = touchedIndex;
    final stone = _stones[touchedIndex];
    stone.colorIndex = (stone.colorIndex + 1) % _colors.length;
    stone.pulseStartedAt = _clock.elapsedMilliseconds;
    HapticFeedback.selectionClick();
  }

  Path _stonePath(_ChimeStone stone, Size size) {
    final center = Offset(
      stone.center.dx * size.width,
      stone.center.dy * size.height,
    );
    final width = stone.width * size.width;
    final height = stone.height * size.height;
    final path = Path()
      ..moveTo(center.dx - width * 0.5, center.dy)
      ..cubicTo(
        center.dx - width * 0.52,
        center.dy - height * 0.42,
        center.dx - width * 0.18,
        center.dy - height * 0.60,
        center.dx + width * 0.08,
        center.dy - height * 0.46,
      )
      ..cubicTo(
        center.dx + width * 0.50,
        center.dy - height * 0.42,
        center.dx + width * 0.58,
        center.dy + height * 0.16,
        center.dx + width * 0.20,
        center.dy + height * 0.43,
      )
      ..cubicTo(
        center.dx - width * 0.16,
        center.dy + height * 0.64,
        center.dx - width * 0.56,
        center.dy + height * 0.36,
        center.dx - width * 0.5,
        center.dy,
      )
      ..close();
    return path;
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
      backgroundColor: const Color(0xFFDCEAE7),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(constraints.maxWidth, constraints.maxHeight);
            return Stack(
              children: [
                Positioned.fill(
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (event) => _touch(event.localPosition, size),
                    onPointerMove: (event) => _touch(event.localPosition, size),
                    onPointerUp: (_) => _lastTouchedStone = null,
                    onPointerCancel: (_) => _lastTouchedStone = null,
                    child: CustomPaint(
                      painter: _ChimeStonesPainter(
                        stones: _stones,
                        colors: _colors,
                        clock: _clock,
                        pathForStone: _stonePath,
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
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
                const Positioned(
                  top: 26,
                  left: 24,
                  right: 24,
                  child: IgnorePointer(
                    child: Text(
                      'Chime Stones',
                      textAlign: TextAlign.center,
                      style: TextStyle(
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
                      'Brush a stone and notice its color and gentle pulse.',
                      textAlign: TextAlign.center,
                      style: TextStyle(height: 1.5),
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

class _ChimeStonesPainter extends CustomPainter {
  _ChimeStonesPainter({
    required this.stones,
    required this.colors,
    required this.clock,
    required this.pathForStone,
    required super.repaint,
  });

  final List<_ChimeStone> stones;
  final List<Color> colors;
  final Stopwatch clock;
  final Path Function(_ChimeStone, Size) pathForStone;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE4F0EC), Color(0xFFC7DEDA), Color(0xFFD5E5E4)],
        ).createShader(rect),
    );

    final ripplePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var index = 0; index < 5; index++) {
      final center = Offset(
        size.width * (0.18 + index * 0.15),
        size.height * (0.27 + (index.isEven ? 0.05 : 0)),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: center,
          width: size.width * 0.22,
          height: 22 + index * 4,
        ),
        ripplePaint,
      );
    }

    final now = clock.elapsedMilliseconds;
    for (final stone in stones) {
      final path = pathForStone(stone, size);
      final bounds = path.getBounds();
      canvas.drawPath(
        path.shift(const Offset(0, 7)),
        Paint()..color = const Color(0xFF405D59).withValues(alpha: 0.18),
      );
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colors[stone.colorIndex].withValues(alpha: 0.96),
              colors[stone.colorIndex].withValues(alpha: 0.72),
            ],
          ).createShader(bounds),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );

      final pulseStartedAt = stone.pulseStartedAt;
      if (pulseStartedAt != null) {
        final pulse = (now - pulseStartedAt) / 1000;
        if (pulse < 1.3) {
          final ringPaint = Paint()
            ..color = colors[stone.colorIndex].withValues(
              alpha: (1 - pulse / 1.3).clamp(0, 0.55).toDouble(),
            )
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2;
          canvas.drawOval(bounds.inflate(pulse * 22), ringPaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ChimeStonesPainter oldDelegate) {
    return oldDelegate.stones != stones ||
        oldDelegate.clock != clock ||
        oldDelegate.colors != colors;
  }
}
