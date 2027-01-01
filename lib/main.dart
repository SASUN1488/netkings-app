import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'src/appearance.dart';
import 'src/apps_page.dart';
import 'src/brand_title.dart';
import 'src/celebrate.dart';
import 'src/fold_transition.dart';
import 'src/idea.dart';
import 'src/monitor.dart';
import 'src/net_check.dart';
import 'src/news.dart';
import 'src/ping.dart';
import 'src/power_button.dart';
import 'src/protection_sheet.dart';
import 'src/rolling_text.dart';
import 'src/secrets.dart';
import 'src/settings.dart';
import 'src/singbox.dart';
import 'src/speed_header.dart';
import 'src/subscription.dart';
import 'src/update.dart';
import 'src/vpn.dart';

// colours come from the palette (src/appearance.dart): theme, accent, wallpaper / easter-egg pictures
Color get _bg => palette.bg;
Color get _surface => palette.surface;
Color get _high => palette.high;
Color get _line => palette.line;
Color get _purple => palette.accent;
Color get _green => palette.accent2;
Color get _muted => palette.muted;
Color get _fg => palette.fg;
const _red = Color(0xFFF0616D);
LinearGradient get _brand =>
    LinearGradient(colors: [_green, _purple], begin: Alignment.topLeft, end: Alignment.bottomRight);
const _shopBot = 'https://t.me/NetKingsvpn_bot';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadEggs();
  await loadAppearance();
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in [('Google Sans Flex', 'GoogleSansFlex'), ('Nunito', 'Nunito')]) {
      yield LicenseEntryWithLineBreaks([name], await rootBundle.loadString('assets/fonts/$file-OFL.txt'));
    }
  });
  runApp(const NetKingsApp());
}

/// Material 3 theme for [b] from the user's appearance: colours, font (bold + rounded by default).
ThemeData appTheme(Brightness b) {
  final s = schemeFor(b);
  final base = ThemeData(
    colorScheme: s,
    useMaterial3: true,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallback,
    brightness: b,
  );
  final bold = boldText, v = fontVariations;
  TextStyle? f(TextStyle? t, FontWeight w) => t?.copyWith(fontVariations: v, fontWeight: bold ? w : null);
  final t = base.textTheme;
  final text = t.copyWith(
    displayLarge: f(t.displayLarge, FontWeight.w700),
    displayMedium: f(t.displayMedium, FontWeight.w700),
    displaySmall: f(t.displaySmall, FontWeight.w700),
    headlineLarge: f(t.headlineLarge, FontWeight.w800),
    headlineMedium: f(t.headlineMedium, FontWeight.w800),
    headlineSmall: f(t.headlineSmall, FontWeight.w800),
    titleLarge: f(t.titleLarge, FontWeight.w800),
    titleMedium: f(t.titleMedium, FontWeight.w700),
    titleSmall: f(t.titleSmall, FontWeight.w700),
    bodyLarge: f(t.bodyLarge, FontWeight.w600),
    bodyMedium: f(t.bodyMedium, FontWeight.w600),
    bodySmall: f(t.bodySmall, FontWeight.w500),
    labelLarge: f(t.labelLarge, FontWeight.w700),
    labelMedium: f(t.labelMedium, FontWeight.w600),
    labelSmall: f(t.labelSmall, FontWeight.w600),
  );
  return base.copyWith(
    scaffoldBackgroundColor: look.value != null ? Colors.transparent : s.surface,
    textTheme: text,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: s.surfaceContainerHighest,
      contentTextStyle: text.bodyMedium?.copyWith(color: s.onSurface),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: s.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 18, offset: Offset(0, 6))],
      ),
      textStyle: text.bodyMedium?.copyWith(color: s.onSurface, fontSize: 13, height: 1.5),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      margin: const EdgeInsets.symmetric(horizontal: 16),
    ),
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {for (final p in TargetPlatform.values) p: const FoldTransitions()},
    ),
    // Material Symbols a bit heavier, to sit with the bold text
    iconTheme: IconThemeData(color: s.onSurfaceVariant, weight: 500, opticalSize: 24),
    dialogTheme: DialogThemeData(backgroundColor: s.surfaceContainerHigh),
  );
}

class NetKingsApp extends StatefulWidget {
  const NetKingsApp({super.key});

  @override
  State<NetKingsApp> createState() => _NetKingsAppState();
}

class _NetKingsAppState extends State<NetKingsApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // theme "Авто": the phone switched light / dark
  @override
  void didChangePlatformBrightness() {
    if (appearance.value.mode == 'system') colorsVersion.value++;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([look, appearance, colorsVersion]),
    builder: (context, _) {
      final b = brightness;
      return MaterialApp(
        title: 'NetKings VPN',
        debugShowCheckedModeBanner: false,
        builder: (context, child) {
          final w = wallpaper;
          final icons = b == Brightness.light ? Brightness.dark : Brightness.light;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            // the system bars follow the app's theme, which may differ from the phone's
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: icons,
              statusBarBrightness: b,
              systemNavigationBarColor: _bg,
              systemNavigationBarIconBrightness: icons,
            ),
            child: w == null
                ? ColoredBox(color: _bg, child: child!) // seen while one page turns into another
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: _bg, child: w),
                      child!,
                    ],
                  ),
          );
        },
        theme: appTheme(Brightness.light),
        darkTheme: appTheme(Brightness.dark),
        themeMode: b == Brightness.light ? ThemeMode.light : ThemeMode.dark,
        home: const Home(),
      );
    },
  );
}

