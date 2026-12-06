import 'dart:convert';

typedef Category = ({String id, String name, int color});
typedef Entry = ({String day, int start, int end, String category});

String dayKey(DateTime d) => d.toIso8601String().substring(0, 10);
String clock(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

class Journal {
  Journal(this.categories, this.entries);
  final List<Category> categories;
  final List<Entry> entries;

  factory Journal.empty() => Journal([
    (id: 'sleep', name: '睡眠', color: 0xff6284b6),
    (id: 'work', name: '工作', color: 0xffe38a5e),
    (id: 'study', name: '学习', color: 0xffd5ad41),
    (id: 'meal', name: '用餐', color: 0xff4faaa1),
    (id: 'exercise', name: '运动', color: 0xffcf748a),
    (id: 'rest', name: '休息', color: 0xff9385bb),
    (id: 'other', name: '其他', color: 0xff84989e),
  ], []);

  List<Entry> onDay(String day) =>
      entries.where((e) => e.day == day).toList()
        ..sort((a, b) => a.start.compareTo(b.start));

  Journal deleteCategory(String id, {String? moveTo}) {
    if (moveTo != null &&
        (moveTo == id || !categories.any((c) => c.id == moveTo))) {
      throw ArgumentError.value(moveTo, 'moveTo', '无效的目标分类');
    }
    if (moveTo == null && entries.any((entry) => entry.category == id)) {
      throw StateError('请先为已有记录选择归属分类');
    }
    return Journal(
      [
        for (final category in categories)
          if (category.id != id) category,
      ],
      [
        for (final entry in entries)
          if (entry.category == id && moveTo != null)
            (
              day: entry.day,
              start: entry.start,
              end: entry.end,
              category: moveTo,
            )
          else
            entry,
      ],
    );
  }

  String encode() => jsonEncode({
    'schemaVersion': 1,
    'categories': [
      for (final c in categories)
        {'id': c.id, 'name': c.name, 'color': c.color},
    ],
    'entries': [
      for (final e in entries)
        {'day': e.day, 'start': e.start, 'end': e.end, 'category': e.category},
    ],
  });

  static Journal decode(String source) {
    final data = jsonDecode(source);
    if (data case {
      'schemaVersion': 1,
      'categories': List cats,
      'entries': List rows,
    }) {
      final categories = <Category>[];
      final ids = <String>{};
      for (final item in cats) {
        if (item case {'id': String id, 'name': String name, 'color': int color}
            when id.isNotEmpty &&
                name.trim().isNotEmpty &&
                color >= 0xff000000 &&
                color <= 0xffffffff &&
                ids.add(id)) {
          categories.add((id: id, name: name, color: color));
        } else {
          throw const FormatException('分类数据无效');
        }
      }
      final entries = <Entry>[];
      for (final row in rows) {
        if (row
            case {
              'day': String day,
              'start': int start,
              'end': int end,
              'category': String category,
            }
            when start >= 0 &&
                start < end &&
                end <= 1440 &&
                ids.contains(category) &&
                DateTime.tryParse(day) != null &&
                dayKey(DateTime.parse(day)) == day) {
          entries.add((day: day, start: start, end: end, category: category));
        } else {
          throw const FormatException('时间记录无效');
        }
      }
      entries.sort(
        (a, b) => a.day == b.day
            ? a.start.compareTo(b.start)
            : a.day.compareTo(b.day),
      );
      for (var i = 1; i < entries.length; i++) {
        if (entries[i].day == entries[i - 1].day &&
            entries[i].start < entries[i - 1].end) {
          throw const FormatException('记录的时间段重叠');
        }
      }
      return Journal(categories, entries);
    }
    throw const FormatException('无法识别备份版本');
  }
}
