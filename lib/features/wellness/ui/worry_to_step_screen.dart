import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../extensions/build_context_extension.dart';
import '../../journal/ui/view_model/journal_view_model.dart';

enum _Step { situation, sort, choose, reflect }

class WorryToStepScreen extends ConsumerStatefulWidget {
  const WorryToStepScreen({super.key});

  @override
  ConsumerState<WorryToStepScreen> createState() => _WorryToStepScreenState();
}

class _WorryToStepScreenState extends ConsumerState<WorryToStepScreen> {
  static const _examples = [
    'A task I have been putting off',
    'A conversation I am worried about',
    'Something I cannot decide yet',
  ];

  final _situationController = TextEditingController();
  final _actionController = TextEditingController();
  final List<Offset> _pathPoints = [];
  _Step _step = _Step.situation;
  bool? _withinInfluence;
  bool _isSaving = false;
  bool _saved = false;

  String get _situation => _situationController.text.trim();
  String get _action => _actionController.text.trim();

  @override
  void dispose() {
    _situationController.dispose();
    _actionController.dispose();
    super.dispose();
  }

  void _continue() {
    FocusScope.of(context).unfocus();
    if (_step == _Step.situation && _situation.isNotEmpty) {
      setState(() => _step = _Step.sort);
    } else if (_step == _Step.sort && _withinInfluence != null) {
      setState(() => _step = _Step.choose);
    } else if (_step == _Step.choose &&
        (_withinInfluence != true || _action.isNotEmpty)) {
      setState(() => _step = _Step.reflect);
    } else if (_step == _Step.reflect) {
      context.pop();
    }
  }

  void _back() {
    if (_step == _Step.situation) {
      context.pop();
    } else {
      setState(() => _step = _Step.values[_step.index - 1]);
    }
  }