/// Tests put a fake here.
@visibleForTesting
Vpn Function() makeVpn = Vpn.new;
@visibleForTesting
Future<Subscription> Function(String url) loadSubscription = fetchSubscription;
@visibleForTesting
Future<String?> Function(List<(String, int)> entries, {required bool vpnOn}) checkNet = netProblem;

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final vpn = makeVpn();
  late final String _secret; // of the core's local API; set before [loading] ends
  late final String _ruIps; // path of the Russian IP list; same
  Subscription? sub;
  Settings settings = Settings();
  Monitor? monitor;
  Update? update;
  double? updateProgress;
  bool autoPick = true; // "Автовыбор": the core picks the best of all servers; off = [server] by hand
  String? server; // e.g. "fi-relay3-grpc"
  Map<String, int?> pings = {}; // server list: last delay test, null = no answer
  bool testing = false;
  Set<String> _pending = {}; // servers whose answer this test still waits for
  bool byPing = false; // the server list sorted by ping, in [_order]
  List<String> _order = [];
  List<String> _fastest = []; // the servers that answered the last test, the best first: «Автовыбор» starts with them
  bool _moving = false; // to a faster server: the pings just measured stay, no new test (it would shuffle the list)
  String? _country; // the servers tab shows only this country
  bool _restarting = false, _restartAgain = false;
  VpnState _was = VpnState.stopped;
  bool _entered = false; // the blocks' entrance animation has been shown
  bool speedOpen = false; // the speed chips unfolded to the graph (the user's choice; it opens only while connected)
  late final _speed = AnimationController.unbounded(vsync: this, value: 0);
  double _flowTo = 0;
  bool _netChecked = false;
  String? _netMessage; // what [_checkNet] put into [message]
  bool collapsed = false; // home: the server list folded to one row (the server in use)
  int tab = 0; // bottom bar: 0 home, 1 servers, 2 settings
  int _slide = 1; // where the next tab comes from: 1 right, -1 left
  bool _changing = false; // «Другая подписка» is open
  bool editing = false; // the home screen's edit mode: blocks are moved / hidden right on it
  Settings? _settingsBefore; // settings as they were when the settings tab was opened
  bool loading = true, refreshing = false;
  // the watchdog gave up on the picked protocol / country / server: a wider pick until the user connects again
  bool _protoFallback = false, _countryFallback = false;
  String? message;
  DateTime? _lastFetch, _lastUpdateCheck, _lastAnswer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    vpn.addListener(_onVpn);
    look.addListener(_onEgg);
    appearance.addListener(_onEgg);
    colorsVersion.addListener(_onEgg);
    Vpn.onLink(_importLink);
    _init();
  }

  Future<void> _init() async {
    // all at once: one by one, every file waits for the one before
    final (secret, ruIps, auto, sorted, (folded, graph, fastest), picked, saved, cached, link) = await (
      Store.coreSecret(),
      Store.ruIps(),
      Store.read('auto_pick'),
      Store.read('servers_by_ping'),
      (Store.read('servers_collapsed'), Store.read('speed_open'), Store.read('fastest')).wait,
      Store.read('server'),
      Settings.load(),
      cachedSubscription(),
      Vpn.initialLink(),
    ).wait;
    _secret = secret;
    _ruIps = ruIps;
    autoPick = auto != '0';
    byPing = sorted == '1';
    collapsed = folded == '1';
    speedOpen = graph == '1';
    _fastest = (fastest ?? '').split(',');
    server = picked;
    settings = saved;
    sub = cached;
    loading = false;
    _onVpn(); // the VPN may have been running before the app was opened
    unawaited(_checkUpdate());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _entered = true;
      if (mounted) unawaited(showNews(context, updated: sub != null));
    });
    if (link != null) {
      await _importLink(link);
    } else if (sub != null) {
      unawaited(_refresh(silent: true));
      if (isDirectPing(settings.pingMethod)) unawaited(_testPings());
      if (settings.autoConnect && vpn.state == VpnState.stopped) unawaited(_toggle());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed) return;
    // the bot may have extended the subscription meanwhile; at most once per 10 min
    if (sub != null && (_lastFetch == null || DateTime.now().difference(_lastFetch!) > const Duration(minutes: 10))) {
      _refresh(silent: true);
    }
    if (_lastUpdateCheck == null || DateTime.now().difference(_lastUpdateCheck!) > const Duration(hours: 6)) {
      _checkUpdate();
    }
  }

  /// An answer is good for 5 minutes: the title is fun to tap, and GitHub takes 60 questions an hour from one address
  /// (everybody on the same VPN server has the same one).
  Future<UpdateAnswer> _checkUpdate() async {
    final at = _lastAnswer;
    if (at != null && DateTime.now().difference(at) < const Duration(minutes: 5)) return (ok: true, update: update);
    _lastUpdateCheck = DateTime.now();
    try {
      final u = await checkUpdate();
      _lastAnswer = DateTime.now();
      if (mounted) setState(() => update = u);
      return (ok: true, update: u);
    } catch (_) {
      return (ok: false, update: null);
    }
  }

  Future<void> _install() async {
    final u = update;
    if (u == null) return;
    if (!Platform.isAndroid) {
      _open(u.url); // desktop: the browser downloads the new archive
      return;
    }
    setState(() => updateProgress = 0);
    try {
      await installAndroid(u, (p) => setState(() => updateProgress = p));
    } catch (e) {
      debugPrint('update: $e');
      setState(() => message = 'Не удалось скачать обновление — проверь интернет и попробуй ещё раз');
    } finally {
      if (mounted) setState(() => updateProgress = null);
    }
  }

  void _onVpn() {
    if (loading) return; // _init calls again
    if (vpn.error != null && vpn.state == VpnState.stopped) message = 'Не удалось подключиться: ${vpn.error}';
    if (vpn.state == VpnState.started && _was == VpnState.starting) buzz(HapticFeedback.lightImpact);
    _was = vpn.state;
    if (vpn.state == VpnState.started && monitor == null) {
      monitor =
          Monitor(
              _secret,
              pingMethod: settings.pingMethod,
              entryOf: _entryOf,
              autoSwitch: settings.autoSwitch,
              onSwitch: _onSwitch,
              onDead: _onDead,
              home: _countryFallback ? _pick : null,
              onHome: _onHome,
            )
            ..addListener(_onMonitor)
            ..start();
      if (!_moving) _testSoon();
    } else if (vpn.state == VpnState.stopped && monitor != null) {
      monitor!.dispose();
      monitor = null;
      // numbers from the tunnel are meaningless without it: "—" until the next connect (direct ones stay)
      if (!_moving && !isDirectPing(settings.pingMethod)) pings = {};
    }
    _flow();
    setState(() {});
  }

  void _onMonitor() {
    final m = monitor;
    if (m != null && m.misses >= 2 && !_netChecked) {
      _netChecked = true; // once per outage
      unawaited(_checkNet());
    }
    if (m != null && m.misses == 0 && m.ping != null) {
      _netChecked = false;
      if (message != null && message == _netMessage) message = null; // it works again
    }
    setState(() {});
  }

  /// Nothing answers: is it the VPN or the internet itself? Says so on the home screen.
  Future<void> _checkNet() async {
    final entries = {for (final l in _leaves) ?_entryOf(l)}.toList();
    if (entries.isEmpty) return;
    final text = await checkNet(entries, vpnOn: vpn.state != VpnState.stopped);
    if (!mounted || text == null || vpn.state == VpnState.stopped) return;
    if (monitor case final m? when m.misses == 0 && m.ping != null) return; // came back meanwhile
    setState(() => message = _netMessage = text);
  }

  /// The core's API is up ~2 s after start: then the list shows real pings through each server. Only for this
  /// start: after a quick change of server an old timer would ask a core that is not up yet ("нет ответа").
  void _testSoon() {
    final m = monitor;
    Future.delayed(const Duration(seconds: 4), () => m != null && monitor == m ? _testPings(asked: false) : null);
  }

  void _onEgg() => setState(() {});

  void _toast(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  void _onSwitch(String leaf) {
    if (mounted) _toast('Переключился: ${_leafLabel(leaf)}');
  }

  List<String> get _leaves => sub == null ? const [] : leafTags(sub!);

  /// A server picked by hand that the subscription still has.
  bool get _manual => !autoPick && server != null && _leaves.contains(server);

  /// What the core is told to use: the hand-picked server, else "auto" (the best of all servers).
  String get _pick => _manual ? server! : 'auto';

  /// Where a fallback goes: a dead hand-picked server -> the best one of its country; a dead country -> "auto".
  String get _fallbackTo {
    if (!_manual) return 'auto';
    final c = sub!.countries.where((c) => c.id == server!.split('-').first);
    return c.isEmpty ? 'auto' : c.first.tag;
  }

  /// Nothing in the picked group answers even after a re-test: widen to every protocol, then every country
  /// (a hand-picked server: to its country).
  Future<void> _onDead() async {
    if (!settings.autoSwitch) return;
    if (!_manual && settings.protocol != 'auto' && !_protoFallback) {
      _protoFallback = true;
      _toast('${protocols[settings.protocol]} не отвечает — пробую все протоколы');
      await _restart();
    } else if (_pick != 'auto' && !_countryFallback) {
      _countryFallback = true;
      _toast(
        _manual
            ? 'Сервер не отвечает — временно переключаюсь на рабочий'
            : 'Серверы страны не отвечают — переключаюсь на самый быстрый',
      );
      await _restart();
    }
  }

  /// The user's pick answers again after a fallback: go back to it.
  Future<void> _onHome() async {
    if (!_countryFallback) return;
    _countryFallback = false;
    _toast('${_manual ? _leafLabel(server!) : 'Выбранный сервер'} снова работает — возвращаюсь');
    await _restart();
  }

  String _config() {
    final s = settings.copy();
    if (_protoFallback) s.protocol = 'auto';
    return buildConfig(sub!, _countryFallback ? _fallbackTo : _pick, s, _secret, _ruIps, _fastest);
  }

  Future<void> _importLink(String text) async {
    final url = parseSubscriptionLink(text);
    if (url == null) {
      setState(() => message = 'Это не ссылка подписки NetKings');
      return;
    }
    await _load(url);
  }

  Future<void> _load(String url, {bool silent = false}) async {
    setState(() {
      refreshing = true;
      if (!silent) message = null;
    });
    try {
      final s = await loadSubscription(url);
      _lastFetch = DateTime.now();
      final before = sub;
      setState(() => sub = s);
      if (_changing) {
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
        if (before?.url != url) pings = {};
        await _goTab(0);
      }
      if (before != null && s.renewedSince(before) && mounted) {
        celebrate(context);
        buzz(HapticFeedback.heavyImpact);
        final to = s.expires;
        _toast(to == null ? '🎉 Подписка теперь бессрочная' : '🎉 Подписка продлена до ${_SubscriptionCard._d(to)}');
      }
      // a new date or notice alone is no reason to drop the connection
      if (before != null && vpn.state == VpnState.started && jsonEncode(s.outbounds) != jsonEncode(before.outbounds)) {
        if (s.outbounds.isEmpty) {
          await vpn.stop();
          setState(() => message = s.notice ?? 'Подписка не активна');
        } else {
          await _restart();
        }
      }
      await _saveConfig();
    } catch (e) {
      // never the raw error: its text may carry the subscription link
      final text = e is SubscriptionError ? e.message : 'Не удалось загрузить подписку — проверь интернет';
      if (!silent || sub == null) setState(() => message = text);
    } finally {
      if (mounted) setState(() => refreshing = false);
    }
  }

  Future<void> _refresh({bool silent = false}) async {
    if (sub == null) return;
    final before = _lastFetch;
    await _load(sub!.url, silent: silent);
    if (!silent && mounted && _lastFetch != before) _toast('Подписка обновлена');
  }

  Future<void> _toggle() async {
    final s = sub;
    if (s == null || _restarting) return;
    buzz(HapticFeedback.mediumImpact);
    if (vpn.state == VpnState.started || vpn.state == VpnState.starting) {
      await vpn.stop();
      return;
    }
    if (!s.active || s.outbounds.isEmpty) {
      setState(() => message = s.notice ?? 'Подписка не активна');
      return;
    }
    _protoFallback = _countryFallback = false;
    setState(() => message = null);
    if (!await vpn.start(_config())) {
      setState(() => message = vpn.error ?? 'Нужно разрешить VPN-подключение');
    } else {
      unawaited(_checkNet());
    }
  }

  /// The next time the VPN gets into one of [want] (at most 15 s). Ask before the call that causes it.
  Future<void> _next(Set<VpnState> want) async {
    final c = Completer<void>();
    void l() {
      if (want.contains(vpn.state) && !c.isCompleted) c.complete();
    }

    vpn.addListener(l);
    await c.future.timeout(const Duration(seconds: 15), onTimeout: () {});
    vpn.removeListener(l);
  }

  /// New server / servers / settings while connected: stop, wait for it, start again. A change made meanwhile
  /// (a tap on another server) is not lost: once more with the newest choice.
  Future<void> _restart() async {
    if (_restarting) {
      _restartAgain = true;
      return;
    }
    if (vpn.state != VpnState.started && vpn.state != VpnState.starting) return _saveConfig();
    setState(() => _restarting = true);
    try {
      if (vpn.state == VpnState.starting) await _next({VpnState.started, VpnState.stopped});
      while (vpn.state == VpnState.started) {
        _restartAgain = false;
        final stopped = _next({VpnState.stopped});
        await vpn.stop();
        await stopped;
        final settled = _next({VpnState.started, VpnState.stopped});
        if (!await vpn.start(_config())) break;
        await settled;
        if (!_restartAgain) break;
      }
    } finally {
      if (mounted) {
        setState(() => _restarting = false);
        _flow();
      }
    }
  }

  /// The Quick Settings tile connects without the app, with this file: keep it as the app would connect now.
  Future<void> _saveConfig() async {
    if (!Platform.isAndroid || sub == null || vpn.state != VpnState.stopped) return;
    if (!sub!.active || sub!.outbounds.isEmpty) return Store.delete(Store.coreConfig); // the tile opens the app
    await Store.write(Store.coreConfig, _config());
  }

  /// A tap in the server list: that server only (Автовыбор goes off).
  Future<void> _pickServer(String tag) async {
    if (tag == server && _manual && !_countryFallback) return;
    buzz(HapticFeedback.selectionClick);
    final wasAuto = autoPick;
    _countryFallback = false;
    setState(() {
      server = tag;
      autoPick = false;
    });
    await Store.write('server', tag);
    await Store.write('auto_pick', '0');
    if (wasAuto) _toast('Автовыбор выключен — подключаюсь только к этому серверу');
    await _restart();
  }

  /// "Автовыбор" off: start from the server in use, so nothing changes until the user picks another one.
  Future<void> _setAutoPick(bool v) async {
    final before = _pick;
    final leaf = monitor?.leaf;
    setState(() {
      autoPick = v;
      if (!v && !_leaves.contains(server) && leaf != null && _leaves.contains(leaf)) server = leaf;
    });
    await Store.write('auto_pick', v ? '1' : '0');
    if (server != null) await Store.write('server', server!);
    if (_pick != before || _countryFallback) {
      _countryFallback = false;
      await _restart();
    }
    if (!v && monitor != null && pings.isEmpty) unawaited(_testPings());
  }

  /// The entry server (host, port) a server connects to.
  (String, int)? _entryOf(String leaf) {
    final o = _outboundsByTag[leaf];
    final h = o?['server'], port = o?['server_port'];
    return h is String && port is int ? (h, port) : null;
  }

  /// Pings for the server list. TCP / ICMP go straight to each server, so they work before connecting too
  /// (another VPN app being on makes them meaningless — the user picked them). The other ways need the core:
  /// a real request through every server (its delay test).
  Future<void> _testPings({bool asked = true}) async {
    final m = monitor;
    final method = settings.pingMethod;
    final direct = isDirectPing(method);
    if (testing || !mounted || (m == null && !direct)) return;
    final tags = _leaves;
    setState(() {
      testing = true;
      _pending = tags.toSet();
    });
    // every answer is shown as soon as it is there
    void got(String tag, int? ms) {
      if (!mounted || (!direct && monitor != m)) return; // disconnected meanwhile: keep "—"
      setState(() {
        pings = {...pings, tag: ms};
        _pending.remove(tag);
      });
    }

    if (direct) {
      final byHost = <String, Future<int?>>{}; // one ICMP ping per entry address, not per server
      await Future.wait([
        for (final t in tags)
          (switch (_entryOf(t)) {
            null => Future<int?>.value(),
            final e => method == 'icmp' ? byHost.putIfAbsent(e.$1, () => icmpPing(e.$1)) : tcpPingMedian(e.$1, e.$2),
          }).then((ms) => got(t, ms)),
      ]);
    } else {
      await m!.testServers(tags, {for (final l in tags) l: leafPingPort(sub!, l)}, got);
    }
    if (!mounted) return;
    setState(() {
      testing = false;
      _pending = {};
      _sort();
    });
    if (!direct && monitor != m) return _testSoon(); // reconnected meanwhile: those answers were dropped
    final answered = [
      for (final l in _order)
        if (pings[l] != null) l,
    ];
    if (answered.isEmpty) return;
    _fastest = answered;
    await Store.write('fastest', answered.join(','));
    await _moveToFaster(asked: asked);
  }

  /// «Автовыбор»: over to the best server of the list. By itself only for a real gain (pings tremble by a few ms, and
  /// every move drops the connections); after a test the user asked for, to the very first one.
  Future<void> _moveToFaster({required bool asked}) async {
    if (_manual || _countryFallback) return;
    final m = monitor, leaf = await m?.currentLeaf();
    if (leaf == null || monitor != m || vpn.state != VpnState.started) return;
    final any = settings.protocol == 'auto' || _protoFallback;
    final best = _fastest.where((l) => any || protocolOf(l) == settings.protocol).firstOrNull;
    final now = pings[leaf]; // null: the server in use did not answer the test
    if (best == null || best == leaf || (now != null && now - pings[best]! < (asked ? 1 : 15))) return;
    _toast('Нашёл сервер быстрее: ${_leafLabel(best)}, ${pings[best]} мс');
    _moving = true;
    await _restart();
    _moving = false;
    if (mounted && vpn.state != VpnState.started && !isDirectPing(settings.pingMethod)) setState(() => pings = {});
  }

  /// The order for «по пингу»: the fastest first, then untested, then silent ones. Set when a test is done, not
  /// with every answer, so the rows do not run around under the finger.
  void _sort() {
    int rank(String l) => pings[l] ?? (pings.containsKey(l) ? 1 << 30 : 1 << 29);
    final all = _leaves;
    _order = [...all]
      ..sort((a, b) {
        final c = rank(a).compareTo(rank(b));
        return c != 0 ? c : all.indexOf(a) - all.indexOf(b);
      });
  }

  Future<void> _setByPing() async {
    buzz(HapticFeedback.selectionClick);
    setState(() {
      byPing = !byPing;
      _sort();
    });
    await Store.write('servers_by_ping', byPing ? '1' : '0');
    if (byPing && pings.isEmpty) unawaited(_testPings());
  }

  bool get _canPing => !testing && (monitor != null || isDirectPing(settings.pingMethod));

  Future<void> _goTab(int i) async {
    if (i == tab) return;
    final leaving = tab;
    buzz(HapticFeedback.selectionClick);
    setState(() {
      _slide = i > tab ? 1 : -1;
      tab = i;
    });
    if (i == 2) _settingsBefore = settings.copy();
    if (leaving == 2) await _applySettings();
    if (i == 1 && pings.isEmpty) unawaited(_testPings());
  }

  /// Leaving the settings tab: save, restart the core / watchdog if what they use changed.
  Future<void> _applySettings() async {
    final before = _settingsBefore ?? settings.copy();
    _settingsBefore = null;
    await settings.save();
    if (!settings.sameCore(before)) {
      _protoFallback = false;
      await _restart();
    } else if ((settings.autoSwitch != before.autoSwitch || settings.pingMethod != before.pingMethod) &&
        monitor != null) {
      // the watchdog reads these at start: renew it
      monitor!.dispose();
      monitor = null;
      _onVpn();
    }
    if (settings.pingMethod != before.pingMethod) {
      pings = {};
      if (_canPing) unawaited(_testPings());
    }
    setState(() {});
  }

  /// Настройки → «Другая подписка». The old one stays until the new one is loaded: [_load] closes the page then.
  Future<void> _changeSub(BuildContext row) async {
    _changing = true;
    await unfold<void>(row, (_) => _ChangeSubPage(onLink: _change, onBot: () => _open(_shopBot)));
    _changing = false;
  }

  /// null = the subscription is changed, else why not.
  Future<String?> _change(String text) async {
    final before = sub;
    await _importLink(text);
    if (!identical(sub, before)) return null;
    final why = message;
    setState(() => message = null);
    return why;
  }

  Future<void> _showProtection() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: _surface.withValues(alpha: 1),
    builder: (_) => ProtectionSheet(
      vpnOn: _on,
      directRu: settings.directRu,
      countries: {for (final c in sub?.countries ?? const <Country>[]) c.id: c.name},
    ),
  );

  void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    vpn.removeListener(_onVpn);
    look.removeListener(_onEgg);
    appearance.removeListener(_onEgg);
    colorsVersion.removeListener(_onEgg);
    monitor?.dispose();
    vpn.dispose();
    _speed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return Scaffold(body: Center(child: CircularProgressIndicator()));
    final s = sub;
    if (s == null) {
      return Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            _Ambient(color: _purple, level: .2),
            SafeArea(
              child: _column(
                _Welcome(onLink: _importLink, onBot: () => _open(_shopBot), busy: refreshing, message: message),
              ),
            ),
          ],
        ),
      );
    }
    return PopScope(
      canPop: tab == 0 && !editing, // Android back: out of the edit mode / to the home tab first
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        editing ? setState(() => editing = false) : _goTab(0);
      },
      child: Scaffold(
        extendBody: true, // the pages scroll under the floating bar
        body: Stack(
          fit: StackFit.expand,
          children: [
            _Ambient(color: _on ? _green : _purple, level: tab != 0 ? 0 : (_on ? .2 : .11)),
            SafeArea(
              bottom: false,
              child: _column(
                AnimatedSwitcher(
                  duration: Duration(milliseconds: 360),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  // the new page comes from the side of its tab, the old one leaves to the other
                  transitionBuilder: (child, a) => FadeTransition(
                    // one page is gone before the other shows: they do not shine through each other
                    opacity: a.drive(CurveTween(curve: const Interval(.45, 1))),
                    child: SlideTransition(
                      position: Tween(
                        begin: Offset(.08 * _slide * (child.key == ValueKey((tab, editing)) ? 1 : -1), 0),
                        end: Offset.zero,
                      ).animate(a),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey((tab, editing)),
                    child: switch (tab) {
                      1 => _serversTab(s),
                      2 => SettingsPage(
                        settings: settings,
                        subUrl: s.url,
                        embedded: true,
                        update: update,
                        onCheckUpdate: _checkUpdate,
                        onInstall: () {
                          _goTab(0);
                          _install();
                        },
                        onEditHome: () async {
                          await _goTab(0);
                          if (mounted) setState(() => editing = true);
                        },
                        onChangeSub: _changeSub,
                        onProtection: _showProtection,
                      ),
                      _ => editing ? _editMain(s) : _main(s),
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: editing ? null : _NavBar(index: tab, onTap: _goTab),
      ),
    );
  }

  bool get _on => vpn.state == VpnState.started;

  /// The speed chips / graph to the state they should be in, as a spring (from wherever they are now).
  void _flow() {
    final to = speedOpen && _session ? 1.0 : 0.0;
    if (to == _flowTo) return;
    _flowTo = to;
    if (WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations) {
      _speed.value = to;
      return;
    }
    const spring = SpringDescription(mass: 1, stiffness: 230, damping: 19);
    _speed.animateWith(SpringSimulation(spring, _speed.value, to, _speed.velocity, snapToEnd: true));
  }

  Future<void> _toggleSpeed() async {
    buzz(HapticFeedback.lightImpact);
    speedOpen = !speedOpen;
    _flow();
    await Store.write('speed_open', speedOpen ? '1' : '0');
  }

  /// [speed] false = the edit mode: only the name.
  Widget _header({bool speed = true}) => SpeedHeader(
    open: speed ? _speed : kAlwaysDismissedAnimation,
    velocity: () => speed ? _speed.velocity : 0,
    shown: speed && _session,
    monitor: monitor,
    since: vpn.since,
    onTap: _toggleSpeed,
    onCheckUpdate: _checkUpdate,
  );

  /// The open graph takes some room from the connect button: it shrinks, and wobbles with the spring.
  Widget _squeezed(Widget block) => AnimatedBuilder(
    animation: _speed,
    child: block,
    builder: (context, child) {
      final k = 1 - .13 * _speed.value, jelly = (_speed.velocity * .005).clamp(-.05, .05);
      return Align(
        heightFactor: k,
        child: Transform.scale(
          scaleX: k * (1 + jelly),
          scaleY: k * (1 - jelly),
          child: SizedBox(width: double.infinity, child: child),
        ),
      );
    },
  );

  /// One movable block of the home screen; [preview] = inside the edit mode (the server list folded).
  Widget _block(Subscription s, String id, {bool preview = false}) {
    final st = vpn.state;
    final busy = _restarting || st == VpnState.starting || st == VpnState.stopping;
    final statusText = switch (st) {
      _ when _restarting => 'Переключаюсь…',
      VpnState.started => 'Подключено',
      VpnState.starting => 'Подключаю…',
      VpnState.stopping => 'Отключаю…',
      VpnState.stopped => 'Не подключено',
    };
    return switch (id) {
      'power' => _powerBlock(s, st, _on, busy, statusText),
      'servers' => _serversBlock(preview: preview),
      _ => _SubscriptionCard(sub: s, onBot: () => _open(s.bot.isNotEmpty ? s.bot : _shopBot)),
    };
  }

  /// The speed is there only while connected (and stays during a switch to another server).
  bool get _session => _on || _restarting;

  Widget _main(Subscription s) {
    final ids = [
      for (final id in appearance.value.blocks)
        if (id == 'power' || !appearance.value.hidden.contains(id)) id,
    ];
    if (s.ending) {
      // «Продлить» is not left under the long server list (or hidden)
      ids.remove('subscription');
      ids.insert(ids.indexOf('power') + 1, 'subscription');
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      color: _purple,
      child: ListView(
        key: const PageStorageKey('home'),
        padding: EdgeInsets.fromLTRB(20, 12, 20, _NavBar.space(context)),
        children: [
          _header(),
          AnimatedSize(
            duration: Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: message == null
                ? SizedBox(width: double.infinity)
                : _Notice(text: message!, onClose: () => setState(() => message = null)),
          ),
          if (update != null) ...[
            SizedBox(height: 12),
            _UpdateCard(update: update!, progress: updateProgress, onInstall: _install),
          ],
          // the blocks in the order the user set in the edit mode
          for (final (i, id) in ids.indexed)
            Appear(
              key: ValueKey(id),
              index: i,
              on: !_entered,
              child: id == 'power'
                  ? _squeezed(Padding(padding: EdgeInsets.only(top: 28), child: _block(s, id)))
                  : Padding(padding: EdgeInsets.only(top: 20), child: _block(s, id)),
            ),
        ],
      ),
    );
  }

  /// Edit mode: the real blocks (a live preview) in a reorderable list, gently jiggling.
  Widget _editMain(Subscription s) => _HomeEditor(
    header: _header(speed: false),
    build: (id) => _block(s, id, preview: true),
    onDone: () => setState(() => editing = false),
  );

  Widget _powerBlock(Subscription s, VpnState st, bool on, bool busy, String statusText) => Column(
    children: [
      // holding the button 1.5 s turns «Автовыбор» on (a tap still connects / disconnects: the long press
      // wins the gesture only when the finger stays that long)
      RawGestureDetector(
        gestures: {
          LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
            () => LongPressGestureRecognizer(duration: const Duration(milliseconds: 1500)),
            (r) => r.onLongPress = _holdAutoPick,
          ),
        },
        child: PowerButton(
          style: appearance.value.button,
          on: on,
          busy: busy,
          stopping: st == VpnState.stopping && !_restarting,
          onTap: busy ? null : _toggle,
        ),
      ),
      SizedBox(height: 20),
      AnimatedSwitcher(
        duration: Duration(milliseconds: 300),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: Offset(0, .5), end: Offset.zero).animate(a),
            child: child,
          ),
        ),
        child: Text(
          statusText,
          key: ValueKey(statusText),
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: on ? _green : _fg),
        ),
      ),
      SizedBox(height: 6),
      Text(
        _restarting || st == VpnState.starting
            ? (_manual ? _leafLabel(server!) : 'Выбираю самый быстрый сервер')
            : st == VpnState.stopping
            ? 'Секунду…'
            : on
            ? _onLabel(s)
            : (appearance.value.button == 'slide' ? 'Проведи, чтобы подключиться' : 'Нажми, чтобы подключиться'),
        textAlign: TextAlign.center,
        style: TextStyle(color: _muted, fontSize: 14),
      ),
      if (!autoPick) ...[
        SizedBox(height: 2),
        Text(
          'Зажми кнопку, чтобы вернуть автовыбор',
          textAlign: TextAlign.center,
          style: TextStyle(color: _muted.withValues(alpha: .7), fontSize: 12),
        ),
      ],
    ],
  );

  Widget _serversBlock({bool preview = false}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          InkWell(
            onTap: _toggleCollapsed,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Row(
                children: [
                  Text(
                    'Серверы',
                    style: TextStyle(color: _fg, fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  AnimatedRotation(
                    turns: collapsed ? 0 : .5,
                    duration: Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    child: Icon(Symbols.expand_more_rounded, color: _muted, size: 22),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Обновить подписку',
            visualDensity: VisualDensity.compact,
            onPressed: refreshing ? null : _refresh,
            icon: refreshing
                ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(Symbols.sync_rounded, color: _muted, size: 20),
          ),
          IconButton(
            tooltip: 'Проверить пинг',
            visualDensity: VisualDensity.compact,
            onPressed: _canPing ? _testPings : null,
            icon: testing
                ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(Symbols.speed_rounded, color: _muted, size: 20),
          ),
          // a large font: the chip shrinks instead of running off the screen
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(fit: BoxFit.scaleDown, child: _pingChip()),
            ),
          ),
        ],
      ),
      SizedBox(height: 4),
      AnimatedSize(
        duration: Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: collapsed || preview ? _currentRow() : _serverList(),
      ),
    ],
  );

  /// Holding the connect button: «Автовыбор» back on.
  Future<void> _holdAutoPick() async {
    buzz(HapticFeedback.heavyImpact);
    if (autoPick) {
      _toast('Автовыбор уже включён');
      return;
    }
    await _setAutoPick(true);
    if (mounted) _toast('Автовыбор включён — подключаюсь к самому быстрому серверу');
  }

  /// The ping of the server in use (connected) or of the picked one (TCP / ICMP before connecting), as a
  /// small chip in the servers' header; NK Ping also shows its parts.
  Widget _pingChip() {
    final m = monitor;
    String? text, parts;
    Color color = _muted;
    if (m != null) {
      if (m.ping == null && m.misses < 2) return SizedBox.shrink();
      text = _pingText(m);
      color = _pingColor(m);
      if (m.misses == 0 && m.ping != null && m.pingToServer != null) {
        final r = PingResult(m.ping!, m.pingToServer);
        parts = '${r.toServer} + ${r.beyond}';
      }
    } else if (_manual && pings.containsKey(server)) {
      final p = pings[server];
      text = p == null ? 'нет ответа' : '$p мс';
      color = p == null ? _red : _green;
    }
    if (text == null) return SizedBox.shrink();
    final chip = AnimatedContainer(
      duration: Duration(milliseconds: 250),
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: .16), borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Symbols.network_ping_rounded, size: 16, color: color),
          SizedBox(width: 6),
          RollingText(
            text,
            style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.w800, fontFeatures: tabular),
          ),
          if (parts != null) ...[SizedBox(width: 6), Text(parts, style: TextStyle(color: _muted, fontSize: 12))],
        ],
      ),
    );
    return parts == null
        ? chip
        : Tooltip(
            // NK Ping: where the time goes — the user's own internet or the VPN
            richMessage: TextSpan(
              children: [
                TextSpan(
                  text: '${m!.pingToServer} мс',
                  style: TextStyle(color: _purple, fontWeight: FontWeight.w800),
                ),
                const TextSpan(text: '  до сервера, твой интернет\n'),
                TextSpan(
                  text: '${PingResult(m.ping!, m.pingToServer).beyond} мс',
                  style: TextStyle(color: _green, fontWeight: FontWeight.w800),
                ),
                const TextSpan(text: '  дальше по VPN до сайта'),
              ],
            ),
            triggerMode: TooltipTriggerMode.tap,
            showDuration: const Duration(seconds: 4),
            child: chip,
          );
  }

  Map<String, Map> get _outboundsByTag => {for (final o in sub?.outbounds ?? []) '${o['tag']}': o as Map};

  /// Like Incy: one flat list of every server — flag, name, protocol line, ping. A tap = that server only.
  Widget _serversTab(Subscription s) {
    return RefreshIndicator(
      onRefresh: _testPings,
      color: _purple,
      child: ListView(
        key: const PageStorageKey('servers'),
        padding: EdgeInsets.fromLTRB(16, 12, 16, _NavBar.space(context)),
        children: [
          Row(
            children: [
              Padding(
                padding: EdgeInsets.only(left: 4),
                child: Text('Серверы', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              ),
              Spacer(),
              IconButton(
                tooltip: byPing ? 'Обычный порядок' : 'Сначала быстрые',
                isSelected: byPing,
                onPressed: _setByPing,
                icon: Icon(Symbols.swap_vert_rounded, color: byPing ? _green : _muted),
              ),
              IconButton(
                tooltip: 'Проверить пинг',
                onPressed: _canPing ? _testPings : null,
                icon: testing
                    ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(Symbols.speed_rounded, color: _muted),
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(
              autoPick
                  ? 'Сейчас включён автовыбор. Нажми на сервер — буду подключаться только к нему.'
                  : 'Подключаюсь только к выбранному серверу. Вернуть автовыбор — зажми кнопку подключения на главной.',
              style: TextStyle(color: _muted, fontSize: 13),
            ),
          ),
          if (s.countries.length > 1)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none, // the chips run out at the screen's edge, not before it
              padding: EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  for (final (id, name) in [(null, 'Все'), for (final c in s.countries) (c.id, _flag(c) + c.name)])
                    Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: _Chip(
                        label: name,
                        on: _country == id,
                        onTap: () {
                          buzz(HapticFeedback.selectionClick);
                          setState(() => _country = id);
                        },
                      ),
                    ),
                ],
              ),
            ),
          _serverList(country: s.countries.any((c) => c.id == _country) ? _country : null),
        ],
      ),
    );
  }

  Future<void> _toggleCollapsed() async {
    setState(() => collapsed = !collapsed);
    await Store.write('servers_collapsed', collapsed ? '1' : '0');
  }

  /// Folded list: the server in use (connected) or the picked one, with its ping; a tap unfolds the list.
  Widget _currentRow() {
    final m = monitor;
    final live = m?.leaf != null && _leaves.contains(m!.leaf) ? m.leaf : null;
    final l = live ?? (_manual ? server : null);
    if (l == null) {
      return _ServerRow(
        flag: '⚡',
        title: 'Автовыбор',
        parts: [],
        subtitle: 'Лучший из ${_leaves.length} серверов',
        selected: false,
        inUse: false,
        tested: false,
        showPing: false,
        onTap: _toggleCollapsed,
      );
    }
    // connected: the live ping of the header (one round trip), else the list's last test
    final ping = live != null && m!.ping != null && m.misses < 2 ? m.ping : pings[l];
    final tested = live != null ? (m!.ping != null || pings.containsKey(l)) : pings.containsKey(l);
    return _ServerRow(
      flag: _flagOf(l),
      title: _leafName(l),
      parts: _protoParts(_outboundsByTag[l]),
      selected: _manual && server == l,
      inUse: live != null,
      tested: tested,
      ping: ping,
      showPing: false, // the chip in the header shows it
      onTap: _toggleCollapsed,
    );
  }

  /// Every server, Incy style. Автовыбор on: the one the core uses has a green dot; a tap = that server only.
  /// The server in use shows the live ping (the same number as the chip); the others the last list test.
  Widget _serverList({String? country}) {
    final m = monitor;
    final live = m != null && m.ping != null && m.misses < 2 ? m.ping : null;
    final obs = _outboundsByTag;
    final all = _leaves;
    // the subscription may have changed since the last sorting
    final order = byPing && _order.length == all.length && _order.every(all.contains) ? _order : all;
    return _GlideList(
      rows: {
        for (final l in order)
          if (country == null || l.split('-').first == country)
            l: _ServerRow(
              flag: _flagOf(l),
              title: _leafName(l),
              parts: _protoParts(obs[l]),
              selected: _manual && server == l,
              inUse: m?.leaf == l,
              tested: (m?.leaf == l && live != null) || pings.containsKey(l),
              waiting: _pending.contains(l),
              ping: m?.leaf == l && live != null ? live : pings[l],
              onTap: () => _pickServer(l),
            ),
      },
    );
  }

  /// The entries (RU relays) in subscription order: the 2nd one's servers are named "2 main" etc., as in Incy.
  List<String> get _entries {
    final entries = <String>[];
    for (final l in _leaves) {
      final p = l.split('-');
      if (p.length < 3) continue;
      final e = p.sublist(1, p.length - 1).join('-');
      if (!entries.contains(e)) entries.add(e);
    }
    return entries;
  }

  /// "fi-relay3-grpc" -> "2 grpc"
  String _leafName(String leaf) {
    final p = leaf.split('-');
    if (p.length < 3) return leaf;
    final i = _entries.indexOf(p.sublist(1, p.length - 1).join('-'));
    return '${i > 0 ? '${i + 1} ' : ''}${p.last}';
  }

  /// Flag emoji of the server's country; Windows has no flag glyphs: the country code.
  String _flagOf(String leaf) {
    final id = leaf.split('-').first;
    final c = sub?.countries.where((c) => c.id == id) ?? <Country>[];
    return Platform.isWindows || c.isEmpty || c.first.flag.isEmpty ? id.toUpperCase() : c.first.flag;
  }

  /// "VLESS · TCP · REALITY" from the outbound itself.
  static List<String> _protoParts(Map? o) {
    if (o == null) return [];
    final type = '${o['type']}';
    final tr = (o['transport'] as Map?)?['type'] as String? ?? (type == 'hysteria2' ? 'quic' : 'tcp');
    final tls = o['tls'] as Map?;
    final sec = (tls?['reality'] as Map?)?['enabled'] == true ? 'REALITY' : (tls?['enabled'] == true ? 'TLS' : '');
    const names = {
      'tcp': 'TCP',
      'grpc': 'gRPC',
      'quic': 'QUIC',
      'http': 'XHTTP',
      'ws': 'WS',
      'httpupgrade': 'HTTPUpgrade',
    };
    return [type.toUpperCase(), names[tr] ?? tr.toUpperCase(), if (sec.isNotEmpty) sec];
  }

  /// Windows fonts have no flag emoji (they come out as "FI"): names only there
  static String _flag(Country c) => Platform.isWindows || c.flag.isEmpty ? '' : '${c.flag} ';

  /// "fi-relay3-grpc" -> "🇫🇮 Финляндия · VLESS gRPC · вход 2"
  String _leafLabel(String leaf) {
    final s = sub;
    final parts = leaf.split('-');
    if (s == null || parts.length < 3) return leaf;
    final c = s.countries.where((c) => c.id == parts.first);
    final entries = <String>[];
    for (final o in s.outbounds) {
      final p = '${o['tag']}'.split('-');
      if (p.length >= 3 && o['type'] != 'urltest') {
        final e = p.sublist(1, p.length - 1).join('-');
        if (!entries.contains(e)) entries.add(e);
      }
    }
    final entry = parts.sublist(1, parts.length - 1).join('-');
    final proto = protocols[protocolOf(leaf)] ?? _protoNames[protocolOf(leaf)] ?? protocolOf(leaf);
    return [
      if (c.isNotEmpty) _flag(c.first) + c.first.name,
      proto,
      if (entries.length > 1) 'вход ${entries.indexOf(entry) + 1}',
    ].join(' · ');
  }

  /// Profiles that are not a choice in the settings (protocols) but do come in the subscription.
  static const _protoNames = {'lte': 'VLESS LTE', 'reserve': 'VLESS XHTTP'};

  String _onLabel(Subscription s) {
    final leaf = monitor?.leaf;
    if (leaf != null && leaf.split('-').length >= 3) return _leafLabel(leaf);
    return _manual && !_countryFallback ? _leafLabel(server!) : 'Самый быстрый сервер';
  }
}

