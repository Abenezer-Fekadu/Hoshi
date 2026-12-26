import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../preferences/settings.dart' show NameLookup;
import 'offline.dart';

/// A client for the app's own requests, which finds sites as the person set
/// it under "DNS over HTTPS".
http.Client newClient() => OfflineGuard(
  IOClient(HttpClient()..connectionFactory = SiteNames.instance.connect),
);

/// Looks up the addresses of sites, if wanted over HTTPS instead of asking
/// the provider, which some use to block sites.
class SiteNames {
  SiteNames({
    this.lookup = InternetAddress.lookup,
    Future<String> Function(Uri url)? ask,
  }) : _ask = ask ?? _askOverHttps;

  static final instance = SiteNames();

  static const _patience = Duration(seconds: 6);

  /// Known by number, so that finding them needs no other server. Their
  /// certificates are for these numbers.
  static final _servers = {
    NameLookup.cloudflare: Uri.parse('https://1.1.1.1/dns-query'),
    NameLookup.google: Uri.parse('https://8.8.8.8/resolve'),
    NameLookup.quad9: Uri.parse('https://9.9.9.9:5053/dns-query'),
  };

  final Future<List<InternetAddress>> Function(String host) lookup;
  final Future<String> Function(Uri url) _ask;

  NameLookup get mode => _mode;
  NameLookup _mode = NameLookup.off;
  set mode(NameLookup mode) {
    _mode = mode;
    _known.clear();
  }

  final _known =
      <String, ({List<InternetAddress> addresses, DateTime until})>{};

  /// Where [host] is, or null when the system should find out as usual.
  Future<List<InternetAddress>?> find(String host) async {
    if (_mode == NameLookup.off || isNearby(host)) return null;
    if (_known[host] case final known?
        when known.until.isAfter(DateTime.now())) {
      return known.addresses;
    }
    if (_mode == NameLookup.automatic) {
      try {
        final found = await lookup(host);
        if (found.any((address) => !_isRefusal(address))) return null;
      } on SocketException {
        // Blocked, or there is no connection. The others will tell.
      }
    }
    for (final server in switch (_mode) {
      NameLookup.automatic => [NameLookup.cloudflare, NameLookup.google],
      final chosen => [chosen],
    }) {
      try {
        final (addresses, seconds) = await _from(_servers[server]!, host);
        if (addresses.isEmpty) continue;
        _known[host] = (
          addresses: addresses,
          until: DateTime.now().add(Duration(seconds: seconds)),
        );
        return addresses;
      } on Exception catch (error) {
        debugPrint('${server.label} did not say where $host is: $error');
      }
    }
    return null;
  }

  Future<(List<InternetAddress>, int)> _from(Uri server, String host) async {
    for (final (type, number) in const [('A', 1), ('AAAA', 28)]) {
      final answer = jsonDecode(
        await _ask(
          server.replace(queryParameters: {'name': host, 'type': type}),
        ).timeout(_patience),
      );
      final records = [
        for (final record in (answer as Map)['Answer'] as List? ?? const [])
          if (record case {'type': final type, 'data': final String data}
              when type == number)
            (
              InternetAddress.tryParse(data),
              (record['TTL'] as num?)?.toInt() ?? 60,
            ),
      ];
      final addresses = [for (final (address, _) in records) ?address];
      if (addresses.isEmpty) continue;
      final seconds = records.first.$2.clamp(60, 3600);
      return (addresses, seconds);
    }
    return (const <InternetAddress>[], 0);
  }

  static Future<String> _askOverHttps(Uri url) async {
    final client = HttpClient()..connectionTimeout = _patience;
    try {
      final request = await client.getUrl(url);
      request.headers.set('accept', 'application/dns-json');
      final response = await request.close();
      final text = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200) {
        throw HttpException('Status ${response.statusCode}', uri: url);
      }
      return text;
    } finally {
      client.close(force: true);
    }
  }

  /// For [HttpClient.connectionFactory].
  Future<ConnectionTask<Socket>> connect(
    Uri url,
    String? proxyHost,
    int? proxyPort,
  ) async {
    // Behind a proxy, that is what looks for the site.
    if (proxyHost != null) return Socket.startConnect(proxyHost, proxyPort!);
    final addresses = await find(url.host);
    if (addresses == null) {
      return url.isScheme('https')
          ? SecureSocket.startConnect(url.host, url.port)
          : Socket.startConnect(url.host, url.port);
    }
    return _connectTo(addresses, url);
  }

  Future<ConnectionTask<Socket>> _connectTo(
    List<InternetAddress> addresses,
    Uri url,
  ) async {
    ConnectionTask<Socket>? current;
    Future<Socket> open() async {
      for (final (index, address) in addresses.indexed) {
        try {
          final task = current = await Socket.startConnect(address, url.port);
          final socket = await task.socket.timeout(const Duration(seconds: 10));
          // The certificate still has to be the one of the site.
          return url.isScheme('https')
              ? await SecureSocket.secure(socket, host: url.host)
              : socket;
        } on Exception catch (error) {
          if (error is TimeoutException) current?.cancel();
          if (index == addresses.length - 1) rethrow;
        }
      }
      throw StateError('No address');
    }

    return ConnectionTask.fromSocket(open(), () => current?.cancel());
  }

  /// What a provider answers for a site it blocks.
  static bool _isRefusal(InternetAddress address) =>
      address.isLoopback ||
      address.address == '0.0.0.0' ||
      address.address == '::';
}

/// Whether only this network knows [host], such as the computer in the next
/// room.
bool isNearby(String host) =>
    InternetAddress.tryParse(host) != null ||
    !host.contains('.') ||
    host.endsWith('.local') ||
    host.endsWith('.lan') ||
    host.endsWith('.home.arpa');