  Future<void> _saveReflection() async {
    if (_isSaving || _saved) return;
    setState(() => _isSaving = true);
    final disposition = _withinInfluence == true
        ? 'I identified one part within my influence.'
        : 'I chose to set this down for now because it is outside my control.';
    final content = [
      'Situation: $_situation',
      disposition,
      if (_action.isNotEmpty) 'A supportive next step: $_action',
    ].join('\n\n');

    try {
      await ref
          .read(journalViewModelProvider.notifier)
          .createEntry(
            title: 'Worry to One Small Step',
            contentText: content,
            tags: const ['wellness', 'reflection'],
          );
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saved = true;
      });
      context.showSuccessSnackBar('Reflection saved to your journal.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      context.showErrorSnackBar('Could not save your reflection: $error');
    }
  }

  void _addPathPoint(Offset point, Size size) {
    setState(() {
      _pathPoints.add(
        Offset(
          (point.dx / size.width).clamp(0.0, 1.0),
          (point.dy / size.height).clamp(0.0, 1.0),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final foreground = isDark
        ? const Color(0xFFF3F0EA)
        : const Color(0xFF302B34);
    final secondary = isDark
        ? const Color(0xFFC9C3D0)
        : const Color(0xFF696471);
    final pageColor = isDark
        ? const Color(0xFF201E27)
        : const Color(0xFFF8F4EC);
    final cardColor = isDark ? const Color(0xFF302D38) : Colors.white;

    return Scaffold(
      backgroundColor: pageColor,
      appBar: AppBar(
        leading: IconButton(
          onPressed: _back,
          tooltip: _step == _Step.situation ? 'Close' : 'Back',
          icon: Icon(
            _step == _Step.situation
                ? Icons.close_rounded
                : Icons.arrow_back_rounded,
          ),
        ),
        title: const Text('Worry to One Small Step'),
        backgroundColor: pageColor,
        foregroundColor: foreground,
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: _StepProgress(
                step: _step,
                foreground: foreground,
                secondary: secondary,
                isDark: isDark,
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: SingleChildScrollView(
                  key: ValueKey(_step),
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
                  child: _buildStep(
                    foreground: foreground,
                    secondary: secondary,
                    cardColor: cardColor,
                    isDark: isDark,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _canContinue ? _continue : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF648A70),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                  child: Text(_step == _Step.reflect ? 'Finish' : 'Continue'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool get _canContinue => switch (_step) {
    _Step.situation => _situation.isNotEmpty,
    _Step.sort => _withinInfluence != null,
    _Step.choose => _withinInfluence != true || _action.isNotEmpty,
    _Step.reflect => true,
  };

  Widget _buildStep({
    required Color foreground,
    required Color secondary,
    required Color cardColor,
    required bool isDark,
  }) {
    switch (_step) {
      case _Step.situation:
        return _buildSituation(foreground, secondary, cardColor);
      case _Step.sort:
        return _buildSort(foreground, secondary, cardColor, isDark);
      case _Step.choose:
        return _buildChoose(foreground, secondary, cardColor, isDark);
      case _Step.reflect:
        return _buildReflection(foreground, secondary, cardColor, isDark);
    }
  }

  Widget _buildSituation(Color foreground, Color secondary, Color cardColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(
          'What is taking up space in your mind?',
          'Name one situation in a few words. You do not need to solve it yet.',
          foreground,
          secondary,
        ),
        const SizedBox(height: 20),
        TextField(
          key: const ValueKey('worry-situation-input'),
          controller: _situationController,
          maxLength: 180,
          maxLines: 3,
          minLines: 2,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          style: TextStyle(color: foreground),
          decoration: _inputDecoration(
            'For example: I feel behind on a task...',
            cardColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Or start with a prompt',
          style: TextStyle(color: secondary, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        ..._examples.map(
          (example) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton.icon(
              onPressed: () {
                _situationController.text = example;
                _situationController.selection = TextSelection.collapsed(
                  offset: example.length,
                );
                setState(() {});
              },
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(example),
              style: OutlinedButton.styleFrom(
                foregroundColor: foreground,
                backgroundColor: cardColor,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                side: BorderSide(color: secondary.withValues(alpha: 0.2)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _PrivacyNote(color: secondary),
      ],
    );
  }

  Widget _buildSort(
    Color foreground,
    Color secondary,
    Color cardColor,
    bool isDark,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(
          'Which part is within your influence?',
          'Some things are only partly in our hands. Choose what feels most true right now; either answer is okay.',
          foreground,
          secondary,
        ),
        const SizedBox(height: 18),
        _InfluenceChoice(
          selected: _withinInfluence == true,
          title: 'Yes, I can influence one part',
          description: 'I may be able to choose a small next action.',
          icon: Icons.tune_rounded,
          accent: const Color(0xFF76A787),
          foreground: foreground,
          secondary: secondary,
          background: cardColor,
          onTap: () => setState(() => _withinInfluence = true),
        ),
        const SizedBox(height: 12),
        _InfluenceChoice(
          selected: _withinInfluence == false,
          title: 'Not something I can control right now',
          description: 'I can set it down for this moment.',
          icon: Icons.spa_outlined,
          accent: const Color(0xFF8592B1),
          foreground: foreground,
          secondary: secondary,
          background: cardColor,
          onTap: () => setState(() => _withinInfluence = false),
        ),
        const SizedBox(height: 18),
        _InfoCard(
          text:
              'You can come back to this choice later. “Not now” does not mean “never.”',
          foreground: foreground,
          background: isDark
              ? const Color(0xFF383440)
              : const Color(0xFFEDEAF4),
          icon: Icons.lightbulb_outline_rounded,
        ),
      ],
    );
  }

  Widget _buildChoose(
    Color foreground,
    Color secondary,
    Color cardColor,
    bool isDark,
  ) {
    final canAct = _withinInfluence == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(
          canAct ? 'Choose one small next step' : 'Set it down for this moment',
          canAct
              ? 'Make it specific and small enough to begin. It is a possibility, not a promise.'
              : 'You do not have to solve everything now. If useful, name one kind thing you can do while this is unresolved.',
          foreground,
          secondary,
        ),
        const SizedBox(height: 16),
        TextField(
          key: const ValueKey('worry-step-input'),
          controller: _actionController,
          maxLength: 120,
          maxLines: 2,
          minLines: 1,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          style: TextStyle(color: foreground),
          decoration: _inputDecoration(
            canAct
                ? 'For example: Open the document and work for five minutes'
                : 'Optional: Take a short walk, ask for support...',
            cardColor,
          ),
        ),
        if (canAct)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'Keep it concrete: what could you do, and when?',
              style: TextStyle(color: secondary, fontSize: 13),
            ),
          ),
        const SizedBox(height: 8),
        Text(
          canAct
              ? 'Trace a path toward your first step'
              : 'Trace a path to pause',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: foreground,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          canAct
              ? 'Draw a simple line from “now” toward “begin.”'
              : 'Draw a line outward as a gesture of setting it aside.',
          textAlign: TextAlign.center,
          style: TextStyle(color: secondary, fontSize: 13),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 190,
          child: _PathPad(
            key: const ValueKey('worry-action-path'),
            points: _pathPoints,
            isDark: isDark,
            onPoint: _addPathPoint,
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _pathPoints.isEmpty
                ? null
                : () => setState(_pathPoints.clear),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Clear path'),
          ),
        ),
        _PrivacyNote(color: secondary),
      ],
    );
  }

  Widget _buildReflection(
    Color foreground,
    Color secondary,
    Color cardColor,
    bool isDark,
  ) {
    final canAct = _withinInfluence == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(
          canAct ? Icons.wb_twilight_rounded : Icons.spa_outlined,
          size: 42,
          color: const Color(0xFF83A88A),
        ),
        const SizedBox(height: 12),
        _heading(
          canAct ? 'A beginning, not the whole solution' : 'You can pause here',
          'Notice what feels manageable now. You can revise your choice or simply finish.',
          foreground,
          secondary,
          centered: true,
        ),
        const SizedBox(height: 20),
        _SummaryCard(
          title: 'The situation',
          content: _situation,
          icon: Icons.cloud_outlined,
          foreground: foreground,
          secondary: secondary,
          background: cardColor,
        ),
        const SizedBox(height: 10),
        _SummaryCard(
          title: canAct ? 'Within my influence' : 'What I can set down for now',
          content: canAct
              ? 'I can influence one part.'
              : 'This is outside my control right now.',
          icon: canAct ? Icons.tune_rounded : Icons.spa_outlined,
          foreground: foreground,
          secondary: secondary,
          background: cardColor,
        ),
        if (_action.isNotEmpty) ...[
          const SizedBox(height: 10),
          _SummaryCard(
            title: canAct ? 'My possible next step' : 'A supportive action',
            content: _action,
            icon: Icons.directions_walk_rounded,
            foreground: foreground,
            secondary: secondary,
            background: cardColor,
          ),
        ],
        if (_pathPoints.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 112,
            child: _PathPreview(points: _pathPoints, isDark: isDark),
          ),
        ],
        const SizedBox(height: 16),
        _InfoCard(
          text: canAct
              ? 'A small step is an experiment, not a guarantee. Adjust it whenever you need.'
              : 'Setting something down for now does not mean it no longer matters.',
          foreground: foreground,
          background: isDark
              ? const Color(0xFF383440)
              : const Color(0xFFEDEAF4),
        ),
        const SizedBox(height: 16),
        if (_saved)
          const _SavedNotice()
        else
          OutlinedButton.icon(
            onPressed: _isSaving ? null : _saveReflection,
            icon: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.bookmark_add_outlined),
            label: Text(_isSaving ? 'Saving...' : 'Save reflection to journal'),
            style: OutlinedButton.styleFrom(
              foregroundColor: foreground,
              padding: const EdgeInsets.symmetric(vertical: 13),
              side: BorderSide(color: secondary.withValues(alpha: 0.35)),
            ),
          ),
        const SizedBox(height: 8),
        Text(
          'Saving is optional. This reflection is not added to your journal unless you choose to save it.',
          textAlign: TextAlign.center,
          style: TextStyle(color: secondary, fontSize: 12, height: 1.4),
        ),
      ],
    );
  }

  Widget _heading(
    String title,
    String description,
    Color foreground,
    Color secondary, {
    bool centered = false,
  }) {
    return Column(
      crossAxisAlignment: centered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text(
          title,
          textAlign: centered ? TextAlign.center : TextAlign.start,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          description,
          textAlign: centered ? TextAlign.center : TextAlign.start,
          style: TextStyle(color: secondary, height: 1.45),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration(String hint, Color background) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: background,
      alignLabelWithHint: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(
          color: context.dividerColor.withValues(alpha: 0.2),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Color(0xFF78A788), width: 1.5),
      ),
    );
  }
}

class _StepProgress extends StatelessWidget {
  const _StepProgress({
    required this.step,
    required this.foreground,
    required this.secondary,
    required this.isDark,
  });

  final _Step step;
  final Color foreground;
  final Color secondary;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    const labels = ['Notice', 'Sort', 'Choose', 'Reflect'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(_Step.values.length, (index) {
            return Expanded(
              child: Container(
                height: 5,
                margin: EdgeInsets.only(
                  right: index == _Step.values.length - 1 ? 0 : 6,
                ),
                decoration: BoxDecoration(
                  color: index <= step.index
                      ? const Color(0xFF78A788)
                      : isDark
                      ? const Color(0xFF49464F)
                      : const Color(0xFFE3E0DA),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 8),
        Text(
          '${step.index + 1} of ${labels.length} · ${labels[step.index]}',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: secondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _InfluenceChoice extends StatelessWidget {
  const _InfluenceChoice({
    required this.selected,
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
    required this.foreground,
    required this.secondary,
    required this.background,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String description;
  final IconData icon;
  final Color accent;
  final Color foreground;
  final Color secondary;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? accent : secondary.withValues(alpha: 0.18),
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: accent.withValues(alpha: 0.18),
                foregroundColor: accent,
                child: Icon(icon),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: foreground,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: TextStyle(color: secondary, height: 1.35),
                    ),
                  ],
                ),
              ),
              if (selected) Icon(Icons.check_circle_rounded, color: accent),
            ],
          ),
        ),
      ),
    );
  }
}

class _PathPad extends StatelessWidget {
  const _PathPad({
    super.key,
    required this.points,
    required this.isDark,
    required this.onPoint,
  });

  final List<Offset> points;
  final bool isDark;
  final void Function(Offset point, Size size) onPoint;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (details) => onPoint(details.localPosition, size),
          onPanUpdate: (details) => onPoint(details.localPosition, size),
          onTapDown: (details) => onPoint(details.localPosition, size),
          child: CustomPaint(
            painter: _PathPainter(points: points, isDark: isDark),
            child: const SizedBox.expand(),
          ),
        );
      },
    );
  }
}

