import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/journal.dart';
import 'record_dialog.dart';

class TodayPage extends StatefulWidget {
  const TodayPage(this.journal, this.save, {super.key});
  final Journal journal;
  final Future<void> Function(Journal) save;
  @override
  State<TodayPage> createState() => _TodayState();
}

class _TodayState extends State<TodayPage> {
  DateTime? selectedDay;
  bool bars = false;

  Future<void> record() async {
    final now = DateTime.now();
    final day = selectedDay ?? DateUtils.dateOnly(now);
    final end = DateUtils.isSameDay(day, now)
        ? DateTime.utc(now.year, now.month, now.day, now.hour, now.minute)
        : DateTime.utc(day.year, day.month, day.day + 1);
    final result = await showDialog<Journal>(
      context: context,
      builder: (context) => RecordDialog(
        journal: widget.journal,
        initialStart: widget.journal.recordingStart(end, fallbackDay: day),
        initialEnd: end,
      ),
    );
    if (result != null && mounted) await widget.save(result);
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final day = selectedDay ?? today;
    final rows = widget.journal.onDay(dayKey(day));
    final cats = {for (final c in widget.journal.categories) c.id: c};
    final format = widget.journal.durationUnit.format;
    final hasActiveCategories = widget.journal.activeCategories.isNotEmpty;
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
              Text(
                '${format(minutes)} · ${(minutes / 14.4).toStringAsFixed(1)}%',
              ),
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
                () => selectedDay = DateTime(day.year, day.month, day.day - 1),
              ),
              icon: const Icon(Icons.chevron_left),
            ),
            Text(dayKey(day), style: Theme.of(context).textTheme.titleLarge),
            IconButton(
              tooltip: '后一天',
              onPressed: day == today
                  ? null
                  : () => setState(() {
                      final next = DateTime(day.year, day.month, day.day + 1);
                      selectedDay = next == today ? null : next;
                    }),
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
                    '已记录\n${format(total)}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: hasActiveCategories ? record : null,
          icon: const Icon(Icons.add),
          label: const Text('记录时段'),
        ),
        if (!hasActiveCategories)
          const Text('请先在设置中新增或恢复分类。', textAlign: TextAlign.center),
        for (final r in rows)
          ListTile(
            leading: Icon(Icons.circle, color: Color(cats[r.category]!.color)),
            title: Text(cats[r.category]!.name),
            subtitle: Text('${clock(r.start)} – ${clock(r.end)}'),
            trailing: Text(format(r.end - r.start)),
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
