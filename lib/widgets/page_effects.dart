import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models/reading_theme.dart';

/// Warmth, dimming and paper grain, drawn over the page. Touches pass through.
class PageEffects extends StatelessWidget {
  const PageEffects({required this.theme, super.key});
  final ReadingTheme theme;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (theme.grain > 0)
          RepaintBoundary(child: CustomPaint(painter: _Grain(theme.grain, dark: theme.isDark))),
        if (theme.warmth > 0) ColoredBox(color: const Color(0xFFFF8A1F).withValues(alpha: theme.warmth * 0.28)),
        if (theme.dim > 0) ColoredBox(color: Colors.black.withValues(alpha: theme.dim)),
      ],
    ),
  );
}

class _Grain extends CustomPainter {
  _Grain(this.strength, {required this.dark});
  final double strength;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(7); // Fixed, so the paper does not shimmer.
    final paint = Paint()
      ..strokeWidth = 0.8
      ..color = (dark ? Colors.white : const Color(0xFF6B4E2E)).withValues(alpha: 0.05 + strength * 0.16);
    final fibres = (size.width * size.height / 260).clamp(0, 9000).toInt();
    for (var i = 0; i < fibres; i++) {
      final start = Offset(random.nextDouble() * size.width, random.nextDouble() * size.height);
      final angle = random.nextDouble() * math.pi, length = 0.6 + random.nextDouble() * 3;
      canvas.drawLine(start, start + Offset(math.cos(angle), math.sin(angle)) * length, paint);
    }
  }

  @override
  bool shouldRepaint(_Grain old) => old.strength != strength || old.dark != dark;
}

/// A clear band with the rest of the page faded. Drag the handle to move it.
class ReadingRuler extends StatefulWidget {
  const ReadingRuler({required this.theme, super.key});
  final ReadingTheme theme;

  @override
  State<ReadingRuler> createState() => _ReadingRulerState();
}

class _ReadingRulerState extends State<ReadingRuler> {
  double _centre = 0.35;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final band = 34 * widget.theme.fontSize * widget.theme.lineHeight;
      final double top = (box.maxHeight * _centre - band / 2).clamp(0.0, math.max(0.0, box.maxHeight - band));
      final fade = widget.theme.background.withValues(alpha: 0.72);
      return Stack(
        children: [
          Positioned(top: 0, left: 0, right: 0, height: top, child: IgnorePointer(child: ColoredBox(color: fade))),
          Positioned(
            top: top + band, left: 0, right: 0, bottom: 0,
            child: IgnorePointer(child: ColoredBox(color: fade)),
          ),
          Positioned(
            top: top + band / 2 - 28, right: 0, width: 36, height: 56,
            child: Semantics(
              label: 'Move reading ruler',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: (d) =>
                    setState(() => _centre = (_centre + d.delta.dy / box.maxHeight).clamp(0.05, 0.95)),
                child: Icon(Icons.drag_indicator, color: widget.theme.text.withValues(alpha: 0.55)),
              ),
            ),
          ),
        ],
      );
    },
  );
}
