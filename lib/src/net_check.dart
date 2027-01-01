import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'ping.dart';
import 'vpn.dart';

/// Why nothing works, in words; null = the way to our servers is open. [entries]: the servers the phone connects
/// to; they are asked around the tunnel, so this works with the VPN on as well.
Future<String?> netProblem(List<(String, int)> entries, {required bool vpnOn}) async {
  final answers = await Future.wait([for (final (host, port) in entries) tcpPing(host, port)]);
  if (answers.any((ms) => ms != null)) return null;
  return switch (await Vpn.network()) {
    'none' => 'Нет сети. Дело не в VPN: включи Wi-Fi или мобильный интернет.',
    'dead' => 'Сеть есть, но интернет через неё не идёт. Дело не в VPN: проверь Wi-Fi или баланс.',
    'ok' => 'Интернет работает, а наши серверы не отвечают. Попробуй другую сеть или напиши в поддержку.',
    // computers: with the VPN on there is nobody to ask past the tunnel
    _ when vpnOn || await tcpPing('77.88.8.8', 53) == null =>
      'Серверы не отвечают. Похоже, пропал интернет: проверь Wi-Fi или кабель.',
    _ => 'Интернет работает, а наши серверы не отвечают. Попробуй другую сеть или напиши в поддержку.',
  };
}

/// What a site sees of this device: its address and the country of that address (lower case, "fi").
typedef Seen = ({String ip, String country});

/// Asked the way every app asks (through the VPN when it is on). Cloudflare's own service page: no key, no account.
Future<Seen?> whatSitesSee() async {
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final r = await (await c.getUrl(Uri.parse('https://www.cloudflare.com/cdn-cgi/trace'))).close();
    return parseTrace(await r.transform(utf8.decoder).join().timeout(const Duration(seconds: 8)));
  } catch (_) {
    return null;
  } finally {
    c.close(force: true);
  }
}

Seen? parseTrace(String text) {
  final m = {
    for (final l in const LineSplitter().convert(text))
      if (l.contains('=')) l.substring(0, l.indexOf('=')): l.substring(l.indexOf('=') + 1),
  };
  final ip = m['ip'], loc = m['loc'];
  return ip == null || loc == null ? null : (ip: ip, country: loc.toLowerCase());
}
