import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'appearance.dart';
import 'subscription.dart';

/// «Что нового»: shown once after an update that has something to tell. A bug-fix release leaves [newsVersion].
const newsVersion = '0.4.1';
const _news = [
  (Symbols.bolt_rounded, 'Честный автовыбор', 'Берёт самый быстрый сервер из списка, а не первый попавшийся'),
  (Symbols.monitoring_rounded, 'График скорости', 'Нажми на скорость сверху, он развернётся. Веди по нему пальцем'),
  (
    Symbols.alt_route_rounded,
    'Приложения мимо VPN',
    'На Android: банки и доставка через обычный интернет. Ищи в настройках',
  ),
  (Symbols.verified_user_rounded, 'Проверить защиту', 'Покажет страну и адрес, которые видят сайты. Тоже в настройках'),
  (Symbols.wallpaper_rounded, 'Быстрый запуск', 'Приложение открывается сразу, а свои обои больше не слетают'),
  (Symbols.animation_rounded, 'Всё стало плавнее', 'Потяни за нижнюю панель или нажми на «NetKings» сверху'),
];

/// Shows the sheet if this install was updated ([updated]: it already had a subscription) and has not seen it.
Future<void> showNews(BuildContext context, {required bool updated}) async {
  if (await Store.read('seen_news') == newsVersion) return;
  await Store.write('seen_news', newsVersion);
  if (!updated || !context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: palette.surface.withValues(alpha: 1),
    builder: (_) => const NewsSheet(),
  );
}

class NewsSheet extends StatelessWidget {
  const NewsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Что нового', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            Text('NetKings $newsVersion', style: TextStyle(color: p.muted, fontSize: 14)),
            const SizedBox(height: 18),
            for (final (i, (icon, title, text)) in _news.indexed)
              Appear(
                index: i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: p.accent.withValues(alpha: .18),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(icon, color: p.accent, fill: 1),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Text(text, style: TextStyle(color: p.muted, fontSize: 13)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 4),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: p.onAccent,
                minimumSize: const Size.fromHeight(52),
              ),
              child: const Text('Отлично', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fades and rises into place, the [index]-th a little later than the one before. [on] false = already there.
class Appear extends StatelessWidget {
  final int index;
  final bool on;
  final Widget child;
  const Appear({super.key, required this.index, this.on = true, required this.child});

  @override
  Widget build(BuildContext context) {
    final wait = index * 70, total = wait + 450;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: on ? 0 : 1, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(wait / total, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 24 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}
