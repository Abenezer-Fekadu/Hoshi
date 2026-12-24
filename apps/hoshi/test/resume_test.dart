import 'package:flutter_test/flutter_test.dart';
import 'package:hoshi/core/database/database.dart';
import 'package:hoshi/core/sources/open_unit.dart';

void main() {
  int resume(int position, {bool completed = false}) => resumePosition(
    UnitProgress(
      sourceId: '',
      entryId: '',
      unitId: '',
      unitTitle: '',
      position: position,
      total: 100,
      completed: completed,
      updatedAt: DateTime(2026),
    ),
  );

  test('unfinished units resume where they stopped', () {
    expect(resume(40), 40);
    expect(resume(95), 95);
  });

  test('finished units start over, unless reopened in the middle', () {
    expect(resume(99, completed: true), 0);
    expect(resume(100, completed: true), 0);
    expect(resume(40, completed: true), 40);
  });
}
