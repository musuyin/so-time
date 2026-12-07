import 'dart:convert';

typedef Category = ({String id, String name, int color});
typedef Entry = ({String day, int start, int end, String category});

enum DurationUnit {
  minutes('分钟'),
  hoursAndMinutes('小时 + 分钟');

  const DurationUnit(this.label);
  final String label;

  String format(int minutes) => switch (this) {
    DurationUnit.hoursAndMinutes when minutes >= 60 =>
      '${minutes ~/ 60} 小时 ${minutes % 60} 分钟',
    _ => '$minutes 分钟',
  };
}

String dayKey(DateTime d) => d.toIso8601String().substring(0, 10);
String clock(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

class Journal {
  Journal(
    this.categories,
    this.entries, {
    this.archivedCategoryIds = const {},
    this.durationUnit = DurationUnit.minutes,
  });
  final List<Category> categories;
  final List<Entry> entries;
  final Set<String> archivedCategoryIds;
  final DurationUnit durationUnit;

  Iterable<Category> get activeCategories =>
      categories.where((c) => !archivedCategoryIds.contains(c.id));

  Journal copyWith({
    List<Category>? categories,
    List<Entry>? entries,
    Set<String>? archivedCategoryIds,
    DurationUnit? durationUnit,
  }) => Journal(
    categories ?? this.categories,
    entries ?? this.entries,
    archivedCategoryIds: archivedCategoryIds ?? this.archivedCategoryIds,
    durationUnit: durationUnit ?? this.durationUnit,
  );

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

  Journal archiveCategory(String id) =>
      copyWith(archivedCategoryIds: {...archivedCategoryIds, id});

  Journal restoreCategory(String id) =>
      copyWith(archivedCategoryIds: {...archivedCategoryIds}..remove(id));

  Journal deleteCategory(String id) => copyWith(
    categories: categories.where((c) => c.id != id).toList(),
    entries: entries.where((e) => e.category != id).toList(),
    archivedCategoryIds: {...archivedCategoryIds}..remove(id),
  );

  // UTC represents local calendar fields without daylight-saving adjustments.
  static DateTime _date(String day, int minute) {
    final date = DateTime.parse('${day}T00:00:00Z');
    return date.add(Duration(minutes: minute));
  }

  DateTime recordingStart(DateTime end, {DateTime? fallbackDay}) {
    DateTime? latest;
    for (final entry in entries) {
      final candidate = _date(entry.day, entry.end);
      if (!candidate.isAfter(end) &&
          (latest == null || candidate.isAfter(latest))) {
        latest = candidate;
      }
    }
    final day = fallbackDay ?? end;
    final midnight = DateTime.utc(day.year, day.month, day.day);
    final fallback = end.subtract(const Duration(minutes: 30));
    return latest ?? (fallback.isBefore(midnight) ? midnight : fallback);
  }

  Journal record(DateTime start, DateTime end, String category) {
    start = DateTime.utc(
      start.year,
      start.month,
      start.day,
      start.hour,
      start.minute,
    );
    end = DateTime.utc(end.year, end.month, end.day, end.hour, end.minute);
    if (!end.isAfter(start)) {
      throw const FormatException('结束时间须晚于开始时间');
    }
    if (!activeCategories.any((c) => c.id == category)) {
      throw const FormatException('请选择可用分类');
    }
    final firstDay = dayKey(start);
    final lastDay = dayKey(end);
    final startMinute = start.hour * 60 + start.minute;
    final endMinute = end.hour * 60 + end.minute;
    final overlaps = entries.any(
      (entry) =>
          (entry.day.compareTo(firstDay) > 0 ||
              (entry.day == firstDay && entry.end > startMinute)) &&
          (entry.day.compareTo(lastDay) < 0 ||
              (entry.day == lastDay && entry.start < endMinute)),
    );
    if (overlaps) throw const FormatException('与已有时段重叠');

    final added = <Entry>[];
    var day = DateTime.utc(start.year, start.month, start.day);
    while (day.isBefore(end)) {
      final key = dayKey(day);
      added.add((
        day: key,
        start: key == firstDay ? startMinute : 0,
        end: key == lastDay ? endMinute : 1440,
        category: category,
      ));
      day = day.add(const Duration(days: 1));
    }
    return copyWith(entries: [...entries, ...added]);
  }

  String encode() => jsonEncode({
    'schemaVersion': 2,
    'durationUnit': durationUnit.name,
    'categories': [
      for (final c in categories)
        {
          'id': c.id,
          'name': c.name,
          'color': c.color,
          'archived': archivedCategoryIds.contains(c.id),
        },
    ],
    'entries': [
      for (final e in entries)
        {'day': e.day, 'start': e.start, 'end': e.end, 'category': e.category},
    ],
  });

  static Journal decode(String source) {
    final data = jsonDecode(source);
    if (data case {
      'schemaVersion': int version && (1 || 2),
      'categories': List cats,
      'entries': List rows,
    }) {
      final categories = <Category>[];
      final ids = <String>{};
      final archived = <String>{};
      final unit = switch (data['durationUnit']) {
        'minutes' => DurationUnit.minutes,
        'hoursAndMinutes' => DurationUnit.hoursAndMinutes,
        _ when version == 1 => DurationUnit.minutes,
        _ => throw const FormatException('时长显示单位无效'),
      };
      for (final item in cats) {
        if (item case {'id': String id, 'name': String name, 'color': int color}
            when id.isNotEmpty &&
                name.trim().isNotEmpty &&
                color >= 0xff000000 &&
                color <= 0xffffffff &&
                ids.add(id)) {
          categories.add((id: id, name: name, color: color));
          if (version == 2) {
            if (item case {'archived': bool value}) {
              if (value) archived.add(id);
            } else {
              throw const FormatException('分类归档状态无效');
            }
          }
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
      return Journal(
        categories,
        entries,
        archivedCategoryIds: archived,
        durationUnit: unit,
      );
    }
    throw const FormatException('无法识别备份版本');
  }
}
