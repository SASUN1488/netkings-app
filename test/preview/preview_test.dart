// Local screenshots of screens (not part of CI): NK_PREVIEW=1 flutter test test/preview --update-goldens
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netkings/main.dart';
import 'package:netkings/src/appearance.dart';
import 'package:netkings/src/news.dart';
import 'package:netkings/src/power_button.dart';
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

    for (final (mode, colors, button) in [('light', 'netkings', 'shape'), ('amoled', 'orange', 'slide')]) {
      testWidgets('on $mode', (t) async {
        final api = FakeApi();
        await t.runAsync(api.start);
        files.put('servers_collapsed', '1');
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
        onCheckUpdate: () async => null,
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