/// "…" only while the first answer is awaited; one missed round keeps the last value (greyed),
/// two in a row are a real "нет ответа".
String _pingText(Monitor? m) {
  if (m == null) return '—';
  if (m.misses >= 2) return 'нет ответа';
  return m.ping == null ? '…' : '${m.ping} мс';
}

Color _pingColor(Monitor? m) {
  final ping = m?.ping;
  if (m == null || ping == null) return _muted;
  if (m.misses >= 2) return _red;
  if (m.misses == 1) return _muted;
  return _msColor(ping);
}

Color _msColor(int ms) => ms < 400 ? _green : (ms < 1000 ? _purple : _red);

/// A soft light behind the connect button: violet when off, green and brighter when connected.
class _Ambient extends StatelessWidget {
  final Color color;
  final double level;
  const _Ambient({required this.color, required this.level});

  @override
  Widget build(BuildContext context) {
    // a wallpaper has its own look, and the black theme stays black
    final a = look.value != null || appearance.value.mode == 'amoled' ? 0.0 : level;
    return IgnorePointer(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -.62),
            radius: 1.15,
            colors: [
              color.withValues(alpha: a),
              color.withValues(alpha: a * .35),
              color.withValues(alpha: 0),
            ],
            stops: const [0, .45, 1],
          ),
        ),
      ),
    );
  }
}