class _PathPreview extends StatelessWidget {
  const _PathPreview({required this.points, required this.isDark});

  final List<Offset> points;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PathPainter(points: points, isDark: isDark),
      child: const SizedBox.expand(),
    );
  }
}

class _PathPainter extends CustomPainter {
  const _PathPainter({required this.points, required this.isDark});

  final List<Offset> points;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final base = isDark ? const Color(0xFF34313A) : const Color(0xFFEDE4D5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(20)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            base,
            isDark ? const Color(0xFF403A42) : const Color(0xFFE3D6C1),
          ],
        ).createShader(rect),
    );

    final contourPaint = Paint()
      ..color = (isDark ? Colors.white : const Color(0xFF8A765C)).withValues(
        alpha: 0.12,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var index = 0; index < 3; index++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(size.width / 2, size.height * (0.25 + index * 0.25)),
          width: size.width * 0.92,
          height: 20 + index * 4,
        ),
        contourPaint,
      );
    }

    _drawAnchor(canvas, Offset(28, size.height / 2), 'NOW');
    _drawAnchor(canvas, Offset(size.width - 28, size.height / 2), 'NEXT');

    if (points.isEmpty) return;
    final path = Path()
      ..moveTo(points.first.dx * size.width, points.first.dy * size.height);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx * size.width, point.dy * size.height);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF648A70).withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 19
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF527C61)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _drawAnchor(Canvas canvas, Offset center, String label) {
    canvas.drawCircle(
      center,
      6,
      Paint()..color = const Color(0xFF648A70).withValues(alpha: 0.78),
    );
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: isDark ? const Color(0xFFD0C9D3) : const Color(0xFF71675D),
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy + 11),
    );
  }

  @override
  bool shouldRepaint(covariant _PathPainter oldDelegate) {
    return oldDelegate.points != points || oldDelegate.isDark != isDark;
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.title,
    required this.content,
    required this.icon,
    required this.foreground,
    required this.secondary,
    required this.background,
  });

  final String title;
  final String content;
  final IconData icon;
  final Color foreground;
  final Color secondary;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: secondary.withValues(alpha: 0.15)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF78A788)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: secondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  content,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.text,
    required this.foreground,
    required this.background,
    this.icon,
  });

  final String text;
  final Color foreground;
  final Color background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, color: foreground),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(text, style: TextStyle(color: foreground, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.lock_outline_rounded, size: 16, color: color),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            'This stays in the activity unless you choose to save it.',
            style: TextStyle(color: color, fontSize: 12, height: 1.35),
          ),
        ),
      ],
    );
  }
}

class _SavedNotice extends StatelessWidget {
  const _SavedNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF648A70).withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        children: [
          Icon(Icons.check_circle_outline_rounded, color: Color(0xFF648A70)),
          SizedBox(width: 10),
          Expanded(child: Text('Saved to your journal.')),
        ],
      ),
    );
  }
}
