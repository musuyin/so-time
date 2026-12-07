import 'dart:convert';
import 'dart:io';

class AppUpdate {
  const AppUpdate(this.version, this.releasePage);

  final String version;
  final Uri releasePage;

  static const _repository = '/repos/musuyin/so-time';
  static final _versionPattern = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)$');

  static Future<AppUpdate?> check(String installedVersion) async {
    const timeout = Duration(seconds: 12);
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final release = await _latestRelease(client).timeout(timeout);
      return fromRelease(installedVersion, release);
    } finally {
      client.close(force: true);
    }
  }

  static Future<Object?> _latestRelease(HttpClient client) async {
    final request = await client.getUrl(
      Uri.https('api.github.com', '$_repository/releases/latest'),
    );
    request.headers.set(
      HttpHeaders.acceptHeader,
      'application/vnd.github+json',
    );
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('GitHub returned ${response.statusCode}');
    }
    return jsonDecode(await utf8.decoder.bind(response).join());
  }

  static AppUpdate? fromRelease(String installedVersion, Object? release) {
    if (release case {'tag_name': String tag}) {
      final installed = _versionParts(installedVersion);
      final available = _versionParts(tag);
      for (var i = 0; i < available.length; i++) {
        if (available[i] > installed[i]) {
          return AppUpdate(
            available.join('.'),
            Uri.https('github.com', '/musuyin/so-time/releases/tag/$tag'),
          );
        }
        if (available[i] < installed[i]) return null;
      }
      return null;
    }
    throw const FormatException('缺少正式版本标签');
  }

  static List<int> _versionParts(String version) {
    final match = _versionPattern.firstMatch(version);
    if (match == null) throw const FormatException('无法识别版本号');
    return [for (var i = 1; i <= 3; i++) int.parse(match.group(i)!)];
  }
}
