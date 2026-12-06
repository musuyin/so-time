import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/journal.dart';

class TodayPage extends StatefulWidget {
  const TodayPage(this.journal, this.save, {super.key});
  final Journal journal;
  final Future<void> Function(Journal) save;
  @override
  State<TodayPage> createState() => _TodayState();
}

class _TodayState extends State<TodayPage> {
  DateTime day = DateUtils.dateOnly(DateTime.now());
  bool bars = false;

  Future<void> record() async {
    final now = DateTime.now();
    final endDefault = DateUtils.isSameDay(day, now)
        ? now.hour * 60 + now.minute
        : 1440;
    var end = endDefault;
    var start = math.max(0, end - 30);
    var cat = widget.journal.categories.first.id;
    String? error;
    final result = await showDialog<Entry>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) {
          Future<void> choose(bool first) async {
            final value = first ? start : end % 1440;
            final t = await showTimePicker(
              context: context,
              initialTime: TimeOfDay(hour: value ~/ 60, minute: value % 60),
            );
            if (t == null || !context.mounted) return;
            final minute = t.hour * 60 + t.minute;
            refresh(() {
              if (first) {
                start = minute;
              } else {
                end = minute == 0 ? 1440 : minute;
              }
              error = null;
            });
          }

          return AlertDialog(
            title: const Text('记录时段'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: const Text('开始时间'),
                    trailing: Text(clock(start)),
                    onTap: () => choose(true),
                  ),
                  ListTile(
                    title: const Text('结束时间'),
                    trailing: Text(clock(end)),
                    onTap: () => choose(false),
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final c in widget.journal.categories)
                        ChoiceChip(
                          label: Text(c.name),
                          selected: cat == c.id,
                          onSelected: (_) => refresh(() => cat = c.id),
                        ),
                    ],
                  ),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () {
                  final rows = widget.journal.onDay(dayKey(day));
                  if (end <= start ||
                      rows.any((r) => r.start < end && r.end > start)) {
                    refresh(
                      () => error = end <= start ? '结束时间须晚于开始时间' : '与已有时段重叠',
                    );
                    return;
                  }
                  Navigator.pop(context, (
                    day: dayKey(day),
                    start: start,
                    end: end,
                    category: cat,
                  ));
                },
                child: const Text('保存'),
              ),
            ],
          );
        },
      ),
    );
    if (result != null && mounted) {
      await widget.save(
        Journal(widget.journal.categories, [...widget.journal.entries, result]),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.journal.onDay(dayKey(day));
    final cats = {for (final c in widget.journal.categories) c.id: c};
    final total = rows.fold(0, (n, r) => n + r.end - r.start);
    final amounts = <String, int>{};
    for (final row in rows) {
      amounts.update(
        row.category,
        (v) => v + row.end - row.start,
        ifAbsent: () => row.end - row.start,
      );
    }
    Widget bar(String name, int minutes, Color color) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(name)),
              Text('$minutes 分钟 · ${(minutes / 14.4).toStringAsFixed(1)}%'),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: minutes / 1440,
            color: color,
            minHeight: 8,
          ),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: '前一天',
              onPressed: () => setState(
                () => day = DateTime(day.year, day.month, day.day - 1),
              ),
              icon: const Icon(Icons.chevron_left),
            ),
            Text(dayKey(day), style: Theme.of(context).textTheme.titleLarge),
            IconButton(
              tooltip: '后一天',
              onPressed: DateUtils.isSameDay(day, DateTime.now())
                  ? null
                  : () => setState(
                      () => day = DateTime(day.year, day.month, day.day + 1),
                    ),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('时间转盘')),
            ButtonSegment(value: true, label: Text('比例条')),
          ],
          selected: {bars},
          onSelectionChanged: (v) => setState(() => bars = v.first),
        ),
        const SizedBox(height: 20),
        if (bars) ...[
          for (final category in widget.journal.categories)
            if (amounts.containsKey(category.id))
              bar(category.name, amounts[category.id]!, Color(category.color)),
          bar('未记录', 1440 - total, Colors.blueGrey),
        ] else
          Center(
            child: SizedBox.square(
              dimension: 260,
              child: CustomPaint(
                painter: _Dial(rows, cats),
                child: Center(
                  child: Text(
                    '已记录\n$total 分钟',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: cats.isEmpty ? null : record,
          icon: const Icon(Icons.add),
          label: const Text('记录时段'),
        ),
        if (cats.isEmpty)
          const Text('请先在设置中新增分类。', textAlign: TextAlign.center),
        for (final r in rows)
          ListTile(
            leading: Icon(Icons.circle, color: Color(cats[r.category]!.color)),
            title: Text(cats[r.category]!.name),
            subtitle: Text('${clock(r.start)} – ${clock(r.end)}'),
            trailing: Text('${r.end - r.start} 分钟'),
          ),
      ],
    );
  }
}

class _Dial extends CustomPainter {
  _Dial(this.rows, this.cats);
  final List<Entry> rows;
  final Map<String, Category> cats;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    for (var ring = 0; ring < 2; ring++) {
      final radius = size.width * (ring == 0 ? .295 : .39);
      final rect = Rect.fromCircle(center: center, radius: radius);
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * .076
        ..color = const Color(0xffe3e8ec);
      canvas.drawCircle(center, radius, p);
      for (final r in rows) {
        final start = math.max(r.start, ring * 720) - ring * 720;
        final end = math.min(r.end, (ring + 1) * 720) - ring * 720;
        if (end <= start) continue;
        p.color = Color(cats[r.category]!.color);
        canvas.drawArc(
          rect,
          start * math.pi / 360 - math.pi / 2,
          (end - start) * math.pi / 360,
          false,
          p,
        );
      }
    }
    for (var i = 0; i < 4; i++) {
      final label = TextPainter(
        text: TextSpan(
          text: ['0/12', '3/15', '6/18', '9/21'][i],
          style: const TextStyle(color: Color(0xff526474), fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final angle = i * math.pi / 2 - math.pi / 2;
      label.paint(
        canvas,
        center +
            Offset(math.cos(angle), math.sin(angle)) * size.width * .45 -
            Offset(label.width / 2, label.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(_Dial old) => old.rows != rows || old.cats != cats;
}
