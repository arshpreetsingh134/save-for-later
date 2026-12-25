import 'package:dio/dio.dart';

import 'models.dart';
import 'settings.dart';
import 'words.dart';

/// Thin client for the save-for-later REST API.
class Api {
  final Dio _dio;
  final String baseUrl;
  final String token;

  Api({String? baseUrl, String? token, Duration? timeout})
      : baseUrl = baseUrl ?? Settings.serverUrl,
        token = token ?? Settings.token,
        _dio = Dio(BaseOptions(
          baseUrl: baseUrl ?? Settings.serverUrl,
          connectTimeout: timeout ?? const Duration(seconds: 8),
          receiveTimeout: timeout ?? const Duration(seconds: 90),
          sendTimeout: const Duration(minutes: 5),
          headers: {'Authorization': 'Bearer ${token ?? Settings.token}'},
        ));

  Map<String, String> get authHeaders => {'Authorization': 'Bearer $token'};

  /// [w] is 160, 320 or 1080. Without it, the original file.
  String mediaUrl(String assetId, {int? w}) =>
      '$baseUrl/media/$assetId${w == null ? '' : '?w=$w'}';

  Future<Map<String, dynamic>> saveText(String text) async {
    final r = await _dio.post('/items', data: {'text': text});
    return r.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> upload(List<String> paths,
      {String? itemId}) async {
    final form = FormData();
    for (final p in paths) {
      form.files.add(MapEntry('files', await MultipartFile.fromFile(p)));
    }
    if (itemId != null) form.fields.add(MapEntry('item_id', itemId));
    final r = await _dio.post('/items/upload', data: form);
    return r.data as Map<String, dynamic>;
  }

  /// [state] is one of all, unread, done, archived, snoozed, needs_you,
  /// needs_capture, any. An older server only knows `filter`, so both go out.
  Future<ItemPage> listItems({
    String state = 'all',
    List<String> types = const [],
    String? topic,
    String? tag,
    String? collection,
    String? savedAfter,
    String? savedBefore,
    String? cursor,
    int limit = 30,
  }) async {
    const legacy = {'all', 'unread', 'archived', 'needs_capture'};
    final r = await _dio.get('/items', queryParameters: {
      'state': state,
      'filter': legacy.contains(state) ? state : 'all',
      if (types.isNotEmpty) 'type': types.join(','),
      'topic': ?topic,
      'tag': ?tag,
      'collection': ?collection,
      'saved_after': ?savedAfter,
      'saved_before': ?savedBefore,
      'cursor': ?cursor,
      'limit': limit,
    });
    final d = r.data as Map<String, dynamic>;
    return ItemPage(_items(d['items']), d['next_cursor'] as String?,
        (d['total'] as num?)?.toInt());
  }

  Future<Item> getItem(String id) async =>
      Item.fromJson((await _dio.get('/items/$id')).data);

  /// Sends a change. A server from before "snooze by day" refuses
  /// `snooze_until`, so it is then sent again as a number of days.
  Future<Item> patchItem(String id, Map<String, dynamic> body) async {
    try {
      return Item.fromJson((await _dio.patch('/items/$id', data: body)).data);
    } on DioException catch (e) {
      final until = body['snooze_until'];
      if (e.response?.statusCode != 422 || until is! String) rethrow;
      final day = DateTime.parse(until);
      final days = daysBetween(DateTime.now(), day);
      if (days < 1) rethrow;
      final older = {...body}..remove('snooze_until');
      older['snooze_days'] = days;
      return Item.fromJson((await _dio.patch('/items/$id', data: older)).data);
    }
  }

  Future<void> deleteItem(String id) => _dio.delete('/items/$id');

  Future<void> reprocess(String id) => _dio.post('/items/$id/reprocess');

  Future<List<Item>> search(String q, {String? topic}) async {
    final r =
        await _dio.get('/search', queryParameters: {'q': q, 'topic': ?topic});
    return _items((r.data as Map<String, dynamic>)['items']);
  }

  Future<Answer> ask(String question, {String? topic}) async {
    final r = await _dio.post('/ask',
        data: {'question': question, 'topic': ?topic},
        options: Options(receiveTimeout: const Duration(minutes: 3)));
    final d = r.data as Map<String, dynamic>;
    final cites = [
      for (final (i, c) in ((d['citations'] as List?) ?? []).indexed)
        Citation.fromJson(c as Map, i)
    ];
    return Answer('${d['answer'] ?? ''}', cites,
        d.containsKey('covered') ? d['covered'] == true : cites.isNotEmpty);
  }

  Future<TodayBatch> today() async =>
      TodayBatch.fromJson((await _dio.get('/digest/today')).data);

  /// One home per card. Until the server has `/topics`, the tag counts.
  Future<List<Topic>> topics() async {
    try {
      final r = await _dio.get('/topics');
      return [for (final t in (r.data as List? ?? [])) Topic.fromJson(t as Map)];
    } on DioException catch (e) {
      if (e.response?.statusCode != 404) rethrow;
      final r = await _dio.get('/tags');
      return [for (final t in (r.data as List? ?? [])) Topic.fromJson(t as Map)];
    }
  }

  /// True when the server files cards under one topic each (`/topics`).
  Future<bool> hasTopics() async {
    try {
      await _dio.get('/topics');
      return true;
    } on DioException {
      return false;
    }
  }

  Future<Health> health() async =>
      Health.fromJson((await _dio.get('/health')).data);

  Future<List<CollectionRef>> collections() async => [
        for (final c in ((await _dio.get('/collections')).data as List? ?? []))
          CollectionRef.fromJson(c as Map)
      ];

  Future<CollectionRef> createCollection(String name) async =>
      CollectionRef.fromJson(
          (await _dio.post('/collections', data: {'name': name})).data as Map);

  Future<void> renameCollection(String id, String name) =>
      _dio.patch('/collections/$id', data: {'name': name});

  Future<void> deleteCollection(String id) => _dio.delete('/collections/$id');

  Future<Item> addToCollection(String id, String itemId) async =>
      Item.fromJson((await _dio.put('/collections/$id/items/$itemId')).data);

  Future<Item> removeFromCollection(String id, String itemId) async =>
      Item.fromJson((await _dio.delete('/collections/$id/items/$itemId')).data);

  /// The weekly clean-up: whether it is due, and the cards it is about.
  Future<({bool due, List<Item> items})> cleanup() async {
    final d = (await _dio.get('/cleanup')).data as Map<String, dynamic>;
    return (due: d['due'] == true, items: _items(d['items']));
  }

  /// An empty list means "not now"; the server then stays quiet for a week.
  Future<void> answerCleanup(List<String> archiveIds) =>
      _dio.post('/cleanup', data: {'archive_ids': archiveIds});

  /// Streams a file from the server straight to [savePath].
  Future<void> download(String path, String savePath,
          {Map<String, dynamic>? query}) =>
      _dio.download(path, savePath,
          queryParameters: query,
          options: Options(receiveTimeout: const Duration(minutes: 5)));

  static List<Item> _items(dynamic list) => ((list as List?) ?? [])
      .map((e) => Item.fromJson(e as Map<String, dynamic>))
      .toList();
}

/// True when the request never got an HTTP response (server unreachable).
bool isOffline(Object e) => e is DioException && e.response == null;

bool isWrongToken(Object e) =>
    e is DioException &&
    (e.response?.statusCode == 401 || e.response?.statusCode == 403);

int? statusOf(Object e) => e is DioException ? e.response?.statusCode : null;

/// What the app says when a request fails. The server's own text is never
/// the first thing shown.
String netError(Object e) {
  if (isWrongToken(e)) return 'Your server doesn’t recognise this phone’s token.';
  if (isOffline(e)) {
    return 'Can’t reach your server. Check that Tailscale is on, and that your server is awake.';
  }
  return 'Something went wrong on your server.';
}
