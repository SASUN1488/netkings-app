import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'desktop_core.dart';

enum VpnState { stopped, starting, started, stopping }

/// The VPN: on Android NkVpnService with libbox inside (method / event channels), on Linux / Windows the
/// bundled sing-box process (DesktopCore).
class Vpn extends ChangeNotifier {
  static const _method = MethodChannel('netkings/vpn');
  static const _events = EventChannel('netkings/vpn/status');
  final DesktopCore? _desktop = Platform.isAndroid ? null : DesktopCore();

  VpnState state = VpnState.stopped;
  String? error;
  DateTime? since; // connected since (Android: the service knows it even when the app was closed meanwhile)
  StreamSubscription? _sub;

  Vpn() {
    final Stream<dynamic> events = _desktop?.events ?? _events.receiveBroadcastStream();
    _sub = events.listen((e) {
      final m = Map<String, dynamic>.from(e as Map);
      state = VpnState.values.firstWhere((s) => s.name == m['status'], orElse: () => VpnState.stopped);
      final ms = m['since'] as int?;
      since = state != VpnState.started
          ? null
          : (ms != null ? DateTime.fromMillisecondsSinceEpoch(ms) : since ?? DateTime.now());
      error = m['error'] as String?;
      notifyListeners();
    });
  }

  /// false when the user declined the system VPN dialog (Android) / the admin password prompt (Linux).
  Future<bool> start(String config) async {
    error = null;
    final d = _desktop;
    if (d != null) return d.start(config);
    return await _method.invokeMethod<bool>('start', {'config': config}) ?? false;
  }

  Future<void> stop() async {
    final d = _desktop;
    if (d != null) return d.stop();
    await _method.invokeMethod('stop');
  }

  static Future<String?> initialLink() async =>
      Platform.isAndroid ? _method.invokeMethod<String>('initialLink') : null;

  /// Android "always-on VPN" / "block connections without VPN" page
  static Future<void> openSystemSettings() async {
    if (Platform.isAndroid) await _method.invokeMethod('vpnSettings');
  }

  /// Android 13+: the system asks "add the NetKings tile?"; false = the user has to add it by hand.
  static Future<bool> addTile() async => await _method.invokeMethod<bool>('addTile') ?? false;

  /// Android: 'ok', 'dead' (connected, but the system sees no internet behind it) or 'none'; elsewhere null.
  static Future<String?> network() async => Platform.isAndroid ? _method.invokeMethod<String>('network') : null;

  /// Android: the installed apps that have an icon to open them: (package, name).
  static Future<List<(String, String)>> apps() async => [
    for (final e in (await _method.invokeMapMethod<String, String>('apps') ?? const {}).entries) (e.key, e.value),
  ];

  static Future<Uint8List?> appIcon(String id) => _method.invokeMethod<Uint8List>('appIcon', {'id': id});

  static void onLink(void Function(String) handler) {
    if (!Platform.isAndroid) return;
    _method.setMethodCallHandler((call) async {
      if (call.method == 'link') handler(call.arguments as String);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _desktop?.stop();
    super.dispose();
  }
}
