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
    payload['schemaVersion'] = 3;
    expect(() => Journal.decode(jsonEncode(payload)), throwsFormatException);
  });

  test('读取旧备份，导出时保留归档状态与时长单位', () {
    final previous = Journal.decode('''
      {"schemaVersion":1,"categories":[{"id":"work","name":"工作","color":4293102174}],
      "entries":[{"day":"2026-12-06","start":0,"end":60,"category":"work"}]}
    ''');
    expect(previous.archivedCategoryIds, isEmpty);
    expect(previous.durationUnit, DurationUnit.minutes);
    final next = previous
        .archiveCategory('work')
        .copyWith(durationUnit: DurationUnit.hoursAndMinutes);
    final restored = Journal.decode(next.encode());
    expect(restored.archivedCategoryIds, {'work'});
    expect(restored.activeCategories, isEmpty);
    expect(restored.entries, [first]);
    expect(restored.durationUnit.format(61), '1 小时 1 分钟');
  });

  test('跨日从上次结束时间续记，逐日拆分并拒绝重叠', () {
    const previous = (
      day: '2026-12-05',
      start: 1200,
      end: 1320,
      category: 'work',
    );
    final journal = Journal(categories, [previous]);
    final end = DateTime.utc(2026, 12, 7, 0, 30);
    final start = journal.recordingStart(end);
    expect(start, DateTime.utc(2026, 12, 5, 22));
    final next = journal.record(start, end, 'study');
    expect(next.onDay('2026-12-05').last.start, 1320);
    expect(next.onDay('2026-12-05').last.end, 1440);
    expect(next.onDay('2026-12-06').single.end, 1440);
    expect(next.onDay('2026-12-07').single.end, 30);
    expect(Journal.decode(next.encode()).entries, next.entries);
    expect(() => next.record(start, end, 'work'), throwsFormatException);
    expect(() => next.record(end, end, 'work'), throwsFormatException);
    final midnight = DateTime.utc(2026, 12, 6);
    expect(
      journal.record(start, midnight, 'study').onDay('2026-12-06'),
      isEmpty,
    );
    expect(journal.recordingStart(midnight), start);
  });
}
