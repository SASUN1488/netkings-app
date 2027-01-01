import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:netkings/src/net_check.dart';
import 'package:netkings/src/settings.dart';
import 'package:netkings/src/singbox.dart';
import 'package:netkings/src/subscription.dart';
import 'package:netkings/src/update.dart';

import 'fakes.dart';

void main() {
  test('fixed protocol keeps only its servers in every group', () {
    final path = Platform.environment['NK_SUB'];
    if (path == null) return;
    final sub = Subscription('https://x/sub/y', jsonDecode(File(path).readAsStringSync()));
    for (final p in protocols.keys) {
      final cfg = jsonDecode(
        buildConfig(
          sub,
          'auto',
          Settings()
            ..protocol = p
            ..directRu = p != 'grpc',
          'sec',
          File('assets/geoip-ru.srs').absolute.path,
        ),
      );
      for (final o in (cfg['outbounds'] as List).where((o) => o['type'] == 'urltest')) {
        expect(o['interrupt_exist_connections'], true);
        // a protocol the subscription no longer has (hy2 since 2026-10-28) leaves the groups whole
        if (p != 'auto' && leafTags(sub).any((t) => protocolOf(t) == p)) {
          expect((o['outbounds'] as List).every((t) => protocolOf(t) == p), true);
        }
      }
      File('${Platform.environment['NK_OUT']}/config-$p.json').writeAsStringSync(jsonEncode(cfg));
    }
  });

  test('apps past the VPN and the fastest servers reach the config', () {
    final sub = Subscription('x', jsonDecode(fakeSubscription()) as Map<String, dynamic>);
    Map<String, dynamic> build(Settings s, [List<String> fastest = const []]) =>
        jsonDecode(buildConfig(sub, 'auto', s, 'pw', '', fastest)) as Map<String, dynamic>;
    List group(Map c, String tag) => (c['outbounds'] as List).firstWhere((o) => o['tag'] == tag)['outbounds'] as List;

    final plain = build(Settings());
    expect(plain['inbounds'][0].containsKey('exclude_package'), false);
    expect(group(plain, 'auto').first, 'fi-av1-main');

    final s = Settings()..bypass = ['ru.bank'];
    expect(s.sameCore(Settings()), false);
    expect(Settings.fromJson(s.toJson()).bypass, ['ru.bank']);
    final c = build(s, ['pl-av2-grpc', 'gone-av1-main', 'fi-av2-lte']);
    expect(c['inbounds'][0]['exclude_package'], ['ru.bank']);
    expect(group(c, 'auto').take(3), ['pl-av2-grpc', 'fi-av2-lte', 'fi-av1-main']);
    expect(group(c, 'auto').toSet(), group(plain, 'auto').toSet()); // nobody is lost or doubled
    expect(group(c, 'auto').length, group(plain, 'auto').length);
    expect(group(c, 'auto-pl').first, 'pl-av2-grpc');
  });

  test('renewed: the end moved, or there is none any more', () {
    Subscription at(DateTime? d, [String url = 'x']) =>
        Subscription(url, {'active': true, 'expires': d == null ? null : d.millisecondsSinceEpoch ~/ 1000});
    final d = DateTime(2027, 1, 14);
    expect(at(DateTime(2027, 2, 14)).renewedSince(at(d)), true);
    expect(at(null).renewedSince(at(d)), true);
    expect(at(d).renewedSince(at(d)), false);
    expect(at(d).renewedSince(at(null)), false);
    expect(at(DateTime(2027, 2, 14), 'another').renewedSince(at(d)), false);
  });

  test('what a site sees', () {
    expect(parseTrace('fl=1\nip=192.0.2.14\nts=1.2\nloc=FI\n'), (ip: '192.0.2.14', country: 'fi'));
    expect(parseTrace('<html>blocked</html>'), isNull);
  });

  test('version compare', () {
    expect(newer('0.2.0', '0.1.0'), true);
    expect(newer('0.10.0', '0.9.9'), true);
    expect(newer('0.2.0', '0.2.0'), false);
    expect(newer('0.1.9', '0.2.0'), false);
  });
}
