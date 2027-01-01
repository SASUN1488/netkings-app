import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:netkings/src/singbox.dart';
import 'package:netkings/src/vpn.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

/// The app's private folder in a temporary directory.
class FakePaths extends PathProviderPlatform {
  final Directory dir = Directory.systemTemp.createTempSync('nk');
  @override
  Future<String?> getApplicationSupportPath() async => dir.path;
  void put(String name, String text) => File('${dir.path}/$name').writeAsStringSync(text);
  String? get(String name) {
    final f = File('${dir.path}/$name');
    return f.existsSync() ? f.readAsStringSync() : null;
  }
}

/// A VPN that only changes its state, as slowly as the real one.
class FakeVpn extends Vpn {
  final configs = <Map<String, dynamic>>[];

  void go(VpnState s) {
    state = s;
    since = s == VpnState.started ? DateTime.now().subtract(const Duration(hours: 1, minutes: 24, seconds: 8)) : null;
    notifyListeners();
  }

  /// The server / group the last start was told to use.
  String get picked =>
      (configs.last['outbounds'] as List).firstWhere((o) => o['tag'] == 'proxy')['default'] as String;

  @override
  Future<bool> start(String config) async {
    configs.add(jsonDecode(config) as Map<String, dynamic>);
    go(VpnState.starting);
    Timer(const Duration(milliseconds: 600), () => go(VpnState.started));
    return true;
  }

  @override
  Future<void> stop() async {
    go(VpnState.stopping);
    Timer(const Duration(milliseconds: 200), () => go(VpnState.stopped));
  }
}

/// A subscription as the server sends it: 3 countries x 2 entries x 3 profiles.
String fakeSubscription({int days = 12}) {
  const countries = [('fi', '🇫🇮', 'Финляндия'), ('se', '🇸🇪', 'Швеция'), ('pl', '🇵🇱', 'Польша')];
  final leaves = [
    for (final e in ['av1', 'av2'])
      for (final (c, _, _) in countries)
        for (final p in ['main', 'grpc', 'lte']) '$c-$e-$p',
  ];
  return jsonEncode({
    'v': 1,
    'brand': 'NetKings VPN',
    'bot': '',
    'notice': null,
    'active': true,
    'expires': DateTime.now().add(Duration(days: days, hours: 2)).millisecondsSinceEpoch ~/ 1000,
    'countries': [for (final (id, flag, name) in countries) {'id': id, 'tag': 'auto-$id', 'flag': flag, 'name': name}],
    'outbounds': [
      for (final l in leaves)
        {
          'type': 'vless',
          'tag': l,
          'server': '192.0.2.1',
          'server_port': 443,
          'uuid': '00000000-0000-0000-0000-000000000000',
          'tls': {
            'enabled': true,
            'reality': {'enabled': true},
          },
          if (l.endsWith('grpc')) 'transport': {'type': 'grpc', 'service_name': 'x'},
        },
      for (final (id, _, _) in countries)
        {'type': 'urltest', 'tag': 'auto-$id', 'outbounds': [for (final l in leaves) if (l.startsWith(id)) l]},
      {'type': 'urltest', 'tag': 'auto', 'outbounds': leaves},
    ],
  });
}

/// The core's local API on its real port: every server answers but one, a minute of traffic is already there.
class FakeApi {
  String leaf; // what the core's «auto» uses
  final Map<String, int> delays; // of some servers, the others get made-up ones
  FakeApi([this.leaf = 'fi-av2-main', this.delays = const {}]);
  late final HttpServer _server;
  final _rnd = Random(7);

  Future<void> start() async {
    _server = await HttpServer.bind('127.0.0.1', clashPort);
    _server.listen((r) async {
      final p = r.uri.path;
      if (p == '/traffic') {
        r.response.bufferOutput = false;
        String line(int i) {
          final wave = 1.4e6 + 1.1e6 * sin(i / 6) + 5e5 * _rnd.nextDouble();
          return '${jsonEncode({'down': wave.round(), 'up': (wave / 7 + 6e4 * _rnd.nextDouble()).round()})}\n';
        }

        for (var i = 0; i < 60; i++) {
          r.response.write(line(i));
        }
        for (var i = 60; i < 90; i++) {
          await Future.delayed(const Duration(seconds: 1));
          try {
            r.response.write(line(i));
          } catch (_) {
            return;
          }
        }
        return;
      }
      Object body = {};
      if (p == '/connections') body = {'downloadTotal': 1180000000, 'uploadTotal': 84000000, 'connections': []};
      if (p == '/proxies/proxy') body = {'now': 'auto'};
      if (p == '/proxies/auto') body = {'now': leaf};
      if (p.endsWith('/delay')) {
        final tag = p.split('/')[2];
        await Future.delayed(Duration(milliseconds: 80 + _rnd.nextInt(500)));
        if (tag == 'se-av1-lte') {
          r.response.statusCode = 504;
        } else {
          body = {'delay': delays[tag] ?? 120 + (tag.hashCode % 9) * 60};
        }
      }
      r.response.write(jsonEncode(body));
      await r.response.close();
    });
  }

  Future<void> stop() => _server.close(force: true);
}

/// Lets the real time (sockets, files) and the test's own time pass together.
Future<void> live(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 50; i++) {
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await t.pump(const Duration(milliseconds: 50));
  }
}
