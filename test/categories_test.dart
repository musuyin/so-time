import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:so_time/data/journal.dart';
import 'package:so_time/features/settings.dart';
import 'package:so_time/features/statistics.dart';
import 'package:so_time/features/today.dart';

void main() {
  const work = (id: 'work', name: '工作', color: 0xffe38a5e);
  const study = (id: 'study', name: '学习', color: 0xffd5ad41);
  const entry = (day: '2026-12-06', start: 540, end: 600, category: 'work');

  testWidgets('新增、编辑和拖动的顺序可通过备份还原', (tester) async {
    final journal = ValueNotifier(Journal([work, study], [entry]));
    addTearDown(journal.dispose);
    await tester.pumpWidget(_settings(journal));

    await tester.tap(find.text('新增分类'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '阅读');
    await tester.pump();
    await tester.tap(find.text('添加'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('工作'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, '工作'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '项目');
    await tester.tap(find.byTooltip('色号 ffd5ad41'));
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(journal.value.categories.first, (
      id: work.id,
      name: '项目',
      color: study.color,
    ));
    expect(journal.value.entries.single, entry);

    await tester.drag(find.byTooltip('拖动项目排序'), const Offset(0, 104));
    await tester.pumpAndSettle();
    final restored = Journal.decode(journal.value.encode());
    expect(restored.categories.map((c) => c.name), ['学习', '阅读', '项目']);
    expect(restored.entries.single, entry);
  });

  testWidgets('删除已有记录的分类后保留原时段', (tester) async {
    final journal = ValueNotifier(Journal([work, study], [entry]));
    addTearDown(journal.dispose);
    await tester.pumpWidget(_settings(journal));

    await tester.tap(find.byTooltip('删除工作'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '转移并删除'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('学习').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('转移并删除'));
    await tester.pumpAndSettle();

    expect(journal.value.categories, [study]);
    expect(journal.value.entries.single, (
      day: entry.day,
      start: entry.start,
      end: entry.end,
      category: study.id,
    ));
  });

  testWidgets('可以删除最后一个没有记录的分类', (tester) async {
    final journal = ValueNotifier(Journal([study], []));
    addTearDown(journal.dispose);
    await tester.pumpWidget(_settings(journal));
    await tester.tap(find.byTooltip('删除学习'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.text('暂无分类'), findsOneWidget);

    final restored = Journal.decode(journal.value.encode());
    expect(restored.categories, isEmpty);
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: TodayPage(restored, (_) async {}))),
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '记录时段'))
          .onPressed,
      isNull,
    );
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: StatisticsPage(restored))),
    );
    expect(find.text('请先在设置中新增分类。'), findsOneWidget);
  });
}

Widget _settings(ValueNotifier<Journal> journal) => MaterialApp(
  home: Scaffold(
    body: ValueListenableBuilder(
      valueListenable: journal,
      builder: (context, value, _) =>
          SettingsPage(value, (next) async => journal.value = next),
    ),
  ),
);
