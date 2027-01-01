import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netkings/main.dart';
import 'package:netkings/src/subscription.dart';
import 'package:netkings/src/vpn.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'fakes.dart';

void main() {
  late FakePaths files;
  setUp(() {
    files = FakePaths();
    PathProviderPlatform.instance = files;
  });
  tearDown(() => files.dir.deleteSync(recursive: true));

  test('the core password survives a restart of the app', () async {
    final first = await Store.coreSecret();
    expect(first.length, 24);
    expect(await Store.coreSecret(), first);
  });

  test('after an update the password of the running core is taken over', () async {
    files.put(Store.coreConfig, '{"experimental":{"clash_api":{"external_controller":"x","secret":"0ldpass"}}}');
    expect(await Store.coreSecret(), '0ldpass');
    files.put(Store.coreConfig, '{"secret":"another"}');
    expect(await Store.coreSecret(), '0ldpass');
  });

  test('the Russian IP list is unpacked for the core, a damaged copy is replaced', () async {
    final list = File('assets/geoip-ru.srs').readAsBytesSync();
    final path = await Store.ruIps();
    expect(File(path).readAsBytesSync(), list);
    files.put('geoip-ru.srs', 'broken');
    expect(await Store.ruIps(), path);
    expect(File(path).readAsBytesSync(), list);
  });

  /// The page goes away and its timers run out (in the test's own time, which costs nothing).
  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await live(t, 500);
    await t.pump(const Duration(seconds: 20));
  }

  testWidgets('a server tapped while reconnecting to another one is the one used in the end', (t) async {
    HttpOverrides.global = null;
    t.view.physicalSize = const Size(412, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    files
      ..put('sub_url', 'https://127.0.0.1:1/sub/x')
      ..put('sub.json', fakeSubscription())
      ..put('seen_news', '0.4.0');
    final vpn = FakeVpn();
    makeVpn = () => vpn;
    addTearDown(() => makeVpn = Vpn.new);
    await t.pumpWidget(const MaterialApp(home: Home()));
    await live(t, 2000);
    await t.tap(find.text('main').at(2)); // not connected: only a choice
    await live(t, 300);
    expect(vpn.configs, isEmpty);

    vpn.go(VpnState.started);
    await live(t, 300);
    await t.tap(find.text('grpc').at(0));
    for (var i = 0; i < 60 && vpn.configs.isEmpty; i++) {
      await live(t, 50); // stopped, starting with fi-av1-grpc
    }
    expect(vpn.picked, 'fi-av1-grpc');
    expect(File(vpn.configs.last['route']['rule_set'][0]['path']).existsSync(), true);
    expect(find.text('Переключаюсь…'), findsOneWidget);
    await t.tap(find.text('lte').at(1)); // se-av1-lte
    await live(t, 3000);
    expect(vpn.picked, 'se-av1-lte');
    expect(vpn.state, VpnState.started);
    expect(find.text('Подключено'), findsOneWidget);
    await close(t);
  });

  Future<void> open(WidgetTester t, String sub) async {
    HttpOverrides.global = null;
    t.view.physicalSize = const Size(412, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    files
      ..put('sub_url', 'https://127.0.0.1:1/sub/topsecret')
      ..put('sub.json', sub)
      ..put('seen_news', '0.4.0');
    makeVpn = FakeVpn.new;
    addTearDown(() => makeVpn = Vpn.new);
    await t.pumpWidget(const MaterialApp(home: Home()));
    await live(t, 1500);
  }

  for (final (days, above) in [(12, false), (1, true)]) {
    testWidgets('$days days left: the renewal card is ${above ? 'above' : 'below'} the servers', (t) async {
      await open(t, fakeSubscription(days: days));
      final card = t.getTopLeft(find.text('Продлить')).dy, servers = t.getTopLeft(find.text('Серверы').first).dy;
      expect(card < servers, above);
      await close(t);
    });
  }

  testWidgets('a failed refresh says so in words, without the subscription link', (t) async {
    await open(t, fakeSubscription());
    await t.tap(find.byTooltip('Обновить подписку'));
    await live(t, 1000);
    expect(find.textContaining('Не удалось загрузить подписку'), findsOneWidget);
    expect(find.textContaining('topsecret'), findsNothing);
    await close(t);
  });

  testWidgets('a choice in the settings opens a sheet, a tap picks and closes it', (t) async {
    await open(t, fakeSubscription());
    await t.tap(find.text('Настройки'));
    await live(t, 600);
    await t.tap(find.text('DNS'));
    await live(t, 600);
    await t.tap(find.text('Google'));
    await live(t, 600);
    expect(find.text('Cloudflare'), findsNothing); // the sheet is gone, the row shows the pick
    expect(find.text('Google'), findsOneWidget);
    await t.tap(find.text('Главная'));
    await live(t, 600);
    expect(files.get('settings.json'), contains('"dns":"google"'));
    await close(t);
  });
}
