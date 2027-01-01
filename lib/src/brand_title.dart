import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'appearance.dart';
import 'update.dart';

/// Could GitHub be asked, and is there a newer version.
typedef UpdateAnswer = ({bool ok, Update? update});

/// The logo and the name on top of the home screen. A tap checks for updates: the name turns into the answer for a
/// moment.
class BrandTitle extends StatefulWidget {
  final Future<UpdateAnswer> Function() check;
  const BrandTitle({super.key, required this.check});

  @override
  State<BrandTitle> createState() => _BrandTitleState();
}

class _BrandTitleState extends State<BrandTitle> {
  static const _name = 'NetKings';
  String _text = _name;
  Color? _color;
  int _turns = 0;
  Timer? _back;

  Future<void> _tap() async {
    if (_text != _name) return;
    buzz(HapticFeedback.lightImpact);
    setState(() {
      _text = 'Проверяю…';
      _turns++;
    });
    final (a, _) = await (widget.check(), Future<void>.delayed(const Duration(milliseconds: 900))).wait;
    if (!mounted) return;
    buzz(HapticFeedback.selectionClick);
    final (text, color) = switch (a) {
      (ok: false, update: _) => ('Не получилось\nпроверить', palette.muted),
      (ok: _, update: final u?) => ('Есть новая\nверсия ${u.version}', palette.accent2),
      _ => ('Последняя\nверсия', palette.accent2),
    };
    setState(() {
      _text = text;
      _color = color;
    });
    _back = Timer(const Duration(milliseconds: 2600), () {
      setState(() {
        _text = _name;
        _color = null;
      });
    });
  }

  @override
  void dispose() {
    _back?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    liveRegion: _text != _name,
    label: _text == _name ? '$_name, проверить обновления' : _text.replaceAll('\n', ' '),
    excludeSemantics: true,
    onTap: _tap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tap,
      child: Row(
        children: [
          AnimatedRotation(
            turns: _turns.toDouble(),
            duration: const Duration(milliseconds: 1000),
            curve: Curves.easeInOutBack,
            child: Image.asset('assets/icon/icon.png', width: 30, height: 30, filterQuality: FilterQuality.medium),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 450),
              switchInCurve: Curves.easeOutBack,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (now, before) => Stack(alignment: Alignment.centerLeft, children: [...before, ?now]),
              // the new words come from below, the old ones leave upwards
              transitionBuilder: (child, a) => SlideTransition(
                position: Tween(begin: Offset(0, child.key == ValueKey(_text) ? .5 : -.5), end: Offset.zero).animate(a),
                child: FadeTransition(
                  opacity: a.drive(CurveTween(curve: const _Clamped())),
                  child: child,
                ),
              ),
              child: FittedBox(
                key: ValueKey(_text),
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  _text,
                  style: _text == _name
                      ? const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: .2)
                      : TextStyle(fontSize: 15, height: 1.15, fontWeight: FontWeight.w800, color: _color),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The slide overshoots a little, the opacity must not.
class _Clamped extends Curve {
  const _Clamped();

  @override
  double transform(double t) => t.clamp(0, 1);
}
