import 'package:flutter/material.dart';

/// A number that runs like a counter: only the digits that changed roll over to the new ones.
class RollingText extends StatelessWidget {
  final String text;
  final TextStyle style;
  const RollingText(this.text, {super.key, required this.style});

  @override
  Widget build(BuildContext context) => Semantics(
    label: text,
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        // counted from the right: 99 -> 100 keeps the units and the tens in their places
        for (final (i, c) in text.split('').indexed)
          ClipRect(
            key: ValueKey(text.length - i),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, a) => SlideTransition(
                // the new digit comes from below, the old one leaves upwards
                position: Tween(begin: Offset(0, child.key == ValueKey(c) ? 1 : -1), end: Offset.zero).animate(a),
                child: FadeTransition(opacity: a, child: child),
              ),
              child: Text(c, key: ValueKey(c), style: style),
            ),
          ),
      ],
    ),
  );
}