/// What went wrong, on top of the home screen where it is seen.
class _Notice extends StatelessWidget {
  final String text;
  final VoidCallback onClose;
  const _Notice({required this.text, required this.onClose});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
    decoration: BoxDecoration(color: _red.withValues(alpha: .15), borderRadius: BorderRadius.circular(20)),
    child: Row(
      children: [
        const Icon(Symbols.error_rounded, color: _red, fill: 1),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: _fg, fontSize: 14),
          ),
        ),
        IconButton(
          tooltip: 'Закрыть',
          onPressed: onClose,
          icon: Icon(Symbols.close_rounded, color: _muted, size: 20),
        ),
      ],
    ),
  );
}

/// A filter choice: tonal and rounder when it is on, like a picked server.
class _Chip extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const _Chip({required this.label, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    child: _Tile(
      radius: on ? 20 : 12,
      color: on ? Color.alphaBlend(_purple.withValues(alpha: .3), _surface) : _surface,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Text(
        label,
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: on ? _fg : _muted),
      ),
    ),
  );
}

/// A panel that can be tapped: the ripple is drawn over its colour, inside its corners.
class _Tile extends StatelessWidget {
  final double radius;
  final Color color;
  final VoidCallback onTap;
  final EdgeInsets padding;
  final Widget child;
  const _Tile({
    required this.radius,
    required this.color,
    required this.onTap,
    required this.padding,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
    decoration: BoxDecoration(color: color, image: panelImage, borderRadius: BorderRadius.circular(radius)),
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

/// Rows of one height that glide to their new places when the order or the filter changes.
class _GlideList extends StatelessWidget {
  final Map<String, Widget> rows;
  const _GlideList({required this.rows});

  @override
  Widget build(BuildContext context) {
    // the row's own height: the flag tile or, with a large system font, its two lines of text
    final ts = MediaQuery.textScalerOf(context);
    final h = max(66.0, 23 + (ts.scale(17) + ts.scale(13)) * 1.45) + 8;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOutCubicEmphasized,
      height: h * rows.length,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (i, e) in rows.entries.indexed)
            AnimatedPositioned(
              key: ValueKey(e.key),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeInOutCubicEmphasized,
              top: i * h,
              left: 0,
              right: 0,
              height: h,
              child: e.value,
            ),
        ],
      ),
    );
  }
}

