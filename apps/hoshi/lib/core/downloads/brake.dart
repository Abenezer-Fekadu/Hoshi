/// Keeps everything that passes through it, together, under a speed.
class Brake {
  Brake({this.now = DateTime.now, this.wait = Future.delayed});

  final DateTime Function() now;
  final Future<void> Function(Duration time) wait;

  /// When what has passed so far would be through at that speed.
  DateTime? _free;

  /// Takes as long as [bytes] may take. [speed] is in bytes a second, 0 for as
  /// fast as they come.
  Future<void> pass(int bytes, double speed) async {
    if (speed <= 0) {
      _free = null;
      return;
    }
    final at = now();
    final before = _free;
    final start = before == null || before.isBefore(at) ? at : before;
    final free = start.add(
      Duration(microseconds: (bytes / speed * 1000000).round()),
    );
    _free = free;
    await wait(free.difference(at));
  }
}
