import 'package:flutter_test/flutter_test.dart';
import 'package:source_api/source_api.dart';

void main() {
  test('reads dates the way sites write them', () {
    final now = DateTime(2026, 3, 31, 12);
    DateTime? read(Object? value) => readDate(value, now: now);
    final day = DateTime(2026, 4, 30);
    for (final text in [
      '2026-04-30',
      'Apr 30, 2026',
      'Apr 30,2026',
      'April 30th, 2026 08:12',
      '30 April 2026',
      '30-Apr-2026',
      '30/04/2026',
      '04/30/2026',
      '30.04.2026',
    ]) {
      expect(read(text), day, reason: text);
    }
    expect(read('02.01.2026'), DateTime(2026, 1, 2));
    expect(read('3 days ago'), DateTime(2026, 3, 28, 12));
    expect(read('an hour ago'), DateTime(2026, 3, 31, 11));
    expect(read('1 month ago'), DateTime(2026, 2, 28));
    expect(read('Yesterday 10:20'), DateTime(2026, 3, 30, 12));
    final moment = DateTime.fromMillisecondsSinceEpoch(1777500000000);
    expect(read(1777500000), moment);
    expect(read('1777500000000'), moment);
    for (final nothing in [
      null, '', 'soon', '20', '04/05/2026', '31 Feb 2026', 'Foo 3, 2026', 5, //
    ]) {
      expect(read(nothing), isNull, reason: '$nothing');
    }
  });
}
