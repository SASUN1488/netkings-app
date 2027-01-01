import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'appearance.dart';
import 'vpn.dart';

List<(String id, String name)>? _known; // the last list and icons: the page opens with them already there
final _icons = <String, Uint8List>{};

/// Reads the list ahead, while the settings are open: names and icons take a second or more.
Future<void> warmApps(Iterable<String> picked) async {
  final apps = _sorted(_known = await Vpn.apps(), picked.toSet());
  for (final (id, _) in apps.take(14)) {
    if (await Vpn.appIcon(id) case final png?) _icons[id] = png;
  }
}

/// The picked ones first.
List<(String, String)> _sorted(List<(String, String)> apps, Set<String> first) {
  int rank((String, String) a) => first.contains(a.$1) ? 0 : 1;
  return [...apps]..sort((a, b) {
    final c = rank(a) - rank(b);
    return c != 0 ? c : a.$2.toLowerCase().compareTo(b.$2.toLowerCase());
  });
}

/// Настройки → «Приложения мимо VPN» (Android): the picked ones use the usual internet.
class AppsPage extends StatefulWidget {
  final Set<String> picked; // changed in place
  const AppsPage({super.key, required this.picked});

  @override
  State<AppsPage> createState() => _AppsPageState();
}

class _AppsPageState extends State<AppsPage> {
  late final _first = {...widget.picked}; // as they were at the opening: a tap does not move a row off the finger
  late var _apps = _known == null ? null : _sorted(_known!, _first);
  String _find = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final apps = _sorted(_known = await Vpn.apps(), _first); // one may have been installed meanwhile
    if (mounted) setState(() => _apps = apps);
  }

  void _toggle(String id, bool on) {
    buzz(HapticFeedback.selectionClick);
    setState(() => on ? widget.picked.add(id) : widget.picked.remove(id));
  }

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final apps = [
      for (final a in _apps ?? const <(String, String)>[])
        if (a.$2.toLowerCase().contains(_find) || a.$1.contains(_find)) a,
    ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        title: const Text('Приложения мимо VPN', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  'Отмеченные работают через обычный интернет. Удобно для банков, доставки и игр, которые ругаются на VPN.',
                  style: TextStyle(color: p.muted, fontSize: 13),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TextField(
                  onChanged: (t) => setState(() => _find = t.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Найти приложение',
                    prefixIcon: Icon(Symbols.search_rounded, color: p.muted),
                    filled: true,
                    fillColor: p.surface,
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
                  ),
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: _apps == null
                      ? const Center(child: CircularProgressIndicator())
                      : apps.isEmpty
                      ? Center(
                          child: Text('Ничего не нашлось', style: TextStyle(color: p.muted)),
                        )
                      : ListView.builder(
                          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16),
                          itemCount: apps.length,
                          itemBuilder: (context, i) {
                            final (id, name) = apps[i];
                            return SwitchListTile(
                              key: ValueKey(id),
                              value: widget.picked.contains(id),
                              onChanged: (v) => _toggle(id, v),
                              activeTrackColor: p.accent,
                              secondary: _AppIcon(id),
                              title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppIcon extends StatefulWidget {
  final String id;
  const _AppIcon(this.id);

  @override
  State<_AppIcon> createState() => _AppIconState();
}

class _AppIconState extends State<_AppIcon> {
  @override
  void initState() {
    super.initState();
    if (!_icons.containsKey(widget.id)) _load();
  }

  Future<void> _load() async {
    final png = await Vpn.appIcon(widget.id);
    if (png == null) return;
    _icons[widget.id] = png;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 40,
    child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: switch (_icons[widget.id]) {
        null => const SizedBox.expand(),
        final png => Image.memory(png, width: 40, height: 40, gaplessPlayback: true),
      },
    ),
  );
}
