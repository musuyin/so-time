import 'dart:io';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/app_update.dart';

class UpdateTile extends StatefulWidget {
  const UpdateTile({super.key});

  @override
  State<UpdateTile> createState() => _UpdateTileState();
}

class _UpdateTileState extends State<UpdateTile> {
  late Future<String> _version = _installedVersion();
  bool _checking = false;

  Future<String> _installedVersion() async =>
      (await PackageInfo.fromPlatform()).version;

  Future<void> _check() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _version = _installedVersion();
    });
    try {
      final current = await _version;
      final update = await AppUpdate.check(current);
      if (!mounted) return;
      if (update == null) {
        _message('当前已是最新版本（$current）');
        return;
      }
      final open = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('发现新版本 ${update.version}'),
          content: Text(
            Platform.isAndroid
                ? '当前版本 $current。前往 GitHub 发布页下载 Android 安装包。'
                : '当前版本 $current。可前往 GitHub 查看这次发布的更新内容。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('稍后'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(Platform.isAndroid ? '前往下载' : '查看发布'),
            ),
          ],
        ),
      );
      if (open == true && mounted) await _openRelease(update.releasePage);
    } catch (_) {
      if (mounted) _message('暂时无法检查更新，请稍后重试。');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _openRelease(Uri page) async {
    try {
      if (await launchUrl(page, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // The platform may have no application registered for HTTPS.
    }
    if (mounted) _message('无法打开 GitHub 发布页。');
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.system_update_outlined),
    title: const Text('检查更新'),
    subtitle: FutureBuilder(
      future: _version,
      builder: (context, snapshot) =>
          Text(snapshot.hasData ? '当前版本 ${snapshot.data}' : 'So Time'),
    ),
    trailing: _checking
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.chevron_right),
    onTap: _checking ? null : _check,
  );
}