/// Ping as signal bars: 4 = fast, a red cross = no answer; while the test runs the bars wave.
class _Signal extends StatefulWidget {
  final int? ping;
  final bool tested, waiting;
  const _Signal({required this.ping, required this.tested, required this.waiting});

  @override
  State<_Signal> createState() => _SignalState();
}

class _SignalState extends State<_Signal> with SingleTickerProviderStateMixin {
  late final _wave = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  void _sync() {
    if (!widget.waiting) {
      _wave.stop();
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
  }

  /// How bright bar [i] is while waiting: a wave from left to right.
  double _glow(int i) {
    final c = max(0.0, cos(2 * pi * (_wave.value - i / 5)));
    return .25 + .75 * c * c;
  }

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Signal old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.ping;
    if (widget.tested && p == null && !widget.waiting) {
      return const Icon(Symbols.signal_disconnected_rounded, size: 18, color: _red);
    }
    final bars = p == null ? 0 : (p < 200 ? 4 : (p < 400 ? 3 : (p < 1000 ? 2 : 1)));
    final color = p == null ? _muted : _msColor(p);
    return AnimatedBuilder(
      animation: _wave,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 4; i++)
            AnimatedContainer(
              duration: Duration(milliseconds: widget.waiting ? 0 : 250),
              margin: const EdgeInsets.only(left: 2),
              width: 3.5,
              height: 5.0 + 3 * i,
              decoration: BoxDecoration(
                color: widget.waiting
                    ? _purple.withValues(alpha: _glow(i))
                    : (i < bars ? color : _muted.withValues(alpha: .28)),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      ),
    );
  }
}

/// The home screen's edit mode: its real blocks (so it is a live preview) in a reorderable list. Blocks jiggle
/// a little; the one being dragged lifts (bigger, with a shadow) and the others slide out of its way. Drag by
/// the name chip (or a long press anywhere on a block), the eye hides / shows a block. Saved at once.
class _HomeEditor extends StatefulWidget {
  final Widget header;
  final Widget Function(String id) build;
  final VoidCallback onDone;
  const _HomeEditor({required this.header, required this.build, required this.onDone});

  @override
  State<_HomeEditor> createState() => _HomeEditorState();
}

class _HomeEditorState extends State<_HomeEditor> with SingleTickerProviderStateMixin {
  late final _jiggle = AnimationController(vsync: this, duration: const Duration(milliseconds: 260))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _jiggle.dispose();
    super.dispose();
  }

  Appearance get _a => appearance.value;

  Future<void> _set(void Function(Appearance a) change) async {
    final a = _a.copy();
    change(a);
    await saveAppearance(a);
    if (mounted) setState(() {});
  }

  Widget _frame(String id, int i) {
    final hidden = _a.hidden.contains(id);
    return Padding(
      key: ValueKey(id),
      padding: const EdgeInsets.only(bottom: 14),
      child: AnimatedBuilder(
        animation: _jiggle,
        // neighbours tilt the other way, like icons on a phone's home screen in edit mode
        builder: (context, child) =>
            Transform.rotate(angle: (i.isEven ? 1 : -1) * (_jiggle.value - .5) * .008, child: child),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 250),
          opacity: hidden ? .45 : 1,
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
            decoration: BoxDecoration(
              color: _purple.withValues(alpha: .07),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: _purple.withValues(alpha: hidden ? .25 : .6), width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ReorderableDragStartListener(
                            index: i,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
                              decoration: BoxDecoration(color: _high, borderRadius: BorderRadius.circular(14)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Symbols.drag_indicator_rounded, size: 18, color: _fg),
                                  const SizedBox(width: 4),
                                  Text(blockNames[id]!, style: TextStyle(fontSize: 13, color: _fg)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (hidden)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Text('скрыт', style: TextStyle(color: _muted, fontSize: 12)),
                      ),
                    if (id == 'power')
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Icon(Symbols.lock_rounded, size: 18, color: _muted),
                      )
                    else
                      IconButton.filledTonal(
                        tooltip: hidden ? 'Показать' : 'Скрыть',
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          buzz(HapticFeedback.selectionClick);
                          _set((a) => hidden ? a.hidden.remove(id) : a.hidden.add(id));
                        },
                        icon: Icon(hidden ? Symbols.visibility_off_rounded : Symbols.visibility_rounded, size: 20),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                // a preview: nothing inside reacts to taps while editing
                IgnorePointer(child: widget.build(id)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: widget.header),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
        child: Row(
          children: [
            Icon(Symbols.edit_rounded, color: _purple, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Режим редактирования',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            TextButton(
              onPressed: () => _set((a) {
                a.blocks = blockNames.keys.toList();
                a.hidden = {};
              }),
              child: const Text('Сбросить'),
            ),
            FilledButton(onPressed: widget.onDone, child: const Text('Готово')),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Text(
          'Перетаскивай блоки за название, глаз — скрыть или показать',
          style: TextStyle(color: _muted, fontSize: 12),
        ),
      ),
      Expanded(
        child: ReorderableListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          buildDefaultDragHandles: false,
          onReorderStart: (_) => buzz(HapticFeedback.mediumImpact),
          onReorderItem: (from, to) => _set((a) => a.blocks.insert(to, a.blocks.removeAt(from))),
          // the dragged block lifts: a little bigger, a coloured shadow
          proxyDecorator: (child, _, anim) => AnimatedBuilder(
            animation: anim,
            builder: (context, c) {
              final t = Curves.easeOutBack.transform(anim.value);
              return Transform.scale(
                scale: 1 + .04 * t,
                child: Material(
                  color: Colors.transparent,
                  elevation: 14 * anim.value,
                  shadowColor: _purple.withValues(alpha: .6),
                  borderRadius: BorderRadius.circular(28),
                  child: c,
                ),
              );
            },
            child: child,
          ),
          children: [for (var i = 0; i < _a.blocks.length; i++) _frame(_a.blocks[i], i)],
        ),
      ),
    ],
  );
}

class _UpdateCard extends StatelessWidget {
  final Update update;
  final double? progress;
  final VoidCallback onInstall;
  const _UpdateCard({required this.update, required this.progress, required this.onInstall});

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(16, 12, 12, 12),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), color: _purple.withValues(alpha: .16)),
    child: Row(
      children: [
        Icon(Symbols.system_update_rounded, color: _green),
        SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Доступна версия ${update.version}', style: TextStyle(fontWeight: FontWeight.w800)),
              SizedBox(height: 2),
              progress == null
                  ? Text('У тебя $appVersion', style: TextStyle(color: _muted, fontSize: 13))
                  : Padding(
                      padding: EdgeInsets.only(top: 6, right: 8),
                      child: LinearProgressIndicator(value: progress, color: _green, backgroundColor: _line),
                    ),
            ],
          ),
        ),
        FilledButton(
          onPressed: progress == null ? onInstall : null,
          style: FilledButton.styleFrom(backgroundColor: _purple, foregroundColor: palette.onAccent),
          child: Text('Обновить'),
        ),
      ],
    ),
  );
}

