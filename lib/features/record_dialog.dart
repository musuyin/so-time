import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../data/journal.dart';

class RecordDialog extends StatefulWidget {
  const RecordDialog({
    required this.journal,
    required this.initialStart,
    required this.initialEnd,
    super.key,
  });

  final Journal journal;
  final DateTime initialStart;
  final DateTime initialEnd;

  @override
  State<RecordDialog> createState() => _RecordDialogState();
}

class _RecordDialogState extends State<RecordDialog> {
  late DateTime start = widget.initialStart;
  late DateTime end = widget.initialEnd;
  late String category = widget.journal.activeCategories.first.id;
  bool editingStart = true;
  String? error;

  DateTime get selectedTime => editingStart ? start : end;

  void updateTime(DateTime value) {
    setState(() {
      if (editingStart) {
        start = value;
      } else {
        end = value;
      }
      error = null;
    });
  }

  Future<void> pickDate() async {
    final current = selectedTime;
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: DateTime(current.year, current.month, current.day),
      firstDate: DateTime(1),
      lastDate: DateTime(now.year, now.month, now.day + 1),
    );
    if (day != null && mounted) {
      updateTime(
        DateTime.utc(
          day.year,
          day.month,
          day.day,
          current.hour,
          current.minute,
        ),
      );
    }
  }

  void submit() {
    try {
      Navigator.pop(context, widget.journal.record(start, end, category));
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = selectedTime;
    Widget timeRow(String label, DateTime time, bool first) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text('${dayKey(time)}  ${clock(time.hour * 60 + time.minute)}'),
      selected: editingStart == first,
      trailing: const Icon(Icons.unfold_more),
      onTap: () => setState(() => editingStart = first),
    );
    return AlertDialog(
      title: const Text('记录时段'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              timeRow('开始时间', start, true),
              timeRow('结束时间', end, false),
              if (end.isAfter(start))
                Text(
                  '时长 ${widget.journal.durationUnit.format(end.difference(start).inMinutes)}',
                ),
              OutlinedButton.icon(
                onPressed: pickDate,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(editingStart ? '修改开始日期' : '修改结束日期'),
              ),
              SizedBox(
                height: 136,
                child: CupertinoTimerPicker(
                  key: ValueKey(editingStart),
                  mode: CupertinoTimerPickerMode.hm,
                  initialTimerDuration: Duration(
                    hours: selected.hour,
                    minutes: selected.minute,
                  ),
                  onTimerDurationChanged: (duration) => updateTime(
                    DateTime.utc(
                      selected.year,
                      selected.month,
                      selected.day,
                      duration.inHours,
                      duration.inMinutes.remainder(60),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final c in widget.journal.activeCategories)
                    ChoiceChip(
                      label: Text(c.name),
                      selected: category == c.id,
                      showCheckmark: false,
                      selectedColor: Color(c.color),
                      labelStyle: category == c.id
                          ? TextStyle(
                              color:
                                  ThemeData.estimateBrightnessForColor(
                                        Color(c.color),
                                      ) ==
                                      Brightness.dark
                                  ? Colors.white
                                  : Colors.black,
                            )
                          : null,
                      onSelected: (_) => setState(() => category = c.id),
                    ),
                ],
              ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: submit, child: const Text('保存')),
      ],
    );
  }
}
