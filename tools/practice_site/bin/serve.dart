import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:practice_site/practice_site.dart';

/// Usage: dart run practice_site:serve [port]
Future<void> main(List<String> args) async {
  final port = args.isEmpty ? 8080 : int.parse(args.first);
  final root = _workspaceRoot();
  await servePracticeSite(
    contentDir: p.join(root, 'tools', 'practice_site', 'content'),
    extensionsDir: p.join(root, 'extensions'),
    // Every interface, so that phones and emulators can reach it.
    address: InternetAddress.anyIPv4,
    port: port,
  );
  stdout.writeln('''
Practice site         http://localhost:$port
Extension repository  http://localhost:$port/extensions/index.json
AniList stand-in      http://localhost:$port/anilist
MyAnimeList stand-in  http://localhost:$port/myanimelist

For an Android phone or emulator, run this so localhost works there too:
  adb reverse tcp:$port tcp:$port
Press Ctrl+C to stop.''');
}

String _workspaceRoot() {
  var dir = Directory.current.absolute;
  while (!Directory(p.join(dir.path, 'extensions')).existsSync() ||
      !Directory(p.join(dir.path, 'packages')).existsSync()) {
    if (dir.parent.path == dir.path) {
      stderr.writeln('Run this from inside the hoshi folder.');
      exit(1);
    }
    dir = dir.parent;
  }
  return dir.path;
}
