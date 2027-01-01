import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'appearance.dart';
import 'net_check.dart';

/// Настройки → «Проверить защиту»: the country and the address sites see right now.
class ProtectionSheet extends StatefulWidget {
  final bool vpnOn, directRu;
  final Map<String, String> countries; // of the subscription: "fi" -> "Финляндия"
  final Future<Seen?> Function() ask;
  const ProtectionSheet({
    super.key,
    required this.vpnOn,
    required this.directRu,
    required this.countries,
    this.ask = whatSitesSee,
  });

  @override
  State<ProtectionSheet> createState() => _ProtectionSheetState();
}

class _ProtectionSheetState extends State<ProtectionSheet> {
  Seen? _seen;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final s = await widget.ask();
    if (!mounted) return;
    buzz(HapticFeedback.lightImpact);
    setState(() {
      _seen = s;
      _busy = false;
    });
  }

  static String _flag(String cc) =>
      cc.length == 2 ? String.fromCharCodes([for (final c in cc.toUpperCase().codeUnits) 0x1F1E6 + c - 65]) : '';

  @override
  Widget build(BuildContext context) {
    final p = palette, s = _seen;
    final safe = s != null && widget.vpnOn && s.country != 'ru';
    final (IconData icon, Color color, String title, String text) = switch (s) {
      _ when _busy => (Symbols.shield_rounded, p.muted, 'Проверяю…', 'Спрашиваю у сайта, что он о тебе видит'),
      null => (
        Symbols.cloud_off_rounded,
        p.muted,
        'Не получилось проверить',
        'Сайт проверки не ответил. Попробуй ещё раз.',
      ),
      _ when safe => (
        Symbols.verified_user_rounded,
        p.accent2,
        'Ты под защитой',
        'Сайты видят адрес нашего сервера, а не твой',
      ),
      _ when !widget.vpnOn => (
        Symbols.gpp_maybe_rounded,
        const Color(0xFFF0616D),
        'VPN выключен',
        'Сайты видят твой настоящий адрес',
      ),
      _ => (
        Symbols.gpp_maybe_rounded,
        const Color(0xFFF0616D),
        'Сайты видят Россию',
        'VPN включён, но адрес российский. Переподключись и проверь ещё раз.',
      ),
    };
    final small = TextStyle(color: p.muted, fontSize: 13);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TweenAnimationBuilder(
                key: ValueKey(_busy),
                tween: Tween(begin: .6, end: 1.0),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutBack,
                builder: (_, v, child) => Transform.scale(scale: v, child: child),
                child: Center(
                  child: Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(color: color.withValues(alpha: .16), shape: BoxShape.circle),
                    child: _busy
                        ? const Padding(padding: EdgeInsets.all(28), child: CircularProgressIndicator(strokeWidth: 3))
                        : Icon(icon, color: color, size: 48, fill: 1),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.muted, fontSize: 14),
              ),
              if (s != null) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: p.high, borderRadius: BorderRadius.circular(20)),
                  child: Row(
                    children: [
                      Text(_flag(s.country), style: const TextStyle(fontSize: 30)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.countries[s.country] ?? (s.country == 'ru' ? 'Россия' : s.country.toUpperCase()),
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                            ),
                            Text(s.ip, style: small),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (safe && widget.directRu)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'Российские сайты видят твой обычный адрес: они идут напрямую, так быстрее. '
                      'Выключается в настройках.',
                      textAlign: TextAlign.center,
                      style: small,
                    ),
                  ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () {
                        setState(() => _busy = true);
                        _check();
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: p.onAccent,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Проверить ещё раз', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
