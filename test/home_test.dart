import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netkings/main.dart';
import 'package:netkings/src/apps_page.dart';
import 'package:netkings/src/power_button.dart';
import 'package:netkings/src/protection_sheet.dart';
import 'package:netkings/src/secrets.dart';
import 'package:netkings/src/speed_header.dart';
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

  test('of two quick writes the last one counts, nothing is left behind', () async {
    await Future.wait([for (var i = 0; i < 20; i++) Store.write('server', '$i')]);
    expect(files.get('server'), '19');
    expect(files.dir.listSync().length, 1);
  });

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
    await live(t, 1000);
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

  Future<void> open(WidgetTester t, String sub, {FakeVpn? vpn}) async {
    HttpOverrides.global = null;
    t.view.physicalSize = const Size(412, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    files
      ..put('sub_url', 'https://127.0.0.1:1/sub/topsecret')
      ..put('sub.json', sub)
      ..put('seen_news', '0.4.0');
    makeVpn = () => vpn ?? FakeVpn();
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

  testWidgets('the speed chips unfold into the graph and back; the choice waits for the next connection', (t) async {
    final vpn = FakeVpn();
    final unfold = find.bySemanticsLabel('Развернуть график скорости');
    final fold = find.bySemanticsLabel('Свернуть график скорости');
    double button() => t.getRect(find.byType(PowerButton)).height;
    await open(t, fakeSubscription(), vpn: vpn);
    vpn.go(VpnState.started);
    await live(t, 600);
    final full = button(), top = t.getTopLeft(find.byType(PowerButton)).dy;
    expect(find.byType(SpeedGraph), findsNothing);
    await t.tap(unfold);
    await live(t, 1500);
    expect(find.byType(SpeedGraph), findsOneWidget);
    expect(find.textContaining('В сети 1:24:'), findsOneWidget);
    expect(button(), lessThan(full)); // the button made room
    expect(t.getTopLeft(find.byType(PowerButton)).dy, greaterThan(top));
    expect(files.get('speed_open'), '1');

    vpn.go(VpnState.stopped); // no VPN, no graph; connected again, it is back
    await live(t, 1500);
    expect(find.byType(SpeedGraph), findsNothing);
    expect(button(), full);
    vpn.go(VpnState.started);
    await live(t, 1500);
    await t.tap(fold);
    await live(t, 1500);
    expect(find.byType(SpeedGraph), findsNothing);
    expect(files.get('speed_open'), '0');
    await close(t);
  });

  testWidgets('another subscription: the way back keeps the old one', (t) async {
    await open(t, fakeSubscription());
    final before = files.get('sub.json');
    await t.tap(find.text('Настройки'));
    await live(t, 600);
    await t.scrollUntilVisible(find.text('Другая подписка'), 300, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Другая подписка'));
    await live(t, 400);
    expect(find.text('Главная'), findsNothing);
    await t.enterText(find.byType(TextField), 'https://127.0.0.1:1/sub/other');
    await t.tap(find.text('Добавить'));
    await live(t, 1000);
    expect(find.textContaining('Не удалось загрузить подписку'), findsOneWidget); // and still here
    await t.tap(find.byTooltip('Назад'));
    await live(t, 400);
    expect(find.text('Главная'), findsOneWidget);
    await t.tap(find.text('Другая подписка'));
    await live(t, 400);
    await t.binding.handlePopRoute(); // Android's own back does the same
    await live(t, 400);
    expect(find.text('Главная'), findsOneWidget);
    expect(files.get('sub.json'), before);
    await close(t);
  });

  testWidgets('auto-pick moves to the fastest server of the list, once; a finger on the graph shows that second', (
    t,
  ) async {
    final api = FakeApi('pl-av2-main'), vpn = FakeVpn(); // 540 ms, the best one: 120 ms
    await t.runAsync(api.start);
    await open(t, fakeSubscription(), vpn: vpn);
    await t.tap(find.byType(PowerButton));
    for (var i = 0; i < 300 && vpn.configs.length < 2; i++) {
      await live(t, 50);
    }
    final order = (vpn.configs.last['outbounds'] as List).firstWhere((o) => o['tag'] == 'auto')['outbounds'] as List;
    expect(vpn.configs.first['outbounds'].toString(), isNot(vpn.configs.last['outbounds'].toString()));
    expect(files.get('fastest')!.split(','), [
      for (final l in order)
        if (l != 'se-av1-lte') l,
    ]); // it never answers
    expect(order.last, 'se-av1-lte');
    expect(vpn.picked, 'auto');
    expect(find.textContaining('Нашёл сервер быстрее'), findsOneWidget);
    await live(t, 12000); // connected again and tested again: it stays (the fake core still names the slow one)
    expect(vpn.configs.length, 2);

    await t.tap(find.bySemanticsLabel('Развернуть график скорости'));
    await live(t, 1500);
    final r = t.getRect(find.byType(SpeedGraph));
    final g = await t.startGesture(r.center);
    await g.moveBy(const Offset(-30, 0));
    await live(t, 100);
    await g.moveBy(const Offset(-30, 0));
    await live(t, 100);
    expect(find.textContaining('с назад'), findsOneWidget);
    await g.up();
    await live(t, 100);
    expect(find.textContaining('В сети'), findsOneWidget);
    await t.tapAt(r.center); // a tap still folds the card
    await live(t, 1500);
    expect(find.byType(SpeedGraph), findsNothing);
    await close(t);
    await t.runAsync(api.stop);
  });

  testWidgets('the tab under the finger opens when it is lifted', (t) async {
    await open(t, fakeSubscription());
    final g = await t.startGesture(t.getCenter(find.text('Главная')));
    await g.moveBy(const Offset(40, 0));
    await live(t, 50);
    await g.moveTo(t.getCenter(find.text('Настройки')));
    await live(t, 50);
    expect(find.text('Подключение'), findsNothing);
    await g.up();
    await live(t, 600);
    expect(find.text('Подключение'), findsOneWidget);
    await close(t);
  });

  testWidgets('no internet: says it is not the VPN', (t) async {
    final was = checkNet;
    addTearDown(() => checkNet = was);
    checkNet = (entries, {required vpnOn}) async {
      expect(entries, [('192.0.2.1', 443)]);
      return 'Нет сети';
    };
    await open(t, fakeSubscription());
    await t.tap(find.byType(PowerButton));
    await live(t, 1000);
    expect(find.text('Нет сети'), findsOneWidget);
    await close(t);
  });

  testWidgets('a broken own wallpaper does not hold the app up', (t) async {
    addTearDown(() => look.value = null);
    files
      ..put('egg_look', 'custom')
      ..put('broken', 'not a picture')
      ..put('egg_custom', '${files.dir.path}/broken');
    final sw = Stopwatch()..start();
    await t.runAsync(loadEggs);
    expect(sw.elapsedMilliseconds, lessThan(1000));
    expect(hasOwnWallpaper, true);
    await t.pumpWidget(MaterialApp(home: Stack(children: [wallpaper!])));
    await live(t, 300);
    expect(t.takeException(), isNull);
  });

  testWidgets('apps past the VPN: found by name, picked by a tap', (t) async {
    const channel = MethodChannel('netkings/vpn');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (c) async => c.method == 'apps' ? {'ru.bank': 'Банк', 'com.game': 'Игра', 'org.zoo': 'Зоопарк'} : null,
    );
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final picked = {'org.zoo'};
    await t.pumpWidget(MaterialApp(home: AppsPage(picked: picked)));
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.text('Зоопарк')).dy, lessThan(t.getTopLeft(find.text('Банк')).dy)); // picked ones first
    await t.enterText(find.byType(TextField), 'бАн');
    await t.pumpAndSettle();
    expect(find.text('Игра'), findsNothing);
    await t.tap(find.text('Банк'));
    expect(picked, {'org.zoo', 'ru.bank'});
  });

  for (final (seen, on, title) in [
    ((ip: '192.0.2.14', country: 'fi'), true, 'Ты под защитой'),
    ((ip: '198.51.100.1', country: 'ru'), true, 'Сайты видят Россию'),
    ((ip: '198.51.100.1', country: 'ru'), false, 'VPN выключен'),
    (null, true, 'Не получилось проверить'),
  ]) {
    testWidgets('protection check: $title', (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProtectionSheet(
              vpnOn: on,
              directRu: true,
              countries: const {'fi': 'Финляндия'},
              ask: () async => seen,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.text(seen?.country == 'fi' ? 'Финляндия' : 'Россия'), seen == null ? findsNothing : findsOneWidget);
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
