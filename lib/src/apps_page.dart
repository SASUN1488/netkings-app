import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'appearance.dart';
import 'vpn.dart';

/// Настройки → «Приложения мимо VPN» (Android): the picked ones use the usual internet.
class AppsPage extends StatefulWidget {
  final Set<String> picked; // changed in place
  const AppsPage({super.key, required this.picked});

  @override
  State<AppsPage> createState() => _AppsPageState();
}

class _AppsPageState extends State<AppsPage> {
  List<(String id, String name)>? _apps;
  final _icons = <String, Future<Uint8List?>>{};
  String _find = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final apps = await Vpn.apps();
    // the picked ones first, as they were when the page opened: a tap does not move a row away from the finger
    final first = {...widget.picked};
    int rank((String, String) a) => first.contains(a.$1) ? 0 : 1;
    apps.sort((a, b) {
      final c = rank(a) - rank(b);
      return c != 0 ? c : a.$2.toLowerCase().compareTo(b.$2.toLowerCase());
    });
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
                            secondary: SizedBox.square(
                              dimension: 40,
                              child: FutureBuilder(
                                future: _icons[id] ??= Vpn.appIcon(id),
                                builder: (_, s) => s.data == null
                                    ? Icon(Symbols.android_rounded, color: p.muted)
                                    : Image.memory(s.data!, gaplessPlayback: true),
                              ),
                            ),
                            title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