List<Color> get _protoColors => brightness == Brightness.light
    ? [const Color(0xFF2B63D9), _muted, const Color(0xFF5B7F00)]
    : [const Color(0xFF6EA8FE), _muted, const Color(0xFFC6E36B)];

/// One server, Incy style: flag tile, name, coloured protocol line, ping on the right.
class _ServerRow extends StatelessWidget {
  final String flag, title;
  final List<String> parts;
  final String? subtitle; // instead of the protocol line
  final bool selected, inUse, tested;
  final bool waiting; // its ping is being measured
  final bool showPing;
  final int? ping;
  final VoidCallback onTap;
  const _ServerRow({
    required this.flag,
    required this.title,
    required this.parts,
    this.subtitle,
    required this.selected,
    required this.inUse,
    required this.tested,
    this.waiting = false,
    this.ping,
    this.showPing = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = ping;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        selected: selected,
        // Material 3 Expressive: the picked server is tonal and rounder
        child: _Tile(
          radius: selected ? 28 : 20,
          color: selected ? Color.alphaBlend(_purple.withValues(alpha: .22), _surface) : _surface,
          onTap: onTap,
          padding: const EdgeInsets.fromLTRB(10, 10, 16, 10),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: _high, borderRadius: BorderRadius.circular(14)),
                child: Text(
                  flag,
                  style: TextStyle(
                    fontSize: flag.length <= 2 && flag.codeUnits.every((c) => c < 128) ? 14 : 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (inUse)
                          Container(
                            margin: const EdgeInsets.only(left: 8),
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(color: _green, shape: BoxShape.circle),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    if (subtitle != null)
                      Text(subtitle!, style: TextStyle(color: _muted, fontSize: 13))
                    else
                      Text.rich(
                        TextSpan(
                          children: [
                            for (var i = 0; i < parts.length; i++) ...[
                              if (i > 0)
                                TextSpan(
                                  text: ' · ',
                                  style: TextStyle(color: _muted),
                                ),
                              TextSpan(
                                text: parts[i],
                                style: TextStyle(color: _protoColors[i < 2 ? i : 2]),
                              ),
                            ],
                          ],
                        ),
                        maxLines: 1, // the rows of _GlideList have a fixed height
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                  ],
                ),
              ),
              if (showPing) ...[
                const SizedBox(width: 8),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: ScaleTransition(scale: Tween(begin: .8, end: 1.0).animate(a), child: child),
                  ),
                  child: Text(
                    waiting ? '' : (!tested ? '—' : (p == null ? 'нет ответа' : '$p мс')),
                    key: ValueKey('$waiting$tested$p'),
                    style: TextStyle(
                      fontSize: p == null && tested ? 12 : 14,
                      color: !tested ? _muted : (p == null ? _red : _msColor(p)),
                      fontFeatures: tabular,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _Signal(ping: ping, tested: tested, waiting: waiting),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A floating bar with round ends; the oval behind the chosen tab flows over to the next one.
class _NavBar extends StatefulWidget {
  final int index;
  final ValueChanged<int> onTap;
  const _NavBar({required this.index, required this.onTap});

  static const _height = 68.0, _below = 10.0;

  /// What the pages leave free at the bottom: they scroll under the bar.
  static double space(BuildContext context) => _height + _below + MediaQuery.paddingOf(context).bottom + 16;

  @override
  State<_NavBar> createState() => _NavBarState();
}

class _NavBarState extends State<_NavBar> with SingleTickerProviderStateMixin {
  static const _items = [
    (Symbols.home_rounded, 'Главная'),
    (Symbols.dns_rounded, 'Серверы'),
    (Symbols.tune_rounded, 'Настройки'),
  ];
  late final _move = AnimationController(vsync: this, duration: const Duration(milliseconds: 560), value: 1);
  late double _left = widget.index.toDouble(), _right = _left; // where the oval's edges set off, in tabs
  late double _to = _left; // where it goes: a tab, or the finger that drags it
  bool _forward = true, _dragging = false;

  /// The oval's edges now, on the way to [_to]: the front one hurries, the back one is pulled after it.
  (double, double) _edges() {
    final front = const Interval(0, .6, curve: Curves.easeOutCubic).transform(_move.value);
    final back = const Interval(.08, 1, curve: Curves.easeOutBack).transform(_move.value);
    return (_left + (_to - _left) * (_forward ? back : front), _right + (_to - _right) * (_forward ? front : back));
  }

  @override
  void didUpdateWidget(_NavBar old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index && !_dragging) _go(widget.index.toDouble());
  }

  void _go(double to) {
    if (to == _to) return;
    final (l, r) = _edges(); // a tap in the middle of the way goes on from there
    _left = l;
    _right = r;
    _forward = to > (l + r) / 2;
    _to = to;
    _move.forward(from: 0);
  }

  /// The tab under the finger; it opens when the finger is lifted.
  int get _near => _dragging ? _to.round() : widget.index;

  /// The oval flows to the finger and then stays under it.
  void _drag(double x, double tab) {
    final to = (x / tab - .5).clamp(0.0, _items.length - 1.0), near = _near;
    setState(() {
      if (_dragging) {
        _to = to;
      } else {
        _dragging = true;
        _go(to);
      }
    });
    if (_near != near) buzz(HapticFeedback.selectionClick);
  }

  void _drop() {
    final i = _near;
    setState(() => _dragging = false);
    _go(i.toDouble());
    widget.onTap(i);
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  Widget _item(int i) {
    final (icon, label) = _items[i];
    final here = i == _near;
    return Expanded(
      child: Semantics(
        button: true,
        selected: here,
        child: InkWell(
          onTap: () => widget.onTap(i),
          customBorder: const StadiumBorder(),
          splashFactory: NoSplash.splashFactory, // the oval on its way is the answer to a tap
          highlightColor: Colors.transparent,
          child: TweenAnimationBuilder(
            tween: Tween(end: here ? 1.0 : 0.0),
            duration: const Duration(milliseconds: 320),
            builder: (context, on, _) {
              final color = Color.lerp(_muted, _fg, on)!;
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: color, fill: on, size: 25),
                  const SizedBox(height: 1),
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(fontSize: 12, height: 1.25, fontWeight: FontWeight.w700, color: color),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const round = BorderRadius.all(Radius.circular(_NavBar._height / 2));
    final bar = DecoratedBox(
      decoration: BoxDecoration(color: _high, image: panelImage, borderRadius: round),
      child: Material(
        type: MaterialType.transparency,
        child: LayoutBuilder(
          builder: (context, box) {
            final tab = box.maxWidth / _items.length;
            return GestureDetector(
              onHorizontalDragStart: (d) => _drag(d.localPosition.dx, tab),
              onHorizontalDragUpdate: (d) => _drag(d.localPosition.dx, tab),
              onHorizontalDragEnd: (_) => _drop(),
              onHorizontalDragCancel: () => _dragging ? _drop() : null,
              child: Stack(
                children: [
                  AnimatedBuilder(
                    animation: _move,
                    builder: (context, _) {
                      final (l, r) = _edges();
                      final thin = 5 + 5 * (r - l).abs().clamp(0.0, 1.0); // stretched, it gets thinner
                      return Positioned(
                        left: l * tab + 5,
                        width: (r - l + 1) * tab - 10,
                        top: thin,
                        bottom: thin,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: _purple.withValues(alpha: .3),
                            shape: const StadiumBorder(),
                          ),
                        ),
                      );
                    },
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (var i = 0; i < _items.length; i++) _item(i)],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    return Container(
      // the page fades out under the bar instead of sticking out below it
      decoration: look.value != null
          ? null
          : BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_bg.withValues(alpha: 0), _bg],
                stops: const [0, .8],
              ),
            ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, _NavBar._below + MediaQuery.paddingOf(context).bottom),
      child: Center(
        heightFactor: 1,
        child: Container(
          height: _NavBar._height,
          constraints: const BoxConstraints(maxWidth: 440),
          decoration: BoxDecoration(
            borderRadius: round,
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: .3), blurRadius: 20, offset: const Offset(0, 6)),
            ],
          ),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3, // as Material's own bar: a huge font must not burst it
            child: look.value == null
                ? bar
                : ClipRRect(
                    borderRadius: round, // see-through on a wallpaper: what scrolls under it is blurred
                    child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16), child: bar),
                  ),
          ),
        ),
      ),
    );
  }
}

class _SubscriptionCard extends StatelessWidget {
  final Subscription sub;
  final VoidCallback onBot;
  const _SubscriptionCard({required this.sub, required this.onBot});

  @override
  Widget build(BuildContext context) {
    final exp = sub.expires;
    final left = exp?.difference(DateTime.now());
    final String line;
    Color color = _fg;
    if (sub.notice != null) {
      line = sub.notice!;
      color = _red;
    } else if (!sub.active) {
      line = 'Подписка не активна';
      color = _red;
    } else if (exp == null) {
      line = 'Подписка бессрочная';
    } else if (left!.isNegative) {
      line = 'Подписка закончилась';
      color = _red;
    } else {
      line = 'Подписка до ${_d(exp)}';
      if (left.inDays < 3) color = _purple;
    }
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: _surface, image: panelImage, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(gradient: _brand, borderRadius: BorderRadius.circular(14)),
                child: Icon(Symbols.workspace_premium_rounded, color: palette.onAccent, fill: 1, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: color),
                    ),
                    if (left != null && !left.isNegative && sub.notice == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text('Осталось ${_left(left)}', style: TextStyle(color: _muted, fontSize: 13)),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onBot,
                  style: FilledButton.styleFrom(
                    backgroundColor: _purple,
                    foregroundColor: palette.onAccent,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text('Продлить', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: onBot,
                  style: FilledButton.styleFrom(
                    backgroundColor: _high,
                    foregroundColor: _fg,
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text('Поддержка', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _d(DateTime t) => '${t.day.toString().padLeft(2, '0')}.${t.month.toString().padLeft(2, '0')}.${t.year}';

  static String _left(Duration d) {
    if (d.inDays >= 1) return '${d.inDays} ${_plural(d.inDays, 'день', 'дня', 'дней')}';
    if (d.inHours < 1) return 'меньше часа';
    return '${d.inHours} ${_plural(d.inHours, 'час', 'часа', 'часов')}';
  }

  static String _plural(int n, String one, String few, String many) {
    final m10 = n % 10, m100 = n % 100;
    if (m10 == 1 && m100 != 11) return one;
    if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return few;
    return many;
  }
}

/// Connection settings (changes are saved and applied when the page closes).
class SettingsPage extends StatefulWidget {
  final Settings settings;
  final String subUrl; // «Предложить иконку» sends to the subscription's server
  final Update? update;
  final Future<UpdateAnswer> Function() onCheckUpdate;
  final VoidCallback onInstall;
  final VoidCallback? onEditHome; // Главный экран → «Режим редактирования»
  final void Function(BuildContext row)? onChangeSub;
  final VoidCallback? onProtection;
  final bool embedded; // a tab of the home screen (no app bar, nothing to pop)
  const SettingsPage({
    super.key,
    required this.settings,
    required this.subUrl,
    required this.update,
    required this.onCheckUpdate,
    required this.onInstall,
    this.onEditHome,
    this.onChangeSub,
    this.onProtection,
    this.embedded = false,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  Settings get s => widget.settings;
  Update? update;
  bool checking = false;
  String? checked;

  final _taps = <DateTime>[]; // the secret: 7 taps on the version line within 3 s
  bool sending = false; // an icon idea is on its way

  Appearance get _a => appearance.value;

  /// Appearance changes apply at once (they do not touch the core).
  Future<void> _setA(void Function(Appearance a) change) async {
    buzz(HapticFeedback.selectionClick);
    final a = _a.copy();
    change(a);
    await saveAppearance(a);
    if (mounted) setState(() {});
  }

  void _say(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  Widget _label(String t, [String? sub]) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(t, style: TextStyle(fontSize: 16, color: _fg)),
      if (sub != null) Text(sub, style: TextStyle(color: _muted, fontSize: 12)),
    ],
  );

  Widget _themeRow() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('Тема'),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              side: BorderSide.none,
              backgroundColor: _high,
              foregroundColor: _muted,
              selectedBackgroundColor: _purple,
              selectedForegroundColor: palette.onAccent,
            ),
            segments: [for (final e in modes.entries) ButtonSegment(value: e.key, label: Text(e.value))],
            selected: {_a.mode},
            onSelectionChanged: (v) => _setA((a) => a.mode = v.first),
          ),
        ),
      ],
    ),
  );

  Widget _colorsRow() {
    final items = <(String, String, Color?)>[
      for (final e in seeds.entries) (e.key, e.value.$1, e.value.$2),
      if (hasSystemColors) ('system', 'Material You', null),
      if (hasOwnWallpaper) ('wallpaper', 'Из обоев', null),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('Цвета'),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 12, children: [for (final it in items) _colorDot(it)]),
        ],
      ),
    );
  }

  /// A colour choice; the picked one morphs from a circle into a rounded square (M3 Expressive).
  Widget _colorDot((String, String, Color?) it) {
    final sel = _a.colors == it.$1;
    final l = look.value;
    return InkWell(
      onTap: () => _setA((a) => a.colors = it.$1),
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: 70,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutBack,
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(sel ? 15 : 24),
                color: it.$1 == 'netkings' ? null : it.$3,
                gradient: it.$1 == 'netkings'
                    ? const LinearGradient(colors: [Color(0xFF2EE59D), Color(0xFF9D6BFF)])
                    : (it.$1 == 'system'
                          ? const SweepGradient(
                              colors: [
                                Color(0xFFE5484D),
                                Color(0xFFFFC53D),
                                Color(0xFF3DBE5C),
                                Color(0xFF4C7DFF),
                                Color(0xFFE5484D),
                              ],
                            )
                          : null),
                image: it.$1 == 'wallpaper' && l != null ? DecorationImage(image: l.image, fit: BoxFit.cover) : null,
              ),
              child: sel ? const Icon(Symbols.check_rounded, color: Colors.white) : null,
            ),
            const SizedBox(height: 4),
            Text(
              it.$2,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: sel ? _fg : _muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _wallpaperRow() {
    final l = look.value;
    final own = hasOwnWallpaper;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: _high,
                  borderRadius: BorderRadius.circular(16),
                  image: l != null ? DecorationImage(image: l.image, fit: BoxFit.cover) : null,
                ),
                child: l == null ? Icon(Symbols.wallpaper_rounded, color: _muted) : null,
              ),
              const SizedBox(width: 14),
              Expanded(child: _label('Обои', own ? 'Своя картинка' : (l != null ? 'Секретная тема 🤫' : 'Без обоев'))),
              if (l != null)
                IconButton(
                  tooltip: 'Убрать обои',
                  onPressed: () async {
                    await clearWallpaper();
                    if (mounted) setState(() {});
                  },
                  icon: Icon(Symbols.close_rounded, color: _muted),
                ),
              FilledButton.tonal(
                onPressed: () async {
                  final t = await pickWallpaper();
                  if (!mounted) return;
                  setState(() {});
                  _say(t);
                },
                child: Text(l == null ? 'Выбрать' : 'Сменить'),
              ),
            ],
          ),
          if (own)
            Row(
              children: [
                Icon(Symbols.brightness_6_rounded, size: 18, color: _muted),
                Expanded(
                  child: Slider(
                    value: _a.wallDim,
                    max: .85,
                    // live preview while dragging; saved once at the end
                    onChanged: (v) => appearance.value = _a.copy()..wallDim = v,
                    onChangeEnd: (v) => _setA((a) => a.wallDim = v),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _fontRows() => Column(
    children: [
      for (final e in fonts.entries)
        ListTile(
          onTap: () async {
            // «Свой»: a file first (again when it is already on = another file)
            if (e.key == 'custom' && (_a.fontFile == null || _a.font == 'custom')) {
              Navigator.of(context).pop(); // the answer is a toast on the page
              final t = await pickFont();
              if (mounted) _say(t);
              return;
            }
            await _setA((a) => a.font = e.key);
          },
          title: Text(
            e.value.$1,
            style: switch (e.key) {
              'flex' => const TextStyle(
                fontFamily: 'GoogleSansFlex',
                fontFamilyFallback: ['Nunito'],
                fontVariations: [FontVariation('ROND', 100)],
                fontWeight: FontWeight.w800,
              ),
              'flex_plain' => const TextStyle(
                fontFamily: 'GoogleSansFlex',
                fontVariations: [],
                fontWeight: FontWeight.w500,
              ),
              _ => null,
            },
          ),
          subtitle: Text(
            e.key == 'custom' && _a.fontFile != null ? 'Свой файл · нажми ещё раз, чтобы сменить' : e.value.$2,
            style: TextStyle(color: _muted, fontSize: 12),
          ),
          trailing: _radioMark(_a.font == e.key),
        ),
    ],
  );

  Widget _buttonPicker() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(left: 4), child: _label('Кнопка подключения')),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.3,
          children: [
            for (final e in buttons.entries)
              InkWell(
                onTap: () => _setA((a) => a.button = e.key),
                borderRadius: BorderRadius.circular(24),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding: const EdgeInsets.fromLTRB(10, 14, 10, 8),
                  decoration: BoxDecoration(
                    color: _a.button == e.key ? Color.alphaBlend(_purple.withValues(alpha: .22), _bg) : _bg,
                    borderRadius: BorderRadius.circular(_a.button == e.key ? 28 : 18),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: IgnorePointer(
                          child: FittedBox(child: PowerButton(style: e.key, on: false, busy: false)),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(e.value, style: TextStyle(fontSize: 13, color: _a.button == e.key ? _fg : _muted)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Future<void> _suggestIcon() async {
    final p = await pickIdeaPicture();
    if (p == null || !mounted) return;
    if (p.startsWith('!')) return _say(p.substring(1));
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('Отправить картинку?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.file(File(p), height: 160, fit: BoxFit.contain),
            ),
            const SizedBox(height: 14),
            Text(
              'Она уйдёт команде NetKings. Если понравится — появится как иконка в одном из следующих обновлений.',
              style: TextStyle(color: _muted, fontSize: 14),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Отправить')),
        ],
      ),
    );
    if (go != true || !mounted) return;
    setState(() => sending = true);
    final t = await sendIdea(widget.subUrl, p);
    if (!mounted) return;
    setState(() => sending = false);
    _say(t);
  }

  void _versionTap() {
    final now = DateTime.now();
    _taps
      ..add(now)
      ..removeWhere((t) => now.difference(t) > const Duration(seconds: 3));
    if (_taps.length < 7) return;
    _taps.clear();
    buzz(HapticFeedback.mediumImpact);
    _secretField();
  }

  Future<void> _secretField() async {
    final ctl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('🤫'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
          decoration: InputDecoration(
            hintText: 'Код',
            filled: true,
            fillColor: _bg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: _line),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: _line),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Отмена', style: TextStyle(color: _muted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(ctl.text),
            child: Text('ОК', style: TextStyle(color: _purple)),
          ),
        ],
      ),
    );
    ctl.dispose();
    if (code == null || code.trim().isEmpty || !mounted) return;
    final said = await runEgg(code);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(said ?? 'Ничего не произошло 👀')));
  }

  @override
  void initState() {
    super.initState();
    update = widget.update;
    if (Platform.isAndroid) unawaited(warmApps(s.bypass));
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 26, 24, 10),
    child: Text(
      title,
      style: TextStyle(color: _purple, fontSize: 14, fontWeight: FontWeight.w800),
    ),
  );

