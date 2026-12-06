import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../data/journal.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage(this.journal, this.save, {super.key});
  final Journal journal;
  final Future<void> Function(Journal) save;

  Future<void> add(BuildContext context) async {
    var name = '';
    var color = 0xff4faaa1;
    final colors = Journal.empty().categories.map((c) => c.color);
    final result = await showDialog<Category>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: const Text('新增分类'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  autofocus: true,
                  maxLength: 24,
                  decoration: const InputDecoration(labelText: '分类名称'),
                  onChanged: (s) => refresh(() => name = s.trim()),
                ),
                Wrap(
                  children: [
                    for (final v in colors)
                      IconButton(
                        tooltip: '色号 ${v.toRadixString(16)}',
                        onPressed: () => refresh(() => color = v),
                        icon: Icon(
                          color == v ? Icons.check_circle : Icons.circle,
                          color: Color(v),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed:
                  name.isEmpty || journal.categories.any((c) => c.name == name)
                  ? null
                  : () => Navigator.pop(ctx, (
                      id: DateTime.now().microsecondsSinceEpoch.toString(),
                      name: name,
                      color: color,
                    )),
              child: const Text('添加'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      await save(Journal([...journal.categories, result], journal.entries));
    }
  }

  Future<void> backup(BuildContext context, bool restore) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (!restore) {
        final path = await FilePicker.saveFile(
          fileName: 'so-time-${dayKey(DateTime.now())}.json',
          bytes: Uint8List.fromList(utf8.encode(journal.encode())),
        );
        if (path != null) {
          messenger.showSnackBar(const SnackBar(content: Text('备份已导出')));
        }
        return;
      }
      final file = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (file.isEmpty) return;
      final data = await file.single.readAsBytes();

      final next = Journal.decode(utf8.decode(data));
      if (!context.mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('用备份替换本机数据？'),
          content: Text(
            '备份包含 ${next.categories.length} 个分类、${next.entries.length} 条记录。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('替换并导入'),
            ),
          ],
        ),
      );
      if (confirmed == true) await save(next);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('备份操作失败：$e')));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      ListTile(
        leading: const Icon(Icons.palette_outlined),
        title: const Text('时间分类'),
        subtitle: Text(journal.categories.map((c) => c.name).join(' · ')),
      ),
      ListTile(
        leading: const Icon(Icons.add_circle_outline),
        title: const Text('新增分类'),
        onTap: () => add(context),
      ),
      const Divider(),
      ListTile(
        leading: const Icon(Icons.upload_file),
        title: const Text('导出 JSON 备份'),
        onTap: () => backup(context, false),
      ),
      ListTile(
        leading: const Icon(Icons.file_download_outlined),
        title: const Text('从备份导入'),
        onTap: () => backup(context, true),
      ),
      const Divider(),
      const ListTile(
        leading: Icon(Icons.info_outline),
        title: Text('So Time'),
        subtitle: Text('版本 0.1.0'),
      ),
    ],
  );
}
