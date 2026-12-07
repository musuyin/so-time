import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/journal.dart';

enum Period {
  week('周'),
  month('月'),
  year('年');

  const Period(this.label);
  final String label;
}

class StatisticsPage extends StatefulWidget {
  const StatisticsPage(this.journal, {super.key});
  final Journal journal;
  @override
  State<StatisticsPage> createState() => _StatisticsState();
}

class _StatisticsState extends State<StatisticsPage> {
  Period period = Period.week;
  int shift = 0;
  final hidden = <String>{};
  String? trend;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final start = switch (period) {
      Period.week => DateTime(
        now.year,
        now.month,
        now.day - now.weekday + 1 + shift * 7,
      ),
      Period.month => DateTime(now.year, now.month + shift),
      Period.year => DateTime(now.year + shift),
    };
    final end = switch (period) {
      Period.week => DateTime(start.year, start.month, start.day + 7),
      Period.month => DateTime(start.year, start.month + 1),
      Period.year => DateTime(start.year + 1),
    };
    final first = dayKey(start), until = dayKey(end);
    final cats = widget.journal.categories;
    final format = widget.journal.durationUnit.format;
    if (cats.isEmpty) {
      return const Center(child: Text('请先在设置中新增分类。'));
    }
    final selected = cats.any((c) => c.id == trend) ? trend! : cats.first.id;
    final sums = <String, int>{};
    final points = List.filled(switch (period) {
      Period.week => 7,
      Period.month => DateTime(start.year, start.month + 1, 0).day,
      Period.year => 12,
    }, 0);
    for (final r in widget.journal.entries.where(
      (e) => e.day.compareTo(first) >= 0 && e.day.compareTo(until) < 0,
    )) {
      final minutes = r.end - r.start;
      sums.update(r.category, (v) => v + minutes, ifAbsent: () => minutes);
      if (r.category == selected) {
        final d = DateTime.parse(r.day);
        points[switch (period) {
              Period.year => d.month - 1,
              Period.month => d.day - 1,
              Period.week => d.weekday - 1,
            }] +=
            minutes;
      }
    }
    final visible = cats.where((c) => !hidden.contains(c.id)).toList();
    final total = visible.fold(0, (sum, c) => sum + (sums[c.id] ?? 0));
    final last = dayKey(DateTime(end.year, end.month, end.day - 1));
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        SegmentedButton<Period>(
          segments: [
            for (final p in Period.values)
              ButtonSegment(value: p, label: Text(p.label)),
          ],
          selected: {period},
          onSelectionChanged: (v) => setState(() {
            period = v.first;
            shift = 0;
          }),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: '上一周期',
              onPressed: () => setState(() => shift--),
              icon: const Icon(Icons.chevron_left),
            ),
            Flexible(
              child: Text('$first 至 $last', textAlign: TextAlign.center),
            ),
            IconButton(
              tooltip: '下一周期',
              onPressed: shift == 0 ? null : () => setState(() => shift++),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Text('分类占比', style: Theme.of(context).textTheme.titleLarge),
        Wrap(
          spacing: 6,
          children: [
            for (final c in cats)
              FilterChip(
                label: Text(c.name),
                selected: !hidden.contains(c.id),
                showCheckmark: false,
                selectedColor: Color(c.color),
                labelStyle: hidden.contains(c.id)
                    ? null
                    : TextStyle(
                        color:
                            ThemeData.estimateBrightnessForColor(
                                  Color(c.color),
                                ) ==
                                Brightness.dark
                            ? Colors.white
                            : Colors.black,
                      ),
                onSelected: (v) => setState(() {
                  if (v) {
                    hidden.remove(c.id);
                  } else {
                    hidden.add(c.id);
                  }
                }),
              ),
          ],
        ),
        if (total == 0)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text('所选分类在本周期没有记录', textAlign: TextAlign.center),
          )
        else ...[
          Center(
            child: SizedBox.square(
              dimension: 160,
              child: CustomPaint(
                painter: _Pie([
                  for (final c in visible)
                    (Color(c.color), (sums[c.id] ?? 0) / total),
                ]),
              ),
            ),
          ),
          for (final c in visible.where((c) => (sums[c.id] ?? 0) > 0))
            ListTile(
              leading: Icon(Icons.circle, color: Color(c.color)),
              title: Text(c.name),
              subtitle: Text(format(sums[c.id]!)),
              trailing: Text(
                '${(sums[c.id]! * 100 / total).toStringAsFixed(1)}%',
              ),
            ),
        ],
        const Divider(),
        Text('时长趋势', style: Theme.of(context).textTheme.titleLarge),
        DropdownButton<String>(
          value: selected,
          items: [
            for (final c in cats)
              DropdownMenuItem(value: c.id, child: Text(c.name)),
          ],
          onChanged: (v) => setState(() => trend = v),
        ),
        Text(
          '峰值 ${format(points.reduce(math.max))} · 按${period == Period.year ? '月' : '日'}统计',
        ),
        SizedBox(
          height: 110,
          child: CustomPaint(
            painter: _Line(
              points,
              Color(cats.firstWhere((c) => c.id == selected).color),
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(first), Text(last)],
        ),
      ],
    );
  }
}

class _Pie extends CustomPainter {
  _Pie(this.slices);
  final List<(Color, double)> slices;
  @override
  void paint(Canvas canvas, Size size) {
    var offset = -math.pi / 2;
    for (final s in slices) {
      final sweep = s.$2 * 2 * math.pi;
      canvas.drawArc(
        Offset.zero & size,
        offset,
        sweep,
        true,
        Paint()..color = s.$1,
      );
      offset += sweep;
    }
  }

  @override
  bool shouldRepaint(_Pie old) => old.slices != slices;
}

class _Line extends CustomPainter {
  _Line(this.points, this.color);
  final List<int> points;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final max = math.max(1, points.reduce(math.max));
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final x = i * size.width / (points.length - 1);
      final y = size.height - 5 - (size.height - 10) * points[i] / max;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_Line old) => old.points != points || old.color != color;
}
