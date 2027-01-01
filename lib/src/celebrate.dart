import 'dart:math';

import 'package:flutter/material.dart';

import 'appearance.dart';

/// Confetti over the whole app for a moment (the subscription was renewed). Nothing under it is blocked.
void celebrate(BuildContext context) {
  if (MediaQuery.disableAnimationsOf(context)) return;
  late final OverlayEntry e;
  e = OverlayEntry(
    builder: (_) => IgnorePointer(child: _Confetti(onDone: () => e.remove())),
  );
  Overlay.of(context).insert(e);
}

class _Confetti extends StatefulWidget {
  final VoidCallback onDone;
  const _Confetti({required this.onDone});

  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final _run = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))
    ..forward().whenComplete(widget.onDone);
  static final _bits = List.generate(110, (i) {
    final r = Random(i);
    final side = i.isEven ? -1.0 : 1.0; // shot from both lower corners
    return (
      side: side,
      angle: -pi / 2 - side * (.12 + .55 * r.nextDouble()), // up and inwards
      speed: .75 + .75 * r.nextDouble(),
      size: 5 + 6 * r.nextDouble(),
      spin: 4 + 10 * r.nextDouble(),
      color: i % 5,
      round: r.nextInt(3) == 0,
    );
  });

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.infinite, painter: _ConfettiPainter(_run, _bits));
}

typedef _Bit = ({double side, double angle, double speed, double size, double spin, int color, bool round});

class _ConfettiPainter extends CustomPainter {
  final Animation<double> run;
  final List<_Bit> bits;
  _ConfettiPainter(this.run, this.bits) : super(repaint: run);

  @override
  void paint(Canvas canvas, Size size) {
    final t = run.value * 2.8; // seconds
    final colors = [palette.accent, palette.accent2, const Color(0xFFFFC857), const Color(0xFFFF6B9D), palette.fg];
    final fade = ((1 - run.value) / .3).clamp(0.0, 1.0);
    for (final b in bits) {
      final slow = (1 - exp(-1.9 * t)) / 1.9; // the air stops it, then it flutters down
      final x = size.width * (b.side < 0 ? 0 : 1) + cos(b.angle) * b.speed * size.height * 1.5 * slow;
      final y = size.height * .92 + sin(b.angle) * b.speed * size.height * 1.5 * slow + size.height * .14 * t * t;
      canvas.save();
      canvas.translate(x + 7 * sin(t * b.spin * .6), y);
      canvas.rotate(t * b.spin);
      canvas.scale(1, cos(t * b.spin).abs() * .8 + .2); // turning over
      final paint = Paint()..color = colors[b.color].withValues(alpha: fade);
      final r = Rect.fromCenter(center: Offset.zero, width: b.size, height: b.round ? b.size : b.size * 1.7);
      b.round
          ? canvas.drawOval(r, paint)
          : canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter o) => false;
}
