// Exercises the API client against a running backend. Skipped unless
// SFL_URL and SFL_TOKEN are set:
//   SFL_URL=http://localhost:8000 SFL_TOKEN=... flutter test test/api_live_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:save_for_later/api.dart';

void main() {
  final url = Platform.environment['SFL_URL'];
  final token = Platform.environment['SFL_TOKEN'];
  final skip = url == null || token == null ? 'SFL_URL and SFL_TOKEN not set' : null;

  test('client parses every read endpoint', () async {
    HttpOverrides.global = null; // flutter_test blocks real HTTP by default
    final api = Api(baseUrl: url!, token: token!);

    final health = await api.health();
    expect(health.ok, isTrue);
    // ignore: avoid_print
    print('health: queue=${health.queueDepth} ig_today=${health.instagramFetchesToday}');

    for (final f in ['unread', 'all', 'needs_capture', 'archived']) {
      final page = await api.listItems(state: f, limit: 5);
      // ignore: avoid_print
      print('items[$f]: ${page.items.length} next=${page.nextCursor != null}');
      for (final i in page.items) {
        // ignore: avoid_print
        print('  ${i.status} ${i.sourceType} "${i.displayTitle}" card=${i.card != null} tags=${i.tags}');
      }
    }
    // Cursor paging: walking two at a time must visit every item once.
    final seen = <String>{};
    String? cursor;
    var pages = 0;
    do {
      final page = await api.listItems(state: 'all', limit: 2, cursor: cursor);
      for (final i in page.items) {
        expect(seen.add(i.id), isTrue, reason: 'item repeated across pages');
      }
      cursor = page.nextCursor;
      pages++;
    } while (cursor != null && pages < 50);
    final whole = await api.listItems(state: 'all', limit: 100);
    expect(seen.length, whole.items.length);
    // ignore: avoid_print
    print('paging: ${seen.length} items over $pages pages');
    final all = await api.listItems(state: 'all', limit: 5);
    if (all.items.isNotEmpty) {
      final d = await api.getItem(all.items.first.id);
      // ignore: avoid_print
      print('detail: contents=${d.contents.map((c) => c.label).toList()} assets=${d.assets.map((a) => a.kind).toList()}');
    }
    // ignore: avoid_print
    print('tags: ${(await api.topics()).map((t) => '${t.name}:${t.count}').toList()}');
    // ignore: avoid_print
    print('digest: ${(await api.today()).items.length}');
    // ignore: avoid_print
    print('search: ${(await api.search('test')).length}');
  }, skip: skip, timeout: const Timeout(Duration(minutes: 2)));
}
