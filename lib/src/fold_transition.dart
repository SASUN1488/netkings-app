import 'dart:ui';

import 'package:flutter/material.dart';

import 'appearance.dart';

/// Opens a full page out of the [row] that was tapped; going back folds it into the row again.
Future<T?> unfold<T>(BuildContext row, WidgetBuilder page) {
  final box = row.findRenderObject()! as RenderBox;
  return Navigator.of(row).push(
    MaterialPageRoute<T>(
      builder: page,
      settings: RouteSettings(arguments: box.localToGlobal(Offset.zero) & box.size),
    ),
  );
}

/// The transition of every full page. Flutter's own one covers the screen with the theme's colour meanwhile: a flash
/// in front of a wallpaper. Here the page below steps back and fades, the new one grows from its row.
class FoldTransitions extends PageTransitionsBuilder {
  const FoldTransitions();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 420);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 360);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final row = route.settings.arguments;
    return AnimatedBuilder(
      animation: Listenable.merge([animation, secondaryAnimation]),
      child: child,
      builder: (context, child) {
        final full = Offset.zero & MediaQuery.sizeOf(context);
        final t = Curves.easeInOutCubic.transform(animation.value); // this page opens
        final back = Curves.easeInOutCubic.transform(secondaryAnimation.value); // another one opens over it
        final from = row is Rect ? row : full.deflate(40);
        final now = Rect.lerp(from, full, t)!;
        final panel = palette.surface;
        return Opacity(
          opacity: (1 - back * 2).clamp(0, 1),
          child: Transform.scale(
            scale: 1 - .07 * back,
            child: ClipRRect(
              clipper: _Window(RRect.fromRectAndRadius(now, Radius.circular(lerpDouble(20, 0, t)!))),
              clipBehavior: t == 1 ? Clip.none : Clip.antiAlias,
              child: ColoredBox(
                color: panel.withValues(alpha: panel.a * (1 - t)), // the row's panel melts as it grows
                child: Opacity(
                  opacity: ((t - .3) / .5).clamp(0, 1),
                  child: Transform.translate(offset: Offset(0, now.top * .35), child: child),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Window extends CustomClipper<RRect> {
  final RRect rect;
  const _Window(this.rect);

  @override
  RRect getClip(Size size) => rect;

  @override
  bool shouldReclip(_Window old) => old.rect != rect;
}
