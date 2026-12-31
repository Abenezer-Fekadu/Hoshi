import 'dart:io';

import 'package:server_kit/catalog.dart';
import 'package:server_kit/server.dart';

/// Writes the `catalog.json` of a folder with manga and videos, for the
/// extension "My server". See docs/your-own-server.md.
///
/// Usage: `dart run server_kit:catalog <folder> [--serve]`
Future<void> main(List<String> args) async {
  final folders = args.where((arg) => !arg.startsWith('--')).toList();
  final options = args.where((arg) => arg.startsWith('--')).toSet();
  if (folders.length != 1 || options.difference({'--serve'}).isNotEmpty) {
    stderr.writeln('Usage: dart run server_kit:catalog <folder> [--serve]');
    exit(64);
  }
  final root = Directory(folders.single).absolute;
  if (!root.existsSync()) {
    stderr.writeln('There is no folder ${root.path}');
    exit(66);
  }

  final (:titles, :problems) = writeCatalog(root);
  for (final title in titles) {
    final many = (title['units']! as List).length;
    final word = title['type'] == 'manga' ? 'chapter' : 'episode';
    stdout.writeln('✓ ${title['title']}: $many $word${many == 1 ? '' : 's'}');
  }
  for (final problem in problems) {
    stdout.writeln('! $problem');
  }
  stdout.writeln('\nWrote ${root.path}${Platform.pathSeparator}$catalogName');
  if (!options.contains('--serve')) return;

  final HttpServer server;
  try {
    server = await serve(root);
  } on SocketException catch (error) {
    stderr.writeln('Cannot start the server: ${error.message}');
    exit(69);
  }
  stdout.writeln(
    '\nEverybody in your network can open these files until you press Ctrl+C.'
    '\nEnter one of these addresses in the settings of "My server":',
  );
  final networks = await NetworkInterface.list(type: InternetAddressType.IPv4);
  for (final address in networks.expand((network) => network.addresses)) {
    stdout.writeln('  http://${address.address}:${server.port}');
  }
  stdout.writeln('  http://localhost:${server.port} (only on this computer)');
}
