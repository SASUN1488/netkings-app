// Local screenshots of screens (not part of CI): NK_PREVIEW=1 flutter test test/preview --update-goldens
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netkings/main.dart';
import 'package:netkings/src/speed_header.dart';
import 'package:netkings/src/protection_sheet.dart';
import 'package:netkings/src/celebrate.dart';
import 'package:netkings/src/apps_page.dart';
import 'package:netkings/src/appearance.dart';
import 'package:netkings/src/news.dart';
import 'package:netkings/src/power_button.dart';
import 'package:netkings/src/secrets.dart';
import 'package:netkings/src/settings.dart';
import 'package:netkings/src/vpn.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../fakes.dart';

/// Every font of the app (icons too), as the real app has them.
Future<void> loadFonts() async {
  for (final f in jsonDecode(await rootBundle.loadString('FontManifest.json')) as List) {
    final l = FontLoader(f['family'] as String);
    for (final a in f['fonts'] as List) {
      l.addFont(rootBundle.load(a['asset'] as String));
    }
    await l.load();
  }
}

Future<void> shot(WidgetTester t, Widget w, Size size, String name, Brightness b) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: appTheme(b), home: w));
  await t.pump(const Duration(milliseconds: 700));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
}

void main() {
  if (Platform.environment['NK_PREVIEW'] == null) return; // local tool, not a test
  setUpAll(loadFonts);

  group('home', () {
    late FakePaths files;
    late FakeVpn vpn;
    setUp(() {
      files = FakePaths();
      PathProviderPlatform.instance = files;
      vpn = FakeVpn();
      makeVpn = () => vpn;
      appearance.value = Appearance();
      colorsVersion.value++;
    });

    Future<void> open(WidgetTester t, {bool sub = true, bool news = false, Size size = const Size(412, 915), int days = 12}) async {
      HttpOverrides.global = null;
      t.view.physicalSize = size * 2;
      t.view.devicePixelRatio = 2;
      if (sub) {
        files
          ..put('sub_url', 'https://127.0.0.1:1/sub/x')
          ..put('sub.json', fakeSubscription(days: days));
      }
      if (!news) files.put('seen_news', newsVersion);
      debugDisableShadows = false; // tests draw shadows as solid shapes otherwise
      await t.pumpWidget(const NetKingsApp());
      await live(t, 200);
    }

    Future<void> snap(String name) => expectLater(find.byType(NetKingsApp), matchesGoldenFile('out/$name.png'));

    Future<void> close(WidgetTester t) async {
      await t.pumpWidget(const SizedBox());
      await live(t, 16000);
      debugDisableShadows = true;
    }

    testWidgets('off, connecting, on, servers', (t) async {
      final api = FakeApi();
      await t.runAsync(api.start);
      await open(t);
      await snap('home_0_entrance');
      await live(t, 900);
      await snap('home_1_off');
      await t.tap(find.byType(PowerButton));
      await live(t, 400);
      await snap('home_2_connecting');
      await live(t, 550);
      await snap('home_3_burst');
      await live(t, 600);
      await snap('home_3_burst2');
      await live(t, 4300);
      await snap('home_4_testing');
      await live(t, 6000);
      await snap('home_5_on');
      await t.tap(find.text('Серверы').last);
      await live(t, 100);
      await snap('servers_0_transition');
      await live(t, 100);
      await snap('servers_0_transition2');
      await live(t, 700);
      await snap('servers_1');
      await t.tap(find.byTooltip('Сначала быстрые'));
      await live(t, 250);
      await snap('servers_2_gliding');
      await live(t, 700);
      await snap('servers_3_sorted');
      await t.tap(find.textContaining('Швеция').first);
      await live(t, 800);
      await snap('servers_4_country');
      await close(t);
      await t.runAsync(api.stop);
    });

    testWidgets('speed and nav flow', (t) async {
      final api = FakeApi();
      await t.runAsync(api.start);
      await open(t);
      vpn.go(VpnState.started);
      await live(t, 7000);
      await snap('flow_0');
      await t.tap(find.bySemanticsLabel('Развернуть график скорости'));
      for (var i = 1; i <= 8; i++) {
        await t.pump(Duration(milliseconds: i == 1 ? 0 : 55));
        if (i > 1) await snap('flow_open_$i');
      }
      await live(t, 1500);
      await snap('flow_9');
      await t.tap(find.bySemanticsLabel('Свернуть график скорости'));
      for (var i = 1; i <= 8; i++) {
        await t.pump(Duration(milliseconds: i == 1 ? 0 : 55));
        if (i > 1) await snap('flow_shut_$i');
      }
      await live(t, 1000);
      await t.tap(find.text('Настройки'));
      for (var i = 1; i <= 7; i++) {
        await t.pump(Duration(milliseconds: i == 1 ? 0 : 70));
        if (i > 1) await snap('nav_$i');
      }
      await close(t);
      await t.runAsync(api.stop);
    });

    for (final (mode, colors, button) in [('light', 'netkings', 'shape'), ('amoled', 'orange', 'slide')]) {
      testWidgets('on $mode', (t) async {
        final api = FakeApi();
        await t.runAsync(api.start);
        files
          ..put('servers_collapsed', '1')
          ..put('speed_open', '1');
        await open(t);
        await t.runAsync(
          () => saveAppearance(
            Appearance()
              ..mode = mode
              ..colors = colors
              ..button = button,
          ),
        );
        vpn.go(VpnState.started);
        await live(t, 9000);
        await snap('home_$mode');
        await close(t);
        await t.runAsync(api.stop);
      });
    }

    testWidgets('welcome, news, error', (t) async {
      await open(t, sub: false);
      await live(t, 900);
      await snap('welcome');
      await close(t);
    });

    testWidgets('small phone, large font, edit mode', (t) async {
      final api = FakeApi();
      await t.runAsync(api.start);
      files.put('speed_open', '1');
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await open(t, size: const Size(340, 700));
      await live(t, 900);
      await snap('small_off');
      vpn.go(VpnState.started);
      await live(t, 7000);
      await snap('small_open');
      await t.tap(find.bySemanticsLabel('Свернуть график скорости'));
      await live(t, 1200);
      await snap('small_shut');
      await t.tap(find.text('Настройки'));
      await live(t, 800);
      await t.scrollUntilVisible(find.text('Другая подписка'), 300, scrollable: find.byType(Scrollable).first);
      await live(t, 300);
      await snap('small_settings');
      await t.scrollUntilVisible(find.text('Блоки главного экрана'), -300, scrollable: find.byType(Scrollable).first);
      await live(t, 300);
      await t.tap(find.text('Блоки главного экрана'));
      await live(t, 1200);
      await snap('small_edit');
      await close(t);
      await t.runAsync(api.stop);
    });

    testWidgets('on a wallpaper', (t) async {
      final api = FakeApi();
      await t.runAsync(api.start);
      files.put('speed_open', '1');
      addTearDown(() => look.value = null);
      await open(t);
      vpn.go(VpnState.started);
      for (final l in looks.values.take(2)) {
        look.value = l;
        await live(t, 4000);
        await snap('wall_${l.id}');
      }
      await close(t);
      await t.runAsync(api.stop);
    });

    testWidgets('last days, settings and a sheet', (t) async {
      await open(t, days: 1);
      await live(t, 1200);
      await snap('home_ending');
      await t.tap(find.text('Настройки'));
      await live(t, 800);
      await snap('settings_top');
      await t.tap(find.text('Как мерить пинг'));
      await live(t, 800);
      await snap('settings_sheet');
      await close(t);
    });

    testWidgets('finger on the graph and on the bar', (t) async {
      final api = FakeApi();
      await t.runAsync(api.start);
      files.put('speed_open', '1');
      await open(t);
      vpn.go(VpnState.started);
      await live(t, 7000);
      final r = t.getRect(find.byType(SpeedGraph));
      var g = await t.startGesture(r.center);
      await g.moveBy(const Offset(-30, 0));
      await live(t, 100);
      await g.moveBy(const Offset(-30, 0));
      await live(t, 400);
      await snap('finger_graph');
      await g.up();
      g = await t.startGesture(t.getCenter(find.text('Главная')));
      await g.moveBy(const Offset(40, 0));
      await live(t, 100);
      await snap('finger_bar_1');
      await g.moveBy(const Offset(50, 0));
      await live(t, 400);
      await snap('finger_bar_2');
      await g.up();
      await live(t, 600);
      await close(t);
      await t.runAsync(api.stop);
    });

    for (final wall in [false, true]) {
      testWidgets('pages fold ${wall ? 'on a wallpaper' : 'light'}', (t) async {
        final n = wall ? 'wall' : 'light';
        if (wall) {
          look.value = looks.values.first;
          addTearDown(() => look.value = null);
        } else {
          appearance.value = Appearance()..mode = 'light';
        }
        colorsVersion.value++;
        await open(t);
        await live(t, 1000);
        if (wall) {
          await t.runAsync(() => precacheImage(look.value!.image, t.element(find.byType(Home))));
          await live(t, 800);
        }
        await t.tap(find.text('Настройки'));
        await live(t, 800);
        await t.scrollUntilVisible(find.text('Другая подписка'), 300, scrollable: find.byType(Scrollable).first);
        await live(t, 300);
        await t.tap(find.text('Другая подписка'));
        for (var i = 0; i <= 7; i++) {
          await t.pump(Duration(milliseconds: i == 0 ? 0 : 60));
          if (i > 0) await snap('fold_${n}_open_$i');
        }
        await live(t, 900);
        await t.tap(find.byTooltip('Назад'));
        for (var i = 0; i <= 6; i++) {
          await t.pump(Duration(milliseconds: i == 0 ? 0 : 60));
          if (i > 0) await snap('fold_${n}_shut_$i');
        }
        await close(t);
      });
    }

    testWidgets('title, tooltip, toast', (t) async {
      final api = FakeApi();
      await t.runAsync(api.start);
      await open(t);
      vpn.go(VpnState.started);
      await live(t, 7000);
      await t.tap(find.text('NetKings'));
      await t.pump();
      for (final (i, ms) in [150, 200, 900, 300].indexed) {
        await live(t, ms);
        await snap('title_$i');
      }
      ScaffoldMessenger.of(t.element(find.byType(PowerButton))).showSnackBar(
        const SnackBar(content: Text('Нашёл сервер быстрее: Финляндия · main, 178 мс')),
      );
      await live(t, 600);
      await snap('toast');
      await t.pumpWidget(
        MaterialApp(
          theme: appTheme(Brightness.dark),
          home: const Scaffold(
            body: Center(
              child: Tooltip(
                triggerMode: TooltipTriggerMode.tap,
                richMessage: TextSpan(text: '65 мс  до сервера, твой интернет\n113 мс  дальше по VPN до сайта'),
                child: Text('178 мс'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('178 мс'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/tooltip.png'));
      await close(t);
      await t.runAsync(api.stop);
    });

    testWidgets('confetti, no internet, another subscription', (t) async {
      final was = checkNet;
      addTearDown(() => checkNet = was);
      checkNet = (_, {required vpnOn}) async => 'Нет сети. Дело не в VPN: включи Wi-Fi или мобильный интернет.';
      await open(t);
      await live(t, 1000);
      celebrate(t.element(find.byType(PowerButton)));
      for (final (i, ms) in [150, 300, 500, 700].indexed) {
        await live(t, ms);
        await snap('confetti_$i');
      }
      await live(t, 2000);
      await t.tap(find.byType(PowerButton));
      await live(t, 1500);
      await snap('no_internet');
      await t.tap(find.text('Настройки'));
      await live(t, 800);
      await t.scrollUntilVisible(find.text('Другая подписка'), 300, scrollable: find.byType(Scrollable).first);
      await live(t, 300);
      await t.tap(find.text('Другая подписка'));
      await live(t, 900);
      await snap('another');
      await close(t);
    });

    for (final (name, size, scale) in [('', Size(412, 915), 1.0), ('_small', Size(340, 640), 1.6)]) {
      testWidgets('protection and apps$name', (t) async {
        debugDisableShadows = false;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(() => appearance.value = Appearance());
        for (final (on, seen, mode) in [
          (true, (ip: '192.0.2.14', country: 'fi'), 'dark'),
          (false, (ip: '192.0.2.77', country: 'ru'), 'light'),
        ]) {
          appearance.value = Appearance()..mode = mode;
          colorsVersion.value++;
          final b = mode == 'dark' ? Brightness.dark : Brightness.light;
          await shot(t, Scaffold(key: UniqueKey()), size, 'blank', b);
          showModalBottomSheet<void>(
            context: t.element(find.byType(Scaffold)),
            isScrollControlled: true,
            showDragHandle: true,
            backgroundColor: palette.surface.withValues(alpha: 1),
            builder: (_) => ProtectionSheet(
              vpnOn: on,
              directRu: true,
              countries: const {'fi': 'Финляндия'},
              ask: () async => seen,
            ),
          );
          await t.pumpAndSettle();
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/protect_${mode == 'dark' ? 'ok' : 'off'}$name.png'));
          await t.pumpWidget(const SizedBox());
        }
        appearance.value = Appearance();
        colorsVersion.value++;
        const channel = MethodChannel('netkings/vpn');
        t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          (c) async => c.method == 'apps'
              ? {for (final (i, n) in ['Банк', 'Доставка еды', 'Игра', 'Карты', 'Маркетплейс с длинным названием', 'Такси'].indexed) 'x$i': n}
              : null,
        );
        addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
        await shot(t, AppsPage(key: UniqueKey(), picked: {'x0', 'x1'}), size, 'apps$name', Brightness.dark);
        debugDisableShadows = true;
      });
    }

    testWidgets('wide window', (t) async {
      await open(t, size: const Size(1100, 760));
      await live(t, 1200);
      await snap('home_wide');
      await close(t);
    });

    testWidgets('news', (t) async {
      await open(t, news: true);
      await live(t, 1500);
      await snap('news');
      await close(t);
    });

    testWidgets('error', (t) async {
      await open(t);
      vpn.error = 'нет разрешения на VPN';
      vpn.go(VpnState.stopped);
      await live(t, 1000);
      await snap('home_error');
      await close(t);
    });
  });

  Widget settings() => Scaffold(
    body: SafeArea(
      child: SettingsPage(
        settings: Settings(),
        subUrl: 'https://example.invalid/sub/0',
        update: null,
        onCheckUpdate: () async => (ok: true, update: null),
        onInstall: () {},
        embedded: true,
      ),
    ),
  );

  for (final (mode, colors) in [('dark', 'netkings'), ('light', 'teal'), ('amoled', 'orange')]) {
    testWidgets('settings $mode $colors', (t) async {
      appearance.value = Appearance()
        ..mode = mode
        ..colors = colors;
      colorsVersion.value++;
      await shot(t, settings(), const Size(412, 1700), 'settings_${mode}_$colors', brightness);
    });
  }

  testWidgets('buttons', (t) async {
    appearance.value = Appearance();
    colorsVersion.value++;
    Widget row(String style) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final (on, busy) in [(false, false), (false, true), (true, false)])
          SizedBox(
            width: 300,
            height: 220,
            child: Center(
              child: PowerButton(style: style, on: on, busy: busy, onTap: () {}),
            ),
          ),
      ],
    );
    await shot(
      t,
      Scaffold(body: Column(children: [for (final s in buttons.keys) row(s)])),
      const Size(940, 900),
      'buttons',
      Brightness.dark,
    );
  });
}
