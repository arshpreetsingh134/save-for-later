// Search and Ask. The first tests always run. The rest draw the screen's
// states to PNG files, and do nothing unless PREVIEW_OUT names a folder:
//   PREVIEW_FIXTURES=/some/library PREVIEW_OUT=/tmp/sfl flutter test test/preview_search_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_for_later/cache.dart';
import 'package:save_for_later/models.dart';
import 'package:save_for_later/screens/search_screen.dart';
import 'package:save_for_later/screens/text_screen.dart';
import 'package:save_for_later/words.dart';

import 'support/render.dart';

const _long =
    'Returns for performance are often superlinear: doing slightly better can '
    'pay off far more than the extra effort suggests [1]. This happens where '
    'results compound, as in growth, or where there are thresholds, as in '
    'winning a contest [1]. To find such work, follow your curiosity into '
    'fields where you can keep learning, e.g. Research or startups [2]. Great '
    'work then comes from choosing an ambitious project and staying with it '
    'for years. Small daily progress adds up faster than it feels [2][3]. It '
    'takes patience.';

void main() {
  group('answerParagraphs', () {
    test('keeps every word, in order', () {
      final parts = answerParagraphs(_long);
      expect(parts.length, greaterThan(1));
      expect(parts.join(' '), _long);
    });

    test('keeps a citation with its sentence, and "e.g." whole', () {
      for (final p in answerParagraphs(_long)) {
        expect(p.startsWith('['), isFalse);
        expect(p.startsWith('Research'), isFalse);
      }
    });

    test('leaves a short answer and given line breaks alone', () {
      expect(answerParagraphs('Yes. It does [1].'), ['Yes. It does [1].']);
      expect(answerParagraphs('One.\n\nTwo.\nThree.'), ['One.', 'Two.', 'Three.']);
      expect(answerParagraphs('  '), isEmpty);
    });
  });

  test('looksLikeQuestion', () {
    expect(looksLikeQuestion('cast iron'), isFalse);
    expect(looksLikeQuestion('cast iron?'), isTrue);
    expect(looksLikeQuestion('how do I season a pan'), isTrue);
  });

  final skip = previewOut == null;

  // Stored files are read with real waits, one after another, and things
  // fade in over a few frames: take turns at both until the screen is still.
  Future<void> rest(WidgetTester tester) async {
    for (var i = 0; i < 14; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.pump(const Duration(seconds: 2));
  }

  group('previews', () {
    setUpAll(loadAppFonts);

    Future<SearchScreenState> show(WidgetTester tester,
        {Brightness b = Brightness.light,
        double scale = 1,
        bool fixtures = true,
        String? topic,
        List<String> recent = const ['cast iron', 'how do I work hard?']}) async {
      await setPhone(tester);
      await tester.runAsync(() => fakePhone(
          fixtures: fixtures,
          prefs: {if (recent.isNotEmpty) 'recent_searches': recent}));
      await tester.pumpWidget(themed(
        brightness: b,
        textScale: scale,
        SearchScreen(topic: topic, onOpenSettings: () {}, onAllTopics: () {}),
      ));
      await rest(tester);
      return tester.state<SearchScreenState>(find.byType(SearchScreen));
    }

    Future<List<Item>> cards(WidgetTester tester) async =>
        (await tester.runAsync(Cache.cards)) ?? [];

    Answer answerFrom(List<Item> items) {
      Item pick(String start) => items.firstWhere(
          (i) => i.displayTitle.startsWith(start),
          orElse: () => items.first);
      final a = pick('Superlinear');
      final b = pick('How to Do Great');
      final c = pick('NASA');
      Map<String, dynamic> cite(int n, Item i, String? quote) => {
            'n': n,
            'item_id': i.id,
            'title': i.displayTitle,
            'source_type': i.sourceType,
            'saved_at': i.raw['saved_at'],
            'thumbnail_asset_id': i.thumbnailAssetId,
            'quote': quote,
            'passage': quote == null
                ? null
                : 'Teachers and coaches implicitly told us the returns were linear. $quote It took me years to see how wrong that is.',
            'content_label': 'ARTICLE TEXT',
          };
      return Answer(
          _long,
          [
            Citation.fromJson(
                cite(1, a,
                    'If your product is only half as good as your competitor’s, you don’t get half as many customers.'),
                0),
            Citation.fromJson(
                cite(2, b, 'The way to figure out what to work on is by working.'), 1),
            Citation.fromJson(cite(3, c, null), 2),
          ],
          true);
    }

    for (final (name, b, scale) in [
      ('light', Brightness.light, 1.0),
      ('dark', Brightness.dark, 1.0),
      ('large', Brightness.light, 1.3),
      ('huge', Brightness.light, 2.0),
    ]) {
      testWidgets('before $name', (tester) async {
        await show(tester, b: b, scale: scale);
        await snap(tester, 'before-$name');
      }, skip: skip);

      testWidgets('answer $name', (tester) async {
        final s = await show(tester, b: b, scale: scale);
        final items = await cards(tester);
        s.debugShow(
            query: 'Where do outsized returns come from?',
            results: items,
            answer: answerFrom(items));
        await rest(tester);
        await snap(tester, 'answer-$name');
        await tester.drag(find.byType(ListView).first, const Offset(0, -520));
        await rest(tester);
        await snap(tester, 'answer-$name-2');
      }, skip: skip);
    }

    testWidgets('before, in a topic', (tester) async {
      await show(tester, topic: 'careers');
      await snap(tester, 'before-topic');
    }, skip: skip);

    testWidgets('before, nothing yet', (tester) async {
      await show(tester, fixtures: false, recent: const []);
      await snap(tester, 'before-empty');
    }, skip: skip);

    for (final b in Brightness.values) {
      testWidgets('asking ${b.name}', (tester) async {
        final s = await show(tester, b: b);
        final items = await cards(tester);
        s.debugShow(
            query: 'Where do outsized returns come from?',
            results: items.take(3).toList(),
            asking: true);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 450));
        await snap(tester, 'asking-${b.name}');
        // The waiting sign runs for as long as the question is open.
        s.debugShow(query: 'returns', results: const []);
        await rest(tester);
      }, skip: skip);

      testWidgets('results ${b.name}', (tester) async {
        final s = await show(tester, b: b);
        final items = await cards(tester);
        final withMatch = [
          for (final (k, i) in items.indexed)
            k == 0
                ? Item.fromJson({
                    ...i.raw,
                    'match': {
                      'parts': [
                        {'text': 'the returns for ', 'hit': false},
                        {'text': 'performance', 'hit': true},
                        {'text': ' are superlinear, in business and beyond', 'hit': false},
                      ]
                    }
                  })
                : i
        ];
        s.debugShow(query: 'performance', results: withMatch);
        await rest(tester);
        await snap(tester, 'results-${b.name}');
      }, skip: skip);
    }

    testWidgets('searching', (tester) async {
      final s = await show(tester);
      s.debugShow(query: 'performance');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      await snap(tester, 'searching');
      await rest(tester);
    }, skip: skip);

    testWidgets('not covered', (tester) async {
      final s = await show(tester);
      final items = await cards(tester);
      s.debugShow(
          query: 'How do I bake sourdough?',
          results: items.take(2).toList(),
          answer: Answer('', const [], false));
      await rest(tester);
      await snap(tester, 'not-covered');
    }, skip: skip);

    testWidgets('answer failed', (tester) async {
      final s = await show(tester);
      final items = await cards(tester);
      s.debugShow(
          query: 'How do I bake sourdough?',
          results: items.take(2).toList(),
          failed: true);
      await rest(tester);
      await snap(tester, 'failed');
    }, skip: skip);

    testWidgets('no match', (tester) async {
      final s = await show(tester);
      s.debugShow(query: 'sourdough', results: const []);
      await rest(tester);
      await snap(tester, 'no-match');
    }, skip: skip);

    testWidgets('offline', (tester) async {
      final s = await show(tester, b: Brightness.dark);
      final items = await cards(tester);
      s.debugShow(
          query: 'work', results: items.take(3).toList(), offline: true);
      await rest(tester);
      await snap(tester, 'offline');
      s.debugShow(query: 'sourdough', results: const [], offline: true);
      await rest(tester);
      await snap(tester, 'offline-no-match');
    }, skip: skip);

    for (final b in Brightness.values) {
      testWidgets('source sheet ${b.name}', (tester) async {
        final s = await show(tester, b: b);
        final items = await cards(tester);
        s.debugShow(
            query: 'Where do outsized returns come from?',
            results: items,
            answer: answerFrom(items));
        await rest(tester);
        await tester.tap(find.textContaining('half as many customers').last);
        await rest(tester);
        await snap(tester, 'source-sheet-${b.name}');
      }, skip: skip);

      testWidgets('full text ${b.name}', (tester) async {
        await setPhone(tester);
        await tester.pumpWidget(themed(
          brightness: b,
          TextScreen(
            title: 'Article text',
            from: 'As read from paulgraham.com on 25 December.',
            quote: 'you don’t get half as many customers',
            backs: 'Source 1 of the answer rests on this sentence.',
            onOpenOriginal: () {},
            parts: [
              ContentPart(
                  'body',
                  'One of the most important things I didn’t understand about the world when I was a child is the degree to which the returns for performance are superlinear.\n\n'
                      'Teachers and coaches implicitly told us the returns were linear. “You get out,” I heard a thousand times, “what you put in.” They meant well, but this is rarely true. If your product is only half as good as your competitor’s, you don’t get half as many customers. You get no customers, and you go out of business.\n\n'
                      'It’s obviously true that the returns for performance are superlinear in business. Some think this is a flaw of capitalism, and that if we changed the rules it would stop being true.',
                  0,
                  null,
                  'ARTICLE TEXT'),
              ContentPart('body',
                  'A second part, to show how headings sit above the text they name.', 1, null, 'PAGE 2'),
            ],
          ),
        ));
        await rest(tester);
        await snap(tester, 'full-text-${b.name}');
      }, skip: skip);
    }
  });
}
