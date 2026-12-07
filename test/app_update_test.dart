import 'package:flutter_test/flutter_test.dart';
import 'package:so_time/data/app_update.dart';

void main() {
  test('按数字比较正式版，并打开固定仓库的发布页', () {
    final update = AppUpdate.fromRelease('0.9.9', {
      'tag_name': 'v0.10.0',
      'html_url': 'https://example.org/custom-url',
    });
    expect(update?.version, '0.10.0');
    expect(
      update?.releasePage.toString(),
      'https://github.com/musuyin/so-time/releases/tag/v0.10.0',
    );
  });

  test('相同或更早的发布不提示更新', () {
    expect(AppUpdate.fromRelease('0.2.0', {'tag_name': 'v0.2.0'}), isNull);
    expect(AppUpdate.fromRelease('1.0.0', {'tag_name': 'v0.99.0'}), isNull);
  });

  test('无法识别的响应不会被当成最新版本', () {
    for (final release in [
      {},
      {'tag_name': 'v0.3.0-beta.1'},
      {'tag_name': '../wrong'},
    ]) {
      expect(
        () => AppUpdate.fromRelease('0.2.0', release),
        throwsFormatException,
      );
    }
  });
}
