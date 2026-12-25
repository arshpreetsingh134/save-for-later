import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';
import 'settings.dart';

/// What the phone keeps so that a tap always opens something: today's five
/// with their text, the last 100 cards, what is waiting, and pictures.
/// Plain files, because the share screen and the background task run apart
/// from the app and files are the one thing all three can read.
class Cache {
  static Directory? _dir;

  /// For tests: keep everything in [d] instead of the app's own folder.
  static void useDir(Directory d) {
    Directory('${d.path}/media').createSync(recursive: true);
    _dir = d;
  }

  static Future<Directory> dir() async {
    if (_dir != null) return _dir!;
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/cache');
    if (!d.existsSync()) d.createSync(recursive: true);
    Directory('${d.path}/media').createSync();
    return _dir = d;
  }

  static Future<dynamic> _read(String name) async {
    try {
      final f = File('${(await dir()).path}/$name');
      return f.existsSync() ? jsonDecode(await f.readAsString()) : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _write(String name, Object value) async {
    final d = await dir();
    final tmp = File('${d.path}/$name.tmp');
    await tmp.writeAsString(jsonEncode(value));
    await tmp.rename('${d.path}/$name');
  }

  static Future<TodayBatch?> today() async {
    final j = await _read('today.json');
    return j is Map<String, dynamic> ? TodayBatch.fromJson(j) : null;
  }

  static Future<void> setToday(TodayBatch b) => _write('today.json', b.toJson());

  /// The "One more" cards taken on [date], with their text.
  static Future<List<Item>> extras(String date) async {
    final j = await _read('extras.json');
    return j is Map && j['date'] == date && j['items'] is List
        ? [for (final i in j['items']) Item.fromJson(i as Map<String, dynamic>)]
        : [];
  }

  static Future<void> setExtras(String date, List<Item> items) =>
      _write('extras.json', {
        'date': date,
        'items': [for (final i in items) i.raw]
      });

  static Future<List<Item>> cards() async {
    final j = await _read('cards.json');
    return j is List
        ? [for (final i in j) Item.fromJson(i as Map<String, dynamic>)]
        : [];
  }

  static Future<void> setCards(List<Item> items) => _write('cards.json', [
        for (final i in items.where((i) => i.isReady).take(100))
          {...i.raw}..remove('contents')..remove('assets')
      ]);

  /// Everything that could use screenshots. The share screen reads this.
  static Future<List<Item>> waiting() async {
    final j = await _read('waiting.json');
    return j is List
        ? [for (final i in j) Item.fromJson(i as Map<String, dynamic>)]
        : [];
  }

  static Future<void> setWaiting(List<Item> items) => _write('waiting.json', [
        for (final i in items)
          {
            'id': i.id,
            'source_type': i.sourceType,
            'source_url': i.sourceUrl,
            'saved_at': i.raw['saved_at'],
            'status': i.status,
            'error': i.error,
            'retry_at': i.raw['retry_at'],
            'title': i.title,
          }
      ]);

  static Future<List<Topic>> topics() async {
    final j = await _read('topics.json');
    return j is List ? [for (final t in j) Topic.fromJson(t as Map)] : [];
  }

  static Future<void> setTopics(List<Topic> t) =>
      _write('topics.json', [for (final x in t) x.toJson()]);

  // Pictures -----------------------------------------------------------

  static final _fetching = <String, Future<File?>>{};

  /// The stored picture, fetched and kept if it isn't there yet. Null when
  /// it can't be had (offline and never seen).
  static Future<File?> picture(String assetId, int w) {
    final key = '${assetId}_$w';
    return _fetching[key] ??= _picture(assetId, w, key)
      ..whenComplete(() => _fetching.remove(key));
  }

  static File? pictureIfStored(String assetId, int w) {
    final d = _dir;
    if (d == null) return null;
    final f = File('${d.path}/media/${assetId}_$w');
    return f.existsSync() ? f : null;
  }

  static Future<File?> _picture(String assetId, int w, String key) async {
    final d = await dir();
    final f = File('${d.path}/media/$key');
    if (f.existsSync()) return f;
    if (!Settings.isConfigured) return null;
    final dio = Dio(BaseOptions(
      baseUrl: Settings.serverUrl,
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Authorization': 'Bearer ${Settings.token}'},
    ));
    final tmp = '${f.path}.tmp';
    try {
      try {
        await dio.download('/media/$assetId', tmp, queryParameters: {'w': w});
      } on DioException catch (e) {
        // A server without small pictures refuses `w`: take the original.
        if (e.response?.statusCode != 422) rethrow;
        await dio.download('/media/$assetId', tmp);
      }
      return await File(tmp).rename(f.path);
    } catch (_) {
      final t = File(tmp);
      if (t.existsSync()) t.deleteSync();
      return null;
    }
  }

  /// Fetch today's pictures ahead, so the notification never opens to blanks.
  static Future<void> warm(List<Item> items) async {
    for (final i in items) {
      final ids = <String>{
        ?i.thumbnailAssetId,
        for (final a in i.assets)
          if (a.kind == 'image') a.id
      };
      for (final id in ids) {
        await picture(id, 320);
      }
    }
  }

  /// Size of everything stored, for Settings.
  static Future<int> bytes() async {
    var n = 0;
    await for (final f in (await dir()).list(recursive: true)) {
      if (f is File) n += await f.length();
    }
    return n;
  }

  /// Remove pictures that no stored card mentions any more.
  static Future<void> sweep() async {
    final keep = <String>{};
    final today = await Cache.today();
    for (final i in [...?today?.items, ...await cards()]) {
      if (i.thumbnailAssetId != null) keep.add(i.thumbnailAssetId!);
      for (final a in i.assets) {
        keep.add(a.id);
      }
    }
    final media = Directory('${(await dir()).path}/media');
    for (final f in media.listSync().whereType<File>()) {
      final id = f.uri.pathSegments.last.split('_').first;
      if (!keep.contains(id)) f.deleteSync();
    }
  }

  /// Forget the 100 and their pictures ("Keep recent cards offline" off).
  static Future<void> dropCards() async {
    final f = File('${(await dir()).path}/cards.json');
    if (f.existsSync()) f.deleteSync();
    await sweep();
  }
}
