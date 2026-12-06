import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';

import 'data/journal.dart';
import 'features/settings.dart';
import 'features/statistics.dart';
import 'features/today.dart';

class SoTimeApp extends StatelessWidget {
  const SoTimeApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'So Time',
    debugShowCheckedModeBanner: false,
    locale: const Locale('zh', 'CN'),
    supportedLocales: const [Locale('zh', 'CN')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff397d9b)),
      useMaterial3: true,
    ),
    home: const _Home(),
  );
}

class _Home extends StatefulWidget {
  const _Home();
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  late File file;
  Journal? journal;
  Object? error;
  int tab = 0;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final dir = await getApplicationSupportDirectory();
      file = File('${dir.path}/journal.json');
      final next = await file.exists()
          ? Journal.decode(await file.readAsString())
          : Journal.empty();
      if (mounted) {
        setState(() {
          journal = next;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e);
    }
  }

  Future<void> save(Journal next) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(next.encode(), flush: true);
      await tmp.rename(file.path);
      if (mounted) setState(() => journal = next);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存失败：$e')));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = journal;
    if (data == null) {
      return Scaffold(
        body: Center(
          child: error == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('无法读取本机数据'),
                    TextButton(onPressed: load, child: const Text('重试')),
                  ],
                ),
        ),
      );
    }
    const labels = ['当日', '统计', '设置'];
    return Scaffold(
      appBar: AppBar(title: Text(labels[tab])),
      body: AbsorbPointer(
        absorbing: saving,
        child: SafeArea(
          child: IndexedStack(
            index: tab,
            children: [
              TodayPage(data, save),
              StatisticsPage(data),
              SettingsPage(data, save),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.schedule), label: '当日'),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline),
            label: '统计',
          ),
          NavigationDestination(icon: Icon(Icons.tune), label: '设置'),
        ],
      ),
    );
  }
}
