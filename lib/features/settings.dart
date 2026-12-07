import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../data/journal.dart';
import 'rgb_picker.dart';

enum _CategoryAction { archive, restore, delete }

class SettingsPage extends StatelessWidget {
  const SettingsPage(this.journal, this.save, {super.key});
  final Journal journal;
  final Future<void> Function(Journal) save;

  Future<void> edit(BuildContext context, [Category? category]) async {
    var name = category?.name ?? '';
    var color = category?.color ?? 0xff4faaa1;
    final result = await showDialog<Category>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: Text(category == null ? '新增分类' : '编辑分类'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: category?.name,
                  autofocus: true,
                  maxLength: 24,
                  decoration: const InputDecoration(labelText: '分类名称'),
                  onChanged: (s) => refresh(() => name = s.trim()),
                ),
                Wrap(
                  children: [
                    for (final v in {
                      ...Journal.empty().categories.map((c) => c.color),
                      0xffe35d6a,
                      0xffad5e38,
                      0xffef8634,
                      0xffa88b2b,
                      0xff9aab3d,
                      0xff5b9b62,
                      0xff278274,
                      0xff2595af,
                      0xff4272c1,
                      0xff6655ac,
                      0xffa85699,
                      0xff425466,
                      color,
                    })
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
                OutlinedButton.icon(
                  onPressed: () async {
                    FocusScope.of(ctx).unfocus();
                    final chosen = await showDialog<int>(
                      context: ctx,
                      builder: (_) => RgbPicker(color),
                    );
                    if (chosen != null && ctx.mounted) {
                      refresh(() => color = chosen);
                    }
                  },
                  icon: const Icon(Icons.colorize),
                  label: const Text('自定义 RGB'),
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
                  name.isEmpty ||
                      journal.categories.any(
                        (c) => c.id != category?.id && c.name.trim() == name,
                      )
                  ? null
                  : () => Navigator.pop(ctx, (
                      id: category?.id ?? _newId(),
                      name: name,
                      color: color,
                    )),
              child: Text(category == null ? '添加' : '保存'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      await save(
        journal.copyWith(
          categories: [
            for (final current in journal.categories)
              current.id == result.id ? result : current,
            if (category == null) result,
          ],
        ),
      );
    }
  }

  String _newId() {
    var id = DateTime.now().microsecondsSinceEpoch;
    while (journal.categories.any((c) => c.id == id.toString())) {
      id++;
    }
    return id.toString();
  }

  Future<void> delete(BuildContext context, Category category) async {
    final count = journal.entries
        .where((e) => e.category == category.id)
        .length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('完全删除「${category.name}」？'),
        content: Text(
          count > 0 ? '该分类和旗下 $count 条时间记录将一并删除。此操作无法撤销。' : '该分类将被移除。此操作无法撤销。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await save(journal.deleteCategory(category.id));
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

  Widget categoryMenu(
    BuildContext context,
    Category category, {
    bool archived = false,
  }) => PopupMenuButton<_CategoryAction>(
    tooltip: '管理${category.name}',
    itemBuilder: (_) => [
      if (archived)
        const PopupMenuItem(value: _CategoryAction.restore, child: Text('恢复分类'))
      else
        const PopupMenuItem(value: _CategoryAction.archive, child: Text('归档')),
      const PopupMenuItem(value: _CategoryAction.delete, child: Text('完全删除')),
    ],
    onSelected: (action) async {
      switch (action) {
        case _CategoryAction.archive:
          await save(journal.archiveCategory(category.id));
        case _CategoryAction.restore:
          await save(journal.restoreCategory(category.id));
        case _CategoryAction.delete:
          await delete(context, category);
      }
    },
  );

  @override
  Widget build(BuildContext context) {
    final active = journal.activeCategories.toList();
    final archived = journal.categories
        .where((c) => journal.archivedCategoryIds.contains(c.id))
        .toList();
    return ReorderableListView.builder(
      padding: const EdgeInsets.all(16),
      buildDefaultDragHandles: false,
      header: ListTile(
        leading: const Icon(Icons.add_circle_outline),
        title: const Text('时间分类'),
        trailing: TextButton(
          onPressed: () => edit(context),
          child: const Text('新增分类'),
        ),
      ),
      itemCount: active.length,
      onReorderItem: (from, to) {
        if (from == to) return;
        final reordered = active.toList();
        reordered.insert(to, reordered.removeAt(from));
        var index = 0;
        save(
          journal.copyWith(
            categories: [
              for (final category in journal.categories)
                journal.archivedCategoryIds.contains(category.id)
                    ? category
                    : reordered[index++],
            ],
          ),
        );
      },
      itemBuilder: (context, index) {
        final category = active[index];
        return ListTile(
          key: ValueKey(category.id),
          leading: Icon(Icons.circle, color: Color(category.color)),
          title: Text(category.name),
          onTap: () => edit(context, category),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              categoryMenu(context, category),
              ReorderableDragStartListener(
                index: index,
                child: Tooltip(
                  message: '拖动${category.name}排序',
                  child: const SizedBox.square(
                    dimension: 48,
                    child: Icon(Icons.drag_handle),
                  ),
                ),
              ),
            ],
          ),
        );
      },
      footer: Column(
        children: [
          if (active.isEmpty) const ListTile(title: Text('暂无分类')),
          ExpansionTile(
            leading: const Icon(Icons.folder_outlined),
            title: Text('归档文件夹（${archived.length}）'),
            children: [
              if (archived.isEmpty) const ListTile(title: Text('暂无归档分类')),
              for (final category in archived)
                ListTile(
                  leading: Icon(Icons.circle, color: Color(category.color)),
                  title: Text(category.name),
                  onTap: () => edit(context, category),
                  trailing: categoryMenu(context, category, archived: true),
                ),
            ],
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.timelapse),
            title: const Text('时长显示'),
            trailing: DropdownButton<DurationUnit>(
              value: journal.durationUnit,
              items: [
                for (final unit in DurationUnit.values)
                  DropdownMenuItem(value: unit, child: Text(unit.label)),
              ],
              onChanged: (unit) {
                if (unit != null) save(journal.copyWith(durationUnit: unit));
              },
            ),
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
            subtitle: Text('版本 0.2.0'),
          ),
        ],
      ),
    );
  }
}
