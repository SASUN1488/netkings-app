import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:netkings/src/settings.dart';
import 'package:netkings/src/singbox.dart';
import 'package:netkings/src/subscription.dart';

import 'fakes.dart';

void main() {
  test('builds a sing-box config from a real app subscription', () {
    final path = Platform.environment['NK_SUB'];
    if (path == null) return;
    final sub = Subscription('https://x/sub/y', jsonDecode(File(path).readAsStringSync()));
    for (final sel in ['auto', ...sub.countries.map((c) => c.tag)]) {
      final cfg = buildConfig(sub, sel, null, 'testsecret', File('assets/geoip-ru.srs').absolute.path);
      File('${Platform.environment['NK_OUT']}/config-$sel.json').writeAsStringSync(cfg);
      final proxy = (jsonDecode(cfg)['outbounds'] as List).firstWhere((o) => o['tag'] == 'proxy');
      expect(proxy['default'], sel);
    }
    // a server picked by hand: the selector gets it as one more choice and starts on it
    final leaf = leafTags(sub).last;
    expect(leafTags(sub).every((t) => !t.startsWith('auto')), true);
    final proxy = (jsonDecode(buildConfig(sub, leaf, null, 's'))['outbounds'] as List).firstWhere((o) => o['tag'] == 'proxy');
    expect(proxy['default'], leaf);
    expect(proxy['outbounds'], contains(leaf));
    expect(parseSubscriptionLink('netkings://import/https%3A%2F%2F31.129.33.111%3A2096%2Fsub%2Fabc'),
        'https://31.129.33.111:2096/sub/abc');
  });

  test('a .ru site goes direct only on a Russian IP', () {
    final sub = Subscription('https://x/sub/y', jsonDecode(fakeSubscription()));
    Map<String, dynamic> route(Settings s, String ruIps) =>
        jsonDecode(buildConfig(sub, 'auto', s, '', ruIps))['route'] as Map<String, dynamic>;
    // rules that send anything but the home network past the VPN
    List direct(Map<String, dynamic> r) =>
        (r['rules'] as List).where((x) => x['outbound'] == 'direct' && x['ip_is_private'] != true).toList();

    final on = route(Settings(), '/x/geoip-ru.srs');
    final rule = direct(on).single;
    expect([rule['type'], rule['mode']], ['logical', 'and']);
    expect((rule['rules'] as List).map((x) => (x as Map).keys.single), ['domain_suffix', 'rule_set']);
    expect((on['rule_set'] as List).single['path'], '/x/geoip-ru.srs');

    for (final off in [route(Settings(), ''), route(Settings()..directRu = false, '/x/geoip-ru.srs')]) {
      expect(direct(off), isEmpty);
      expect(off.containsKey('rule_set'), false);
    }
  });
}
