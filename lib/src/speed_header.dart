import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'appearance.dart';
import 'monitor.dart';
import 'rolling_text.dart';
import 'secrets.dart';

/// "1:04:09"
String formatElapsed(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.inHours}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
}

/// Digits of one width: a running number does not shake the text around it.
const tabular = [FontFeature.tabularFigures()];

/// The top of the home screen: the name and, while connected, two speed chips. A tap melts the chips into one
/// big card (time, traffic, the last minute's graph), a tap on the card melts it back.
class SpeedHeader extends StatefulWidget {
  final Animation<double> open; // 0 = chips, 1 = the card; a spring, so it runs a little past both
  final double Function() velocity; // of [open]: what makes the name wobble
  final bool shown; // connected: without the VPN there is nothing to show
  final Monitor? monitor;
  final DateTime? since;
  final VoidCallback onTap;
  const SpeedHeader({
    super.key,
    required this.open,
    required this.velocity,
    required this.shown,
    required this.monitor,
    required this.since,
    required this.onTap,
  });

  @override
  State<SpeedHeader> createState() => _SpeedHeaderState();
}

/// The minute under the finger: kept still while it is looked at. [at] = seconds ago.
typedef Held = ({List<int> downs, List<int> ups, int at});

class _SpeedHeaderState extends State<SpeedHeader> {
  Held? _held;

  /// A finger held on the graph or moved along it: the card shows that second.
  void _hold(double x, double width) {
    final m = widget.monitor, h = _held;
    final downs = h?.downs ?? [...?m?.downs], ups = h?.ups ?? [...?m?.ups];
    if (downs.isEmpty) return;
    final at = ((width - x) / SpeedGraph.step(width)).round().clamp(0, downs.length - 1);
    if (h?.at == at) return;
    buzz(HapticFeedback.selectionClick);
    setState(() => _held = (downs: downs, ups: ups, at: at));
  }

  void _letGo() => setState(() => _held = null);

  static const _row = 44.0, _cardTop = 52.0, _card = 226.0;
  static const _chipTop = 6.0, _chipHeight = 32.0, _gap = 6.0;

