import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:so_time/data/journal.dart';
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
}
