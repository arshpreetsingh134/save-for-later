// Draws Library, Topics and Clean-up to PNG files, to look at them without a
// phone. Does nothing unless PREVIEW_OUT names a folder:
//   PREVIEW_FIXTURES=/some/library PREVIEW_OUT=/tmp/sfl \
//     flutter test test/preview_library_test.dart
// No server answers in tests, so the screens show what is stored on the
// "phone" and say they are offline.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_for_later/hub.dart';
import 'package:save_for_later/models.dart';
import 'package:save_for_later/refresh.dart';
import 'package:save_for_later/screens/cleanup_screen.dart';
import 'package:save_for_later/screens/feed_screen.dart';
import 'package:save_for_later/screens/topics_screen.dart';

import 'support/render.dart';

void main() {
  final skip = previewOut == null;
  final fixtures = Platform.environment['PREVIEW_FIXTURES'];

  List<Item> stored(String file) => fixtures == null
      ? []
      : [
          for (final j in jsonDecode(File('$fixtures/$file').readAsStringSync()) as List)
            Item.fromJson(j as Map<String, dynamic>)
        ];
  List<Item> waiting() => stored('waiting.json');

  setUpAll(loadAppFonts);

  /// Stored files are read for real, a little at a time between frames; give
  /// them (and the animations that follow) time, without waiting for the
  /// animations that never end.
  Future<void> rest(WidgetTester tester, [int turns = 7]) async {
    for (var i = 0; i < turns; i++) {
      await settle(tester, 2);
    }
    await tester.pump(const Duration(seconds: 2));
  }

  Future<void> tapChip(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(label), warnIfMissed: false);
  }

  /// Pumps [child] and waits for it to come to rest.
  Future<void> show(WidgetTester tester, Widget child,
      {Brightness b = Brightness.light, double scale = 1, bool still = false}) async {
    await tester.pumpWidget(
        themed(child, brightness: b, textScale: scale, reduceMotion: still));
    await rest(tester, 16);
  }

  for (final (name, b, scale) in [
    ('light', Brightness.light, 1.0),
    ('dark', Brightness.dark, 1.0),
    ('light-130', Brightness.light, 1.3),
    ('light-200', Brightness.light, 2.0),
  ]) {
    testWidgets('library $name', (tester) async {
      await setPhone(tester);
      await fakePhone();
      await show(tester, FeedScreen(onOpenSettings: () {}), b: b, scale: scale);
      await snap(tester, 'library-$name');

      // Choose a filter: the chip goes to the front.
      await tester.tap(find.text('Videos'));
      await tester.pump();
      await snap(tester, 'library-$name-chip-0');
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 60));
      await snap(tester, 'library-$name-chip-60');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Videos'));
      await tester.pump(const Duration(milliseconds: 300));
      await tapChip(tester, 'Articles');
      await rest(tester);
      await snap(tester, 'library-$name-articles');
      await tapChip(tester, 'PDFs');
      await tester.pump(const Duration(milliseconds: 400));
      await tapChip(tester, 'Unread');
      await tester.pump(const Duration(milliseconds: 400));
      await tapChip(tester, 'Articles');
      await rest(tester);
      await snap(tester, 'library-$name-filtered');
      await tapChip(tester, 'Unread');
      await tapChip(tester, 'PDFs');
      await rest(tester);

      // Things that need the person, as thin rows above the list.
      Hub.i.waiting = waiting();
      Hub.i.saves = 2;
      Hub.i.version++;
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      Hub.i.notifyListeners();
      await rest(tester);
      await snap(tester, 'library-$name-notices');
      Hub.i.waiting = [];
      Hub.i.saves = 0;

      await tester.tap(find.text('Topics'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 130));
      await snap(tester, 'library-$name-switching');
      await rest(tester);
      await snap(tester, 'library-$name-topics');
    }, skip: skip);
  }

  testWidgets('library with nothing in it', (tester) async {
    await setPhone(tester);
    await fakePhone(fixtures: false);
    await show(tester, FeedScreen(onOpenSettings: () {}));
    await snap(tester, 'library-empty-offline');
    await show(tester, const Scaffold(body: SingleChildScrollView(child: TopicsList())),
        b: Brightness.dark);
    await snap(tester, 'topics-empty-dark');
  }, skip: skip);

  testWidgets('pull to refresh', (tester) async {
    await setPhone(tester);
    await fakePhone();
    var refreshed = 0;
    await show(
        tester,
        Scaffold(
          body: SafeArea(
            child: TallyRefresh(
              onRefresh: () async {
                refreshed++;
                await Future<void>.delayed(const Duration(seconds: 2));
              },
              child: ListView(children: [
                for (var i = 0; i < 30; i++) ListTile(title: Text('Row $i')),
              ]),
            ),
          ),
        ));
    final g = await tester.startGesture(const Offset(200, 300));
    await g.moveBy(const Offset(0, 30));
    await g.moveBy(const Offset(0, 50));
    await tester.pump();
    await snap(tester, 'refresh-1-pulling');
    await g.moveBy(const Offset(0, 120));
    await tester.pump();
    await snap(tester, 'refresh-2-armed');
    await g.up();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 500));
    await snap(tester, 'refresh-3-refreshing');
    expect(refreshed, 1);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 100));
    await snap(tester, 'refresh-4-done');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }, skip: skip);

  /// A stand-in server on this computer that answers from the fixtures, so
  /// the screens that keep nothing on the phone can be drawn too.
  Future<HttpServer> standIn() async {
    final cards = fixtures == null
        ? <dynamic>[]
        : jsonDecode(File('$fixtures/cards.json').readAsStringSync()) as List;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final path = req.uri.path;
      Object? body;
      if (path == '/items') {
        final topic = req.uri.queryParameters['topic'];
        final list =
            cards.where((c) => topic == null || (c as Map)['topic'] == topic).toList();
        body = {'items': list, 'next_cursor': null, 'total': list.length};
      } else if (path == '/topics' && fixtures != null) {
        body = jsonDecode(File('$fixtures/topics.json').readAsStringSync());
      } else if (path == '/collections') {
        body = [
          {'id': 'c1', 'name': 'Reading list', 'count': 3},
          {'id': 'c2', 'name': 'For the team', 'count': 1},
        ];
      } else if (path == '/cleanup') {
        body = {'due': true, 'items': cards.take(4).toList()};
      }
      if (body == null) {
        req.response.statusCode = 404;
      } else {
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode(body));
      }
      await req.response.close();
    });
    return server;
  }

  testWidgets('library with a server', (tester) async {
    await setPhone(tester);
    final blocked = HttpOverrides.current;
    HttpOverrides.global = null; // flutter_test blocks real HTTP by default
    addTearDown(() => HttpOverrides.global = blocked);
    final server = (await tester.runAsync(standIn))!;
    addTearDown(() => server.close(force: true));
    final dir =
        await fakePhone(prefs: {'server_url': 'http://127.0.0.1:${server.port}'});
    // Once a server answers, the app also looks for saves waiting to be
    // sent, which are kept in the app's own folder.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => dir.path);
    await show(tester, FeedScreen(onOpenSettings: () {}));
    await snap(tester, 'online-library');
    await tester.tap(find.text('Topics'));
    await rest(tester, 12);
    await snap(tester, 'online-topics');
    await show(tester, const TopicScreen(topic: 'careers'), b: Brightness.dark);
    await snap(tester, 'online-topic-dark');
    await show(tester, const TopicScreen(topic: 'deep learning'), scale: 1.3);
    await snap(tester, 'online-topic-130');
    await show(tester, const CollectionsScreen());
    await snap(tester, 'online-collections');
    await show(tester, TopicScreen(collection: CollectionRef('c9', 'Empty one', 0)));
    await snap(tester, 'online-collection');
  }, skip: skip);

  for (final (name, b, scale) in [
    ('light', Brightness.light, 1.0),
    ('dark', Brightness.dark, 1.3),
  ]) {
    testWidgets('topic and clean-up $name', (tester) async {
      await setPhone(tester);
      await fakePhone();
      await show(tester, const TopicScreen(topic: 'careers'), b: b, scale: scale);
      await snap(tester, 'topic-$name');
      await show(tester, const CollectionsScreen(), b: b, scale: scale);
      await snap(tester, 'collections-$name');

      await show(tester, CleanupScreen(items: stored('cards.json').take(6).toList()),
          b: b, scale: scale);
      await snap(tester, 'cleanup-$name');
    }, skip: skip);
  }
}
