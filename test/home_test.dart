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
    expect(find.text('Переключаюсь…'), findsOneWidget);
    await t.tap(find.text('lte').at(1)); // se-av1-lte
    await live(t, 3000);
    expect(vpn.picked, 'se-av1-lte');
    expect(vpn.state, VpnState.started);
    expect(find.text('Подключено'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await live(t, 16000); // timers of the page run out
  });
}
