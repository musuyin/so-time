import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:so_time/data/journal.dart';

void main() {
  final categories = Journal.empty().categories;
  const first = (day: '2026-12-06', start: 0, end: 60, category: 'work');
  test('备份往返保留分类和相邻时段，包括日末边界', () {
    const second = (day: '2026-12-06', start: 60, end: 1440, category: 'study');
    final journal = Journal(categories, [first, second]);
    final restored = Journal.decode(journal.encode());
    expect(restored.categories, categories);
    expect(restored.entries, [first, second]);
  });
  test('导入拒绝重叠、非法日期、越界分钟和未知分类', () {
    for (final row in [
      (day: first.day, start: 59, end: 61, category: 'work'),
      (day: '2026-02-31', start: 0, end: 10, category: 'work'),
      (day: first.day, start: 60, end: 1441, category: 'work'),
      (day: first.day, start: 60, end: 61, category: 'missing'),
    ]) {
      expect(
        () => Journal.decode(Journal(categories, [first, row]).encode()),
        throwsFormatException,
      );
    }
  });
  test('拒绝未知备份版本', () {
    final payload = jsonDecode(Journal.empty().encode());
    payload['schemaVersion'] = 2;
    expect(() => Journal.decode(jsonEncode(payload)), throwsFormatException);
  });
}
