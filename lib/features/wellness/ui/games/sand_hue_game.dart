import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class SandHueGame extends StatefulWidget {
  const SandHueGame({super.key});

  @override
  State<SandHueGame> createState() => _SandHueGameState();
}

class _SandDot {
  const _SandDot(this.position);

  final Offset position;
}

class _SandStroke {
  _SandStroke(this.color);

  final Color color;
  final List<_SandDot> dots = [];
  int? completedAt;
}

class _SandHueGameState extends State<SandHueGame>
    with SingleTickerProviderStateMixin {
  static const _grooveLifetime = 8500;
  static const _palette = [
    Color(0xFF77A888),
    Color(0xFFD57766),
    Color(0xFF718FB8),
    Color(0xFFA17FAE),
    Color(0xFFD1A949),
  ];

  final Stopwatch _clock = Stopwatch()..start();
  final List<_SandStroke> _strokes = [];
  late final AnimationController _ticker;
  _SandStroke? _activeStroke;
  int _lastPrune = 0;
  int _selectedColorIndex = 0;

  @override
  void initState() {
    super.initState();
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..addListener(_prune);
    _ticker.repeat();
  }

  void _prune() {
    final now = _clock.elapsedMilliseconds;
    if (now - _lastPrune < 350) return;
    _lastPrune = now;
    final oldCount = _strokes.length;
    _strokes.removeWhere((stroke) {
      final completedAt = stroke.completedAt;
      return completedAt != null && now - completedAt >= _grooveLifetime;
    });
    if (_strokes.length != oldCount && mounted) setState(() {});
  }

  void _startStroke(Offset position) {
    final stroke = _SandStroke(_palette[_selectedColorIndex]);
    stroke.dots.add(_SandDot(position));
    setState(() {
      _strokes.add(stroke);
      _activeStroke = stroke;
    });
  }

  void _continueStroke(Offset position) {
    final stroke = _activeStroke;
    if (stroke == null) return;
    if (stroke.dots.isEmpty) {
      stroke.dots.add(_SandDot(position));
      return;
    }
    final previous = stroke.dots.last.position;
    final distance = (position - previous).distance;
    if (distance < 4) return;
    final steps = math.min(48, (distance / 5).ceil());
    for (var step = 1; step <= steps; step++) {
      stroke.dots.add(_SandDot(Offset.lerp(previous, position, step / steps)!));
    }
  }

  void _finishStroke() {
    final stroke = _activeStroke;
    if (stroke == null) return;
    stroke.completedAt = _clock.elapsedMilliseconds;
    _activeStroke = null;
  }

  void _undoStroke() {
    if (_strokes.isEmpty) return;
    setState(() {
      _activeStroke = null;
      _strokes.removeLast();
    });
  }

  void _clearStrokes() {
    if (_strokes.isEmpty) return;
    setState(() {
      _activeStroke = null;
      _strokes.clear();
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isDark
        ? const Color(0xFFF2EEE6)
        : const Color(0xFF3D342B);
    final secondary = isDark
        ? const Color(0xFFCBC4BB)
        : const Color(0xFF756A5D);

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF211F25)
          : const Color(0xFFF2E8D7),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (details) => _startStroke(details.localPosition),
                onPanUpdate: (details) =>
                    _continueStroke(details.localPosition),
                onPanEnd: (_) => _finishStroke(),
                onPanCancel: _finishStroke,
                child: CustomPaint(
                  painter: _SandPainter(
                    strokes: _strokes,
                    clock: _clock,
                    isDark: isDark,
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
                icon: Icon(Icons.close_rounded, color: foreground),
              ),
            ),
            Positioned(
              top: 26,
              left: 24,
              right: 24,
              child: IgnorePointer(
                child: Text(
                  'Sand & Hue',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 12,
              left: 24,
              right: 24,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xE6323035)
                      : const Color(0xEFFFFFFF),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: foreground.withValues(alpha: 0.12)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Hue',
                          style: TextStyle(
                            color: foreground,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: List.generate(_palette.length, (index) {
                                final selected = index == _selectedColorIndex;
                                return Tooltip(
                                  message: 'Select hue ${index + 1}',
                                  child: Semantics(
                                    button: true,
                                    selected: selected,
                                    label: 'Sand hue ${index + 1}',
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: () => setState(
                                        () => _selectedColorIndex = index,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 160,
                                          ),
                                          width: selected ? 30 : 24,
                                          height: selected ? 30 : 24,
                                          decoration: BoxDecoration(
                                            color: _palette[index],
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: selected
                                                  ? foreground
                                                  : foreground.withValues(
                                                      alpha: 0.28,
                                                    ),
                                              width: selected ? 2.5 : 1,
                                            ),
                                            boxShadow: selected
                                                ? [
                                                    BoxShadow(
                                                      color: _palette[index]
                                                          .withValues(
                                                            alpha: 0.4,
                                                          ),
                                                      blurRadius: 10,
                                                    ),
                                                  ]
                                                : null,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: _strokes.isEmpty ? null : _undoStroke,
                          tooltip: 'Undo last groove',
                          visualDensity: VisualDensity.compact,
                          style: IconButton.styleFrom(
                            foregroundColor: foreground,
                            disabledForegroundColor: secondary.withValues(
                              alpha: 0.45,
                            ),
                          ),
                          icon: const Icon(Icons.undo_rounded),
                        ),
                        IconButton(
                          onPressed: _strokes.isEmpty ? null : _clearStrokes,
                          tooltip: 'Clear all grooves',
                          visualDensity: VisualDensity.compact,
                          style: IconButton.styleFrom(
                            foregroundColor: foreground,
                            disabledForegroundColor: secondary.withValues(
                              alpha: 0.45,
                            ),
                          ),
                          icon: const Icon(Icons.delete_sweep_outlined),
                        ),
                      ],
                    ),
                    Text(
                      'Glide through the sand. Each groove gently fades away.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: secondary, height: 1.3),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SandPainter extends CustomPainter {
  _SandPainter({
    required this.strokes,
    required this.clock,
    required this.isDark,
    required super.repaint,
  });

  final List<_SandStroke> strokes;
  final Stopwatch clock;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF211F25), Color(0xFF302B33), Color(0xFF25232B)]
              : const [Color(0xFFF2E8D7), Color(0xFFE7D8BF), Color(0xFFECE4D5)],
        ).createShader(rect),
    );

    final contourPaint = Paint()
      ..color = (isDark ? const Color(0xFFC9BCA8) : const Color(0xFFBDAE94))
          .withValues(alpha: isDark ? 0.12 : 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var index = 0; index < 7; index++) {
      final y = size.height * (0.18 + index * 0.11);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.width * 0.5, y),
          width: size.width * (1.1 + (index.isEven ? 0.06 : 0)),
          height: 45 + index * 3,
        ),
        contourPaint,
      );
    }

    final now = clock.elapsedMilliseconds;
    for (final stroke in strokes) {
      if (stroke.dots.isEmpty) continue;
      final completedAt = stroke.completedAt;
      final fade = completedAt == null
          ? 1.0
          : 1 -
                Curves.easeInOutCubic.transform(
                  ((now - completedAt) / _SandHueGameState._grooveLifetime)
                      .clamp(0.0, 1.0),
                );
      if (fade <= 0) continue;
      final points = stroke.dots.map((dot) => dot.position).toList();

      if (points.length == 1) {
        final point = points.single;
        canvas.drawCircle(
          point.translate(0, 4),
          5,
          Paint()..color = _grooveShadow.withValues(alpha: 0.3 * fade),
        );
        canvas.drawCircle(
          point,
          3.5,
          Paint()..color = stroke.color.withValues(alpha: 0.7 * fade),
        );
        continue;
      }

      final groovePath = Path()..moveTo(points.first.dx, points.first.dy);
      for (var index = 1; index < points.length; index++) {
        final previous = points[index - 1];
        final current = points[index];
        final before = index > 1 ? points[index - 2] : previous;
        final after = index + 1 < points.length ? points[index + 1] : current;
        final control1 = previous + (current - before) / 6;
        final control2 = current - (after - previous) / 6;
        groovePath.cubicTo(
          control1.dx,
          control1.dy,
          control2.dx,
          control2.dy,
          current.dx,
          current.dy,
        );
      }

      canvas.drawPath(
        groovePath.shift(const Offset(0, 5)),
        Paint()
          ..color = _grooveShadow.withValues(alpha: 0.36 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 23
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawPath(
        groovePath,
        Paint()
          ..color = stroke.color.withValues(alpha: 0.7 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 17
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        groovePath,
        Paint()
          ..color = _grooveCenter.withValues(alpha: 0.24 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        groovePath.shift(const Offset(0, -2)),
        Paint()
          ..color = _grooveHighlight.withValues(
            alpha: (isDark ? 0.2 : 0.5) * fade,
          )
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  Color get _grooveShadow =>
      isDark ? const Color(0xFF100F14) : const Color(0xFF66543E);

  Color get _grooveCenter =>
      isDark ? const Color(0xFF211F25) : const Color(0xFF493B2D);

  Color get _grooveHighlight =>
      isDark ? const Color(0xFFE4DBCC) : const Color(0xFFFFF8E8);

  @override
  bool shouldRepaint(covariant _SandPainter oldDelegate) {
    return oldDelegate.strokes != strokes ||
        oldDelegate.clock != clock ||
        oldDelegate.isDark != isDark;
  }
}
