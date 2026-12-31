import 'dart:io';

const _types = {
  'json': 'application/json; charset=utf-8',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
  'gif': 'image/gif',
  'mp4': 'video/mp4',
  'm4v': 'video/mp4',
  'mkv': 'video/x-matroska',
  'webm': 'video/webm',
  'srt': 'application/x-subrip; charset=utf-8',
  'vtt': 'text/vtt; charset=utf-8',
};

/// Offers the files in [root] to every device in the same network. Meant for
/// trying things out: it has no password.
Future<HttpServer> serve(
  Directory root, {
  int port = 8090,
  Object? address,
}) async {
  final server = await HttpServer.bind(
    address ?? InternetAddress.anyIPv4,
    port,
  );
  final home = root.resolveSymbolicLinksSync();
  server.listen((request) async {
    try {
      await _answer(request, home);
    } on Object {
      // The device went away, or the file did.
      try {
        await request.response.close();
      } on Object {
        // Nothing left to tell.
      }
    }
  });
  return server;
}

Future<void> _answer(HttpRequest request, String home) async {
  final response = request.response;
  final file = _find(request.uri, home);
  if (file == null || !const {'GET', 'HEAD'}.contains(request.method)) {
    response.statusCode = file == null
        ? HttpStatus.notFound
        : HttpStatus.methodNotAllowed;
    return response.close();
  }
  final length = file.lengthSync();
  var start = 0, end = length;
  // Players ask for a part of the video to jump to it.
  final range = RegExp(
    r'^bytes=(\d*)-(\d*)$',
  ).firstMatch(request.headers.value('range') ?? '');
  if (range != null && range[0] != 'bytes=-') {
    final from = int.tryParse(range[1]!), to = int.tryParse(range[2]!);
    start = from ?? (length - to!).clamp(0, length);
    if (from != null && to != null && to < length) end = to + 1;
    if (start >= end) {
      response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
      response.headers.set('content-range', 'bytes */$length');
      return response.close();
    }
    response.statusCode = HttpStatus.partialContent;
    response.headers.set('content-range', 'bytes $start-${end - 1}/$length');
  }
  response.headers
    ..set('content-type', _types[file.path.split('.').last.toLowerCase()]!)
    ..set('accept-ranges', 'bytes')
    ..contentLength = end - start;
  if (request.method == 'GET') {
    await response.addStream(file.openRead(start, end));
  }
  await response.close();
}

/// The file that [address] means, if it is one to be shown.
File? _find(Uri address, String home) {
  final List<String> parts;
  try {
    parts = address.pathSegments;
  } on FormatException {
    return null;
  }
  if (parts.isEmpty ||
      parts.any(
        (part) => part.startsWith('.') || part.contains(RegExp(r'[/\\]')),
      ) ||
      !_types.containsKey(parts.last.split('.').last.toLowerCase())) {
    return null;
  }
  final file = File([home, ...parts].join(Platform.pathSeparator));
  if (!file.existsSync()) return null;
  // A link must not lead out of the folder.
  final real = file.resolveSymbolicLinksSync();
  return real.startsWith('$home${Platform.pathSeparator}') ? file : null;
}