  /// The number of a chip; the same one grows and moves into the card.
  Widget _speed(IconData icon, Color color, int? bytes) {
    final p = palette, parts = bytes == null ? ['—'] : formatSpeed(bytes).split(' ');
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: bytes == null ? p.muted : color, weight: 700),
        const SizedBox(width: 3),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            RollingText(
              parts.first,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.fg, fontFeatures: tabular),
            ),
            for (final unit in parts.skip(1))
              Text(
                ' $unit',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: p.muted),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) =>
        AnimatedBuilder(animation: widget.open, builder: (context, _) => _at(box.maxWidth, widget.open.value)),
  );

  Widget _at(double w, double v) {
    final shown = widget.shown, m = shown ? widget.monitor : null, t = v.clamp(0.0, 1.0);
    final h = t > .5 ? _held : null;
    // drops: the chips fall first (the top edge early, the bottom one with the spring), then spread and join
    final fall = Curves.easeOut.transform((t / .55).clamp(0, 1));
    final join = Curves.easeInOut.transform(((t - .25) / .75).clamp(0, 1));
    double mix(double a, double b) => a + (b - a) * join;
    final chip = (min(202.0, w * .52) - _gap) / 2;
    final top = _chipTop + (_cardTop - _chipTop) * fall;
    final bottom = _chipTop + _chipHeight + (_cardTop + _card - _chipTop - _chipHeight) * max(v, 0.0);
    final pop = max(-v, 0.0) * 30; // closing: the chips swell a little before they settle
    final down = Rect.fromLTRB(mix(w - 2 * chip - _gap, 0), top, mix(w - chip - _gap, w / 2), bottom).inflate(pop);
    final up = Rect.fromLTRB(mix(w - chip, w / 2), top, w, bottom).inflate(pop);
    final jelly = (widget.velocity() * .012).clamp(-.1, .1);

    Widget number(Rect r, Widget child) => Positioned(
      left: r.left + mix(9, 18),
      top: top + mix(7, 42),
      width: r.width - mix(18, 30),
      height: mix(18, 28),
      child: FittedBox(alignment: Alignment.centerLeft, child: child),
    );

    return SizedBox(
      height: max(_row, bottom),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: 0,
            width: w - 2 * chip - _gap - 10,
            height: _row,
            child: Transform.scale(
              alignment: Alignment.centerLeft,
              scaleX: 1 + jelly,
              scaleY: 1 - jelly,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    Image.asset('assets/icon/icon.png', width: 30, height: 30, filterQuality: FilterQuality.medium),
                    const SizedBox(width: 10),
                    const Text(
                      'NetKings',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: .2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !shown,
              child: AnimatedOpacity(
                opacity: shown ? 1 : 0,
                duration: const Duration(milliseconds: 400),
                child: ClipPath(
                  clipper: _DropsClipper(down, up, outer: mix(16, 24), inner: 16 * (1 - join)),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: palette.surface, image: panelImage),
                        ),
                      ),
                      if (join > .3)
                        Positioned(
                          left: 0,
                          right: 0,
                          top: top,
                          height: max(_card, bottom - top),
                          child: Opacity(
                            opacity: ((join - .5) * 2).clamp(0, 1),
                            child: _Details(monitor: m, since: widget.since, held: h),
                          ),
                        ),
                      Positioned.fill(
                        child: ListenableBuilder(
                          listenable: m?.traffic ?? kAlwaysDismissedAnimation,
                          builder: (_, _) => Stack(
                            children: [
                              number(
                                down,
                                _speed(
                                  Symbols.arrow_downward_rounded,
                                  palette.accent2,
                                  h == null ? m?.down : h.downs[h.downs.length - 1 - h.at],
                                ),
                              ),
                              number(
                                up,
                                _speed(
                                  Symbols.arrow_upward_rounded,
                                  palette.accent,
                                  h == null ? m?.up : h.ups[h.ups.length - 1 - h.at],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: Semantics(
                          container: true,
                          button: true,
                          label: t > .5 ? 'Свернуть график скорости' : 'Развернуть график скорости',
                          child: Material(
                            type: MaterialType.transparency,
                            child: InkWell(onTap: widget.onTap),
                          ),
                        ),
                      ),
                      if (t > .5)
                        Positioned.fill(
                          top: top + _Details.graphTop,
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent, // a short tap is the card's own: it folds
                            onHorizontalDragStart: (d) => _hold(d.localPosition.dx, w),
                            onHorizontalDragUpdate: (d) => _hold(d.localPosition.dx, w),
                            onHorizontalDragEnd: (_) => _letGo(),
                            onHorizontalDragCancel: () => _held == null ? null : _letGo(),
                            onLongPressStart: (d) => _hold(d.localPosition.dx, w),
                            onLongPressMoveUpdate: (d) => _hold(d.localPosition.dx, w),
                            onLongPressEnd: (_) => _letGo(),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Two rounded panels that end up as one: their facing corners straighten as they meet.
class _DropsClipper extends CustomClipper<Path> {
  final Rect left, right;
  final double outer, inner;
  const _DropsClipper(this.left, this.right, {required this.outer, required this.inner});

  @override
  Path getClip(Size size) {
    final o = Radius.circular(outer), i = Radius.circular(inner);
    // joined: half a pixel over each other, or a hairline would show between them
    final l = inner == 0 ? Rect.fromLTRB(left.left, left.top, left.right + .5, left.bottom) : left;
    return Path()
      ..addRRect(RRect.fromRectAndCorners(l, topLeft: o, bottomLeft: o, topRight: i, bottomRight: i))
      ..addRRect(RRect.fromRectAndCorners(right, topRight: o, bottomRight: o, topLeft: i, bottomLeft: i));
  }

  @override
  bool shouldReclip(_DropsClipper old) =>
      old.left != left || old.right != right || old.outer != outer || old.inner != inner;
}

/// What only the card has room for: how long, how much went through, the graph (the speeds lie over it).
class _Details extends StatefulWidget {
  final Monitor? monitor;
  final DateTime? since;
  final Held? held;
  const _Details({required this.monitor, required this.since, required this.held});

  static const graphTop = 98.0;

  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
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

  @override
  Widget build(BuildContext context) {
    final p = palette, m = widget.monitor, since = widget.since, held = widget.held;
    final time = since == null ? Duration.zero : DateTime.now().difference(since);
    final small = TextStyle(color: p.muted, fontSize: 13, height: 1.2, fontFeatures: tabular);
    Widget line(double top, List<Widget> children) => Positioned(
      left: 18,
      right: 14,
      top: top,
      height: 20,
      child: Row(children: children),
    );
    Widget text(String t) => Expanded(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(t, style: small),
      ),
    );
    return Stack(
      children: [
        line(14, [
          text(switch (held?.at) {
            null => 'В сети ${formatElapsed(time.isNegative ? Duration.zero : time)}',
            0 => 'Сейчас',
            final s => '$s с назад',
          }),
          Icon(Symbols.expand_less_rounded, color: p.muted, size: 20),
        ]),
        // each total starts right under its speed
        Positioned(
          left: 0,
          right: 0,
          top: 72,
          height: 20,
          child: Row(
            children: [
              const SizedBox(width: 18),
              text('всего ${formatBytes(m?.totalDown ?? 0)}'),
              const SizedBox(width: 18),
              text('всего ${formatBytes(m?.totalUp ?? 0)}'),
            ],
          ),
        ),
        Positioned.fill(
          top: _Details.graphTop,
          child: RepaintBoundary(
            child: SpeedGraph(monitor: m, held: held),
          ),
        ),
      ],
    );
  }
}

/// The last minute's download (filled) and upload (line). Slides left without jumps: each second's new point
/// comes in from the right edge, and the scale eases to the new maximum.
class SpeedGraph extends StatefulWidget {
  final Monitor? monitor;
  final Held? held;
  const SpeedGraph({super.key, required this.monitor, this.held});

  /// Between two seconds on a graph this wide.
  static double step(double width) => width / (Monitor.historyLength - 2);

  @override
  State<SpeedGraph> createState() => _SpeedGraphState();
}

class _SpeedGraphState extends State<SpeedGraph> with SingleTickerProviderStateMixin {
  static const _floor = 64.0 * 1024; // B/s: background noise stays flat at the bottom
  late final _slide = AnimationController(vsync: this, duration: const Duration(seconds: 1), value: 1);
  late double _from = _top(), _to = _from; // the scale before / after this second

  /// The scale for what is on the graph now (unfolded in the middle of a download, it starts at the right one).
  double _top() => [
    _floor,
    ...?widget.monitor?.downs.map((v) => v * 1.15),
    ...?widget.monitor?.ups.map((v) => v * 1.15),
  ].reduce(max);

  void _tick() {
    _from = _from + (_to - _from) * _slide.value;
    _to = _top();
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
        downs: widget.held?.downs ?? widget.monitor?.downs ?? const [],
        ups: widget.held?.ups ?? widget.monitor?.ups ?? const [],
        t: widget.held == null ? _slide.value : 1,
        mark: widget.held?.at,
        line: palette.fg,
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
  final Color down, up, line;
  final int? mark; // the second under the finger
  const _GraphPainter({
    required this.downs,
    required this.ups,
    required this.t,
    required this.top,
    required this.down,
    required this.up,
    required this.line,
    this.mark,
  });

  /// i = 0 the newest; it slides in from one step outside.
  Offset _at(List<int> v, int i, Size s) {
    final value = i < v.length ? v[v.length - 1 - i] : 0;
    return Offset(
      s.width - (i - 1 + t) * SpeedGraph.step(s.width),
      s.height - 2 - (s.height - 6) * (value / top).clamp(0, 1),
    );
  }

  /// A smooth line through [v], the newest at the right edge; seconds before the start are zeros.
  Path _line(List<int> v, Size s) {
    const n = Monitor.historyLength;
    var a = _at(v, 0, s);
    final path = Path()..moveTo(a.dx, a.dy);
    for (var i = 1; i <= n; i++) {
      final b = _at(v, i, s), mid = (a.dx + b.dx) / 2;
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
    if (mark case final i?) {
      final a = _at(downs, i, size), b = _at(ups, i, size);
      canvas.drawLine(Offset(a.dx, 0), Offset(a.dx, size.height), stroke(line.withValues(alpha: .35), 1.5));
      for (final (o, c) in [(b, up), (a, down)]) {
        canvas.drawCircle(o, 6, Paint()..color = c);
        canvas.drawCircle(o, 2.5, Paint()..color = line);
      }
    }
  }

  @override
  bool shouldRepaint(_GraphPainter o) => true; // the lists change in place, one frame per slide step
}
