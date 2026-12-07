import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:so_time/data/journal.dart';
import 'package:so_time/features/record_dialog.dart';
import 'package:so_time/features/statistics.dart';
import 'package:so_time/features/today.dart';

void main() {
  final day = dayKey(DateTime.now());
  final journal = Journal(Journal.empty().categories, [
    (day: day, start: 0, end: 60, category: 'work'),
    (day: day, start: 60, end: 90, category: 'study'),
  ]);
  testWidgets('取消分类后重新计算饼图分母', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: StatisticsPage(journal))),
    );
    expect(find.text('66.7%'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, '学习'));
    await tester.pumpAndSettle();
    expect(find.text('100.0%'), findsOneWidget);
    expect(find.text('33.3%'), findsNothing);
  });
  testWidgets('当日比例使用全天分钟数', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: TodayPage(journal, (_) async {}))),
    );
    await tester.tap(find.text('比例条'));
    await tester.pumpAndSettle();
    expect(find.text('60 分钟 · 4.2%'), findsOneWidget);
    expect(find.text('1350 分钟 · 93.8%'), findsOneWidget);
  });

  testWidgets('跨日录入显示两个日期并使用无勾选标记的彩色分类', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final now = DateUtils.dateOnly(DateTime.now());
    final yesterday = DateTime.utc(now.year, now.month, now.day - 1);
    final previous = (
      day: dayKey(yesterday),
      start: 1200,
      end: 1320,
      category: 'work',
    );
    final data = Journal(journal.categories, [
      previous,
    ]).archiveCategory('work');
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh', 'CN'),
        supportedLocales: const [Locale('zh', 'CN')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(body: TodayPage(data, (_) async {})),
      ),
    );
    await tester.tap(find.widgetWithText(FilledButton, '记录时段'));
    await tester.pumpAndSettle();
    expect(find.byType(RecordDialog), findsOneWidget);
    expect(find.text('${previous.day}  22:00'), findsOneWidget);
    expect(find.byType(CupertinoPicker), findsNWidgets(2));
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, '睡眠'),
    );
    expect(chip.selected, isTrue);
    expect(chip.showCheckmark, isFalse);
    expect(chip.selectedColor, isNotNull);
    expect(find.widgetWithText(ChoiceChip, '工作'), findsNothing);
    await tester.drag(find.byType(CupertinoPicker).first, const Offset(0, 32));
    await tester.pumpAndSettle();
    expect(find.text('${previous.day}  21:00'), findsOneWidget);
  });

  testWidgets('按小时和分钟显示时归档记录仍参与统计', (tester) async {
    final data = journal
        .archiveCategory('work')
        .archiveCategory('study')
        .copyWith(durationUnit: DurationUnit.hoursAndMinutes);
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: StatisticsPage(data))),
    );
    expect(find.text('1 小时 0 分钟'), findsOneWidget);
    expect(find.text('66.7%'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: TodayPage(data, (_) async {}))),
    );
    await tester.tap(find.text('比例条'));
    await tester.pumpAndSettle();
    expect(find.text('1 小时 0 分钟 · 4.2%'), findsOneWidget);
  });
}