  /// Material 3 Expressive grouped list: rows are separate tonal tiles, big radius on the group's ends.
  Widget _card(List<Widget> children) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++)
          Container(
            margin: EdgeInsets.only(top: i == 0 ? 0 : 3),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: _surface,
              image: panelImage,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(i == 0 ? 24 : 6),
                bottom: Radius.circular(i == children.length - 1 ? 24 : 6),
              ),
            ),
            child: Material(type: MaterialType.transparency, child: children[i]),
          ),
      ],
    ),
  );

  /// A setting with a few choices: one row with the picked one; a tap opens all of them in a sheet.
  Widget _choice(IconData icon, String title, String now, List<Widget> Function() options) => ListTile(
    onTap: () => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: _surface.withValues(alpha: 1),
      // the fonts change the sheet itself
      builder: (_) => ListenableBuilder(
        listenable: appearance,
        builder: (_, _) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                  child: Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                ),
                ...options(),
              ],
            ),
          ),
        ),
      ),
    ),
    leading: _icon(icon),
    title: Text(title),
    subtitle: Text(now, style: TextStyle(color: _muted, fontSize: 12)),
    trailing: Icon(Symbols.chevron_right_rounded, color: _muted),
  );

  Widget _icon(IconData i) => Icon(i, color: _purple);

  /// One choice of a [_choice] sheet: picks it and closes the sheet.
  Widget _radio<T>(String title, T value, T group, ValueChanged<T> onChanged, {String? subtitle, String? badge}) =>
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        onTap: () {
          buzz(HapticFeedback.selectionClick);
          setState(() => onChanged(value));
          Navigator.of(context).pop();
        },
        title: badge == null
            ? Text(title)
            : Row(
                children: [
                  Text(title),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: _green.withValues(alpha: .18),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badge,
                      style: TextStyle(color: _green, fontSize: 11, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
        subtitle: subtitle == null ? null : Text(subtitle, style: TextStyle(color: _muted, fontSize: 12)),
        trailing: _radioMark(value == group),
      );

  Widget _radioMark(bool on) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 250),
    switchInCurve: Curves.easeOutBack,
    transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
    child: Icon(
      on ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded,
      key: ValueKey(on),
      color: on ? _green : _muted,
    ),
  );

  Widget _switch(IconData icon, String title, String subtitle, bool value, ValueChanged<bool> onChanged) =>
      SwitchListTile(
        secondary: _icon(icon),
        value: value,
        onChanged: (v) {
          buzz(HapticFeedback.selectionClick);
          setState(() => onChanged(v));
        },
        title: Text(title),
        subtitle: Text(subtitle, style: TextStyle(color: _muted, fontSize: 12)),
      );

  static const _protoHints = {
    'auto': 'Сам выбирает самый быстрый из работающих',
    'main': 'Основной, маскируется под обычный сайт',
    'grpc': 'Запасной, если основной режут',
  };

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      key: const PageStorageKey('settings'),
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16), // the bar is part of it
      children: [
        if (widget.embedded)
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Text('Настройки', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          ),
        _section('Подключение'),
        _card([
          if (widget.onProtection != null)
            ListTile(
              onTap: widget.onProtection,
              leading: _icon(Symbols.verified_user_rounded),
              title: const Text('Проверить защиту'),
              subtitle: Text('Какую страну и адрес сейчас видят сайты', style: TextStyle(color: _muted, fontSize: 12)),
              trailing: Icon(Symbols.chevron_right_rounded, color: _muted),
            ),
          _choice(
            Symbols.vpn_lock_rounded,
            'Протокол',
            protocols[s.protocol]!,
            () => [
              for (final e in protocols.entries)
                _radio(e.value, e.key, s.protocol, (v) => s.protocol = v, subtitle: _protoHints[e.key]),
            ],
          ),
          _choice(
            Symbols.dns_rounded,
            'DNS',
            dnsServers[s.dns]!.$1,
            () => [for (final e in dnsServers.entries) _radio(e.value.$1, e.key, s.dns, (v) => s.dns = v)],
          ),
          _choice(
            Symbols.network_ping_rounded,
            'Как мерить пинг',
            pingMethods[s.pingMethod]!.$1,
            () => [
              for (final e in pingMethods.entries)
                _radio(
                  e.value.$1,
                  e.key,
                  s.pingMethod,
                  (v) => s.pingMethod = v,
                  subtitle: e.value.$2,
                  badge: e.key == 'nk' ? 'наш' : null,
                ),
            ],
          ),
          _switch(
            Symbols.autorenew_rounded,
            'Автопереключение',
            'Если сервер или протокол перестал отвечать — сразу перейти на рабочий',
            s.autoSwitch,
            (v) => s.autoSwitch = v,
          ),
          _switch(
            Symbols.home_pin_rounded,
            'Сайты РФ напрямую',
            'Госуслуги, банки и .ru на российских серверах — без VPN: быстрее и без блокировок',
            s.directRu,
            (v) => s.directRu = v,
          ),
          if (Platform.isAndroid)
            Builder(
              builder: (row) => ListTile(
                onTap: () async {
                  final picked = {...s.bypass};
                  await unfold<void>(row, (_) => AppsPage(picked: picked));
                  if (mounted) setState(() => s.bypass = picked.toList());
                },
                leading: _icon(Symbols.alt_route_rounded),
                title: const Text('Приложения мимо VPN'),
                subtitle: Text(
                  s.bypass.isEmpty ? 'Банки, доставка и всё, что ругается на VPN' : 'Выбрано: ${s.bypass.length}',
                  style: TextStyle(color: _muted, fontSize: 12),
                ),
                trailing: Icon(Symbols.chevron_right_rounded, color: _muted),
              ),
            ),
          _switch(
            Symbols.rocket_launch_rounded,
            'Подключаться при запуске',
            'VPN включается сам, как только открываешь приложение',
            s.autoConnect,
            (v) => s.autoConnect = v,
          ),
          if (Platform.isAndroid)
            ListTile(
              onTap: Vpn.openSystemSettings,
              leading: _icon(Symbols.lock_rounded),
              title: const Text('Постоянный VPN и блокировка без VPN'),
              subtitle: Text(
                'Системные настройки Android: «Постоянная VPN» и «Блокировать соединения без VPN»',
                style: TextStyle(color: _muted, fontSize: 12),
              ),
              trailing: Icon(Symbols.open_in_new_rounded, color: _muted, size: 20),
            ),
        ]),
        _section('Оформление'),
        _card([
          _themeRow(),
          _colorsRow(),
          _wallpaperRow(),
          _buttonPicker(),
          _choice(Symbols.match_case_rounded, 'Шрифт', fonts[_a.font]!.$1, () => [_fontRows()]),
          ListTile(
            onTap: widget.onEditHome,
            leading: _icon(Symbols.edit_rounded),
            title: const Text('Блоки главного экрана'),
            subtitle: Text(
              'Переставляй и скрывай блоки прямо на главном экране',
              style: TextStyle(color: _muted, fontSize: 12),
            ),
            trailing: Icon(Symbols.chevron_right_rounded, color: _muted),
          ),
        ]),
        _section('Приложение'),
        _card([
          _switch(
            Symbols.vibration_rounded,
            'Вибрация',
            'Лёгкий отклик на нажатия и подключение',
            _a.haptics,
            (v) => saveAppearance(_a.copy()..haptics = v),
          ),
          if (Platform.isAndroid)
            ListTile(
              onTap: () async {
                if (!await Vpn.addTile() && mounted) _say('Открой шторку, нажми «Изменить» и перетащи NetKings наверх');
              },
              leading: _icon(Symbols.toggle_on_rounded),
              title: const Text('Кнопка в шторке'),
              subtitle: Text(
                'Включать и выключать VPN, не открывая приложение',
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            ),
          ListTile(
            onTap: sending ? null : _suggestIcon,
            leading: _icon(Symbols.add_photo_alternate_rounded),
            title: const Text('Предложить иконку'),
            subtitle: Text(
              'Пришли свою картинку — лучшие добавим в обновлении',
              style: TextStyle(color: _muted, fontSize: 12),
            ),
            trailing: sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : null,
          ),
          Builder(
            builder: (row) => ListTile(
              onTap: () => widget.onChangeSub?.call(row),
              leading: _icon(Symbols.swap_horiz_rounded),
              title: const Text('Другая подписка'),
              subtitle: Text('Войти по другой ссылке из бота', style: TextStyle(color: _muted, fontSize: 12)),
              trailing: Icon(Symbols.chevron_right_rounded, color: _muted),
            ),
          ),
          ListTile(
            leading: _icon(Symbols.info_rounded),
            // no ripple, no hint: the secret field opens after 7 quick taps
            title: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _versionTap,
              child: Text('NetKings $appVersion'),
            ),
            subtitle: Text(
              update != null ? 'Доступна версия ${update!.version}' : (checked ?? 'Обновления проверяются сами'),
              style: TextStyle(color: update != null ? _green : _muted, fontSize: 12),
            ),
            trailing: update != null
                ? FilledButton(
                    onPressed: () {
                      if (!widget.embedded) Navigator.of(context).pop();
                      widget.onInstall();
                    },
                    style: FilledButton.styleFrom(backgroundColor: _purple, foregroundColor: palette.onAccent),
                    child: const Text('Обновить'),
                  )
                : TextButton(
                    onPressed: checking
                        ? null
                        : () async {
                            setState(() => checking = true);
                            final a = await widget.onCheckUpdate();
                            if (mounted) {
                              setState(() {
                                checking = false;
                                update = a.update ?? update;
                                checked = a.ok ? 'Последняя версия' : 'Не получилось проверить';
                              });
                            }
                          },
                    child: checking
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text('Проверить', style: TextStyle(color: _purple)),
                  ),
          ),
        ]),
      ],
    );
    return widget.embedded
        ? list
        : Scaffold(
            appBar: AppBar(backgroundColor: _bg, title: const Text('Настройки')),
            body: list,
          );
  }
}

