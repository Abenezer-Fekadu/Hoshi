import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/features/details/next_unit.dart';
import 'package:source_api/source_api.dart';

final _units = [
  for (var i = 1; i <= 4; i++)
    MediaUnit(id: 'u$i', title: 'Episode $i', number: i.toDouble()),
];

Map<String, UnitProgress> _seen(Map<int, bool> finished) => {
  for (final (order, MapEntry(:key, :value)) in finished.entries.indexed)
    'u$key': UnitProgress(
      sourceId: 's',
      entryId: 'e',
      unitId: 'u$key',
      unitTitle: '',
      position: 1,
      total: 9,
      completed: value,
      updatedAt: DateTime(2026, 1, 1 + order),
    ),
};

void main() {
  String? label(Map<int, bool> finished, {int tracked = 0}) => nextUnit(
    MediaType.anime,
    _units,
    _seen(finished),
    tracked: (units: tracked, volumes: 0),
  )?.label;

  test('from this device', () {
    expect(label({}), 'Start watching');
    expect(label({1: true}), 'Next: Episode 2');
    expect(label({1: true, 2: false}), 'Continue');
    expect(label({2: false, 1: true}), 'Continue: Episode 2');
    expect(label({1: true, 2: true, 3: true, 4: true}), 'Start again');
  });

  test('from the list when that is further along', () {
    expect(label({}, tracked: 2), 'Next: Episode 3');
    expect(label({1: false}, tracked: 2), 'Next: Episode 3');
    expect(label({3: true}, tracked: 1), 'Next: Episode 4');
    expect(label({}, tracked: 4), 'Start again');
  });

  test('nothing to open', () {
    expect(nextUnit(MediaType.manga, const [], const {}), isNull);
  });
}
