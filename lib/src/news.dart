import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'appearance.dart';
import 'subscription.dart';

/// «Что нового»: shown once after an update that has something to tell. A bug-fix release leaves [newsVersion].
const newsVersion = '0.4.0';
const _news = [
  (Symbols.bolt_rounded, 'Серверы больше не «умирают»', 'Закрыл приложение, открыл снова — пинг и серверы на месте'),
  (Symbols.monitoring_rounded, 'Сессия', 'Время, трафик и живой график скорости на главном экране'),
  (Symbols.toggle_on_rounded, 'Кнопка в шторке', 'Включай VPN, не открывая приложение. Добавить: Настройки → Приложение'),
  (Symbols.swap_vert_rounded, 'Серверы по пингу', 'Быстрые — наверх, плюс фильтр по стране'),
  (Symbols.animation_rounded, 'Новые анимации', 'Кнопка, переходы и фон, который загорается при подключении'),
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