/// A wide desktop window: the page stays a column in the middle.
Widget _column(Widget page) => Align(
  alignment: Alignment.topCenter,
  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: page),
);

/// «Другая подписка»: the welcome screen with a way back.
class _ChangeSubPage extends StatefulWidget {
  final Future<String?> Function(String) onLink; // null = done, else why not
  final VoidCallback onBot;
  const _ChangeSubPage({required this.onLink, required this.onBot});

  @override
  State<_ChangeSubPage> createState() => _ChangeSubPageState();
}

class _ChangeSubPageState extends State<_ChangeSubPage> {
  bool _busy = false;
  String? _message;

  Future<void> _add(String link) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final why = await widget.onLink(link);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = why;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        _Ambient(color: _purple, level: .2),
        SafeArea(
          child: _column(
            _Welcome(
              onLink: _add,
              onBot: widget.onBot,
              onBack: () => Navigator.of(context).pop(),
              busy: _busy,
              message: _message,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Welcome extends StatefulWidget {
  final Future<void> Function(String) onLink;
  final VoidCallback onBot;
  final VoidCallback? onBack; // there is a subscription to go back to
  final bool busy;
  final String? message;
  const _Welcome({required this.onLink, required this.onBot, this.onBack, required this.busy, this.message});

  @override
  State<_Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<_Welcome> {
  final ctl = TextEditingController();

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  /// The link from the clipboard, added at once.
  Future<void> _paste() async {
    final t = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim() ?? '';
    if (t.isEmpty || !mounted) return;
    ctl.text = t;
    await widget.onLink(t);
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(24, widget.onBack == null ? 56 : 12, 24, 24),
    children: [
      if (widget.onBack != null) ...[
        Row(
          children: [
            IconButton(tooltip: 'Назад', onPressed: widget.onBack, icon: const Icon(Symbols.arrow_back_rounded)),
            const SizedBox(width: 4),
            const Text('Другая подписка', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(52, 0, 0, 24),
          child: Text('Текущая останется, пока не добавишь новую', style: TextStyle(color: _muted, fontSize: 13)),
        ),
      ],
      Appear(index: 0, child: Image.asset('assets/icon/icon.png', height: 112, filterQuality: FilterQuality.medium)),
      const SizedBox(height: 16),
      const Text(
        'NetKings VPN',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      Text(
        'Работает там, где другие не работают',
        textAlign: TextAlign.center,
        style: TextStyle(color: _muted, fontSize: 15),
      ),
      const SizedBox(height: 40),
      FilledButton.icon(
        onPressed: widget.onBot,
        icon: const Icon(Symbols.send_rounded),
        label: const Text('Получить доступ в боте', style: TextStyle(fontWeight: FontWeight.w600)),
        style: FilledButton.styleFrom(
          backgroundColor: _purple,
          foregroundColor: palette.onAccent,
          minimumSize: const Size.fromHeight(52),
        ),
      ),
      const SizedBox(height: 10),
      Text(
        'Пробный период 3 дня — бесплатно. В боте нажми «📲 Открыть в NetKings».',
        textAlign: TextAlign.center,
        style: TextStyle(color: _muted, fontSize: 13),
      ),
      const SizedBox(height: 32),
      Text('УЖЕ ЕСТЬ ССЫЛКА?', style: TextStyle(color: _muted, fontSize: 12, letterSpacing: 1.2)),
      const SizedBox(height: 10),
      TextField(
        controller: ctl,
        decoration: InputDecoration(
          hintText: 'https://…/sub/…',
          suffixIcon: IconButton(
            tooltip: 'Вставить',
            onPressed: widget.busy ? null : _paste,
            icon: Icon(Symbols.content_paste_rounded, color: _purple),
          ),
          filled: true,
          fillColor: _surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: _line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: _line),
          ),
        ),
      ),
      const SizedBox(height: 10),
      OutlinedButton(
        onPressed: widget.busy ? null : () => widget.onLink(ctl.text),
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: _line),
          minimumSize: const Size.fromHeight(48),
        ),
        child: widget.busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Text('Добавить', style: TextStyle(color: _fg)),
      ),
      if (widget.message != null) ...[
        const SizedBox(height: 14),
        Text(
          widget.message!,
          textAlign: TextAlign.center,
          style: const TextStyle(color: _red),
        ),
      ],
    ],
  );
}
