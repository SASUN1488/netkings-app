import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

const appVersion = '0.4.0';

/// One country the user can pick: a urltest group over all entries x protocols of that exit.
class Country {
  final String id, tag, flag, name;
  Country(this.id, this.tag, this.flag, this.name);
}

/// The app variant of the vpnctl subscription (User-Agent "NetKings/..."): ready sing-box outbounds + metadata.
class Subscription {
  final String url;
  final Map<String, dynamic> raw;
  Subscription(this.url, this.raw);

  String get brand => raw['brand'] as String? ?? 'NetKings VPN';
  String get bot => raw['bot'] as String? ?? '';
  String? get notice => raw['notice'] as String?;
  bool get active => raw['active'] == true;
  DateTime? get expires =>
      raw['expires'] == null ? null : DateTime.fromMillisecondsSinceEpoch((raw['expires'] as int) * 1000);
  /// Over, or in its last 3 days: the home screen brings the renewal card up.
  bool get ending => !active || notice != null || (expires?.difference(DateTime.now()).inDays ?? 3) < 3;
  /// Paid meanwhile: the end moved by at least half a day (not a corrected minute), or there is none any more.
  bool renewedSince(Subscription before) {
    final a = before.expires, b = expires;
    return url == before.url && active && a != null && (b == null || b.difference(a) > const Duration(hours: 12));
  }

  List<dynamic> get outbounds => raw['outbounds'] as List<dynamic>? ?? [];
  List<Country> get countries => [
    for (final c in raw['countries'] as List<dynamic>? ?? [])
      Country(c['id'], c['tag'], c['flag'] ?? '', c['name'] ?? c['id']),
  ];
}

/// Subscription URL / cached body / device id kept in the app's private files.
class Store {
  static Future<File> _file(String name) async => File('${(await getApplicationSupportDirectory()).path}/$name');

  static Future<String?> read(String name) async {
    final f = await _file(name);
    return await f.exists() ? await f.readAsString() : null;
  }

  static int _writes = 0;
  static final _newest = <String, int>{};

  /// In one step (a finished copy renamed over the old file): an app killed half-way keeps the old settings
  /// instead of a broken file.
  static Future<void> write(String name, String text) async {
    final n = _newest[name] = _writes++;
    final f = await _file(name);
    final done = await File('${f.path}.new$n').writeAsString(text);
    _newest[name] == n ? await done.rename(f.path) : await done.delete(); // of two quick writes the last one counts
  }

  static Future<void> delete(String name) async {
    final f = await _file(name);
    if (await f.exists()) await f.delete();
  }

  /// Stable per-install id sent as x-hwid: the backend counts devices (limit 3) by it.
  static Future<String> deviceId() async {
    final have = await read('hwid');
    if (have != null && have.isNotEmpty) return have;
    final r = Random.secure();
    final id = List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    await write('hwid', id);
    return id;
  }

  /// Password of the core's local API, one for all starts of the app: the VPN keeps running when the app is
  /// swiped away, and a new password would lock the reopened app out of it (every server looked dead).
  static Future<String> coreSecret() async {
    final have = await read('core_secret');
    if (have != null && have.isNotEmpty) return have;
    // the first start after an update from <= 0.3.1 with an always-on VPN: the running core has its own one
    final running = RegExp(r'"secret":"(\w+)"').firstMatch(await read(coreConfig) ?? '')?.group(1);
    final r = Random.secure();
    final secret = running ?? List.generate(24, (_) => r.nextInt(36).toRadixString(36)).join();
    await write('core_secret', secret);
    return secret;
  }

  /// The bundled list of Russian IPs as a file for the core. Written only when it changed and in one step (a running
  /// core reads it too); '' when it cannot be written: then .ru sites go through the VPN as well.
  static Future<String> ruIps() async {
    final list = Uint8List.sublistView(await rootBundle.load('assets/geoip-ru.srs'));
    final f = await _file('geoip-ru.srs');
    try {
      if (!await f.exists() || !listEquals(await f.readAsBytes(), list)) {
        await (await File('${f.path}.new').writeAsBytes(list, flush: true)).rename(f.path);
      }
      return f.path;
    } on FileSystemException {
      return '';
    }
  }

  /// Android: the config NkVpnService starts with when nobody hands it one (Quick Settings tile, always-on VPN).
  static const coreConfig = 'active-config.json';
}

/// `netkings://import/<url>` (url may be percent-encoded) or a plain https subscription link.
String? parseSubscriptionLink(String text) {
  var s = text.trim();
  if (s.startsWith('netkings://')) {
    s = s.replaceFirst(RegExp(r'^netkings://(import|add)/'), '');
    s = Uri.decodeComponent(s);
  }
  final u = Uri.tryParse(s);
  if (u == null || u.scheme != 'https' || !u.path.contains('/sub/')) return null;
  return s;
}

const _channel = MethodChannel('netkings/vpn');

Future<Subscription> fetchSubscription(String url) async {
  final hwid = await Store.deviceId();
  var model = Platform.localHostname, os = Platform.operatingSystem;
  if (Platform.isAndroid) {
    final d = await _channel.invokeMapMethod<String, String>('device');
    model = d?['model'] ?? model;
    os = d?['os'] ?? os;
  }
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.getUrl(Uri.parse(url));
    req.headers
      ..set(HttpHeaders.userAgentHeader, 'NetKings/$appVersion (${Platform.operatingSystem})')
      ..set('x-hwid', hwid)
      ..set('x-device-os', os)
      ..set('x-device-model', model);
    final resp = await req.close().timeout(const Duration(seconds: 20));
    final body = await resp.transform(utf8.decoder).join();
    if (resp.statusCode == 404) throw const SubscriptionError('Подписка не найдена — проверь ссылку в боте');
    if (resp.statusCode != 200) throw SubscriptionError('Сервер ответил ${resp.statusCode}');
    final Map<String, dynamic> raw;
    try {
      raw = jsonDecode(body) as Map<String, dynamic>;
    } on FormatException {
      throw const SubscriptionError('Неверный ответ сервера');
    }
    await Store.write('sub_url', url);
    await Store.write('sub.json', body);
    return Subscription(url, raw);
  } finally {
    client.close(force: true);
  }
}

Future<Subscription?> cachedSubscription() async {
  final url = await Store.read('sub_url'), body = await Store.read('sub.json');
  if (url == null || body == null) return null;
  try {
    return Subscription(url, jsonDecode(body) as Map<String, dynamic>);
  } on FormatException {
    return null;
  }
}

class SubscriptionError implements Exception {
  final String message;
  const SubscriptionError(this.message);
  @override
  String toString() => message;
}
