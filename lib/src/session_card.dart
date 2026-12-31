import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'appearance.dart';
import 'monitor.dart';
import 'secrets.dart';

/// "1:04:09"
String formatElapsed(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.inHours}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
}

/// Digits of one width: a running number does not shake the text around it.
const tabular = [FontFeature.tabularFigures()];

/// The connection now: how long, how much went through, the last minute's speed as a live graph.
class SessionCard extends StatefulWidget {
  final Monitor? monitor; // null = not connected (the edit mode's preview)
  final DateTime? since;
  const SessionCard({super.key, required this.monitor, required this.since});

  @override
  State<SessionCard> createState() => _SessionCardState();
}

class _SessionCardState extends State<SessionCard> {
  late final Timer _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  Widget _total(IconData icon, Color color, int bytes) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: color, weight: 700),
      const SizedBox(width: 4),
      Text(
        formatBytes(bytes),
        style: TextStyle(color: palette.fg, fontSize: 14, fontWeight: FontWeight.w700, fontFeatures: tabular),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final p = palette, m = widget.monitor, since = widget.since;
    final left = since == null ? Duration.zero : DateTime.now().difference(since);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: p.surface, image: panelImage, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('В сети', style: TextStyle(color: p.muted, fontSize: 13)),
                      const SizedBox(height: 2),
                      FittedBox(
                        child: Text(
                          formatElapsed(left.isNegative ? Duration.zero : left),
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            height: 1.1,
                            fontFeatures: tabular,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _total(Symbols.arrow_downward_rounded, p.accent2, m?.totalDown ?? 0),
                    const SizedBox(height: 6),
                    _total(Symbols.arrow_upward_rounded, p.accent, m?.totalUp ?? 0),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: 64, child: RepaintBoundary(child: SpeedGraph(monitor: m))),
        ],
      ),
    );
  }
}

/// The last minute's download (filled) and upload (line). Slides left without jumps: each second's new point
/// comes in from the right edge, and the scale eases to the new maximum.
class SpeedGraph extends StatefulWidget {
  final Monitor? monitor;
  const SpeedGraph({super.key, required this.monitor});

  @override
  State<SpeedGraph> createState() => _SpeedGraphState();
}

class _SpeedGraphState extends State<SpeedGraph> with SingleTickerProviderStateMixin {
  static const _floor = 64.0 * 1024; // B/s: background noise stays flat at the bottom
  late final _slide = AnimationController(vsync: this, duration: const Duration(seconds: 1), value: 1);
  double _from = _floor, _to = _floor; // the scale before / after this second

  void _tick() {
    final m = widget.monitor!;
    _from = _from + (_to - _from) * _slide.value;
    _to = [_floor, ...m.downs.map((v) => v * 1.15), ...m.ups.map((v) => v * 1.15)].reduce(max);
    _slide.forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    widget.monitor?.traffic.addListener(_tick);
  }

  @override
  void didUpdateWidget(SpeedGraph old) {
    super.didUpdateWidget(old);
    if (old.monitor == widget.monitor) return;
    old.monitor?.traffic.removeListener(_tick);
    widget.monitor?.traffic.addListener(_tick);
  }

  @override
  void dispose() {
    widget.monitor?.traffic.removeListener(_tick);
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _slide,
    builder: (context, _) => CustomPaint(
      size: Size.infinite,
      painter: _GraphPainter(
        downs: widget.monitor?.downs ?? const [],
        ups: widget.monitor?.ups ?? const [],
        t: _slide.value,
        top: _from + (_to - _from) * Curves.easeOut.transform(_slide.value),
        down: palette.accent2,
        up: palette.accent,
      ),
    ),
  );
}

class _GraphPainter extends CustomPainter {
  final List<int> downs, ups;
  final double t, top;
  final Color down, up;
  const _GraphPainter({
    required this.downs,
    required this.ups,
    required this.t,
    required this.top,
    required this.down,
    required this.up,
  });

  /// A smooth line through [v], the newest at the right edge; seconds before the start are zeros.
  Path _line(List<int> v, Size s) {
    const n = Monitor.historyLength;
    final dx = s.width / (n - 2);
    Offset at(int i) {
      // i = 0 the newest; it slides in from one step outside
      final value = i < v.length ? v[v.length - 1 - i] : 0;
      return Offset(s.width - (i - 1 + t) * dx, s.height - 2 - (s.height - 6) * (value / top).clamp(0, 1));
    }

    var a = at(0);
    final path = Path()..moveTo(a.dx, a.dy);
    for (var i = 1; i <= n; i++) {
      final b = at(i), mid = (a.dx + b.dx) / 2;
      path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
      a = b;
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final d = _line(downs, size);
    final r = d.getBounds();
    final area = Path.from(d)
      ..lineTo(r.left, size.height)
      ..lineTo(r.right, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [down.withValues(alpha: .38), down.withValues(alpha: .02)],
        ).createShader(Offset.zero & size),
    );
    Paint stroke(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeJoin = StrokeJoin.round
      ..color = c;
    canvas.drawPath(_line(ups, size), stroke(up.withValues(alpha: .85), 1.5));
    canvas.drawPath(d, stroke(down, 2));
  }

  @override
  bool shouldRepaint(_GraphPainter o) => true; // the lists change in place, one frame per slide step
}
