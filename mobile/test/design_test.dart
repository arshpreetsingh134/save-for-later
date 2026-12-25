// The parts of the redesign that can be checked without a phone: the words
// of the end screen, covers that never change, and the Today deck, where
// every gesture must have a button that does the same.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_for_later/actions.dart';
import 'package:save_for_later/cover.dart';
import 'package:save_for_later/deck.dart';
import 'package:save_for_later/ink.dart';
import 'package:save_for_later/models.dart';
import 'package:save_for_later/theme.dart';
import 'package:save_for_later/words.dart';

import 'support/render.dart';

Item _item(String id, String title) => Item.fromJson({
      'id': id,
      'source_type': 'article',
      'status': 'ready',
      'title': title,
      'topic': 'careers',
      'saved_at': DateTime.now().toIso8601String(),
      'card': {
        'gist': 'A short gist about $title, long enough to take a line or two.',
        'key_points': [],
        'steps': [],
        'read_time_s': 50,
      },
    });

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
}

void main() {
  group('the end of the day, in words', () {
    test('says what happened, with no score to beat', () {
      expect(recapLine(read: 4, later: 1, archived: 0, seconds: 220),
          '4 cards read, 1 for later · about 4 minutes');
      expect(recapLine(read: 1, later: 0, archived: 0, seconds: 40),
          '1 card read · about 1 minute');
      expect(recapLine(read: 0, later: 2, archived: 3, seconds: 0),
          '2 for later, 3 archived');
      for (final line in [
        recapLine(read: 5, later: 0, archived: 0, seconds: 300),
        nextBatchLine(five: true, notify: true, time: '8:30 am'),
        todayPlace(index: 1, total: 5),
      ]) {
        expect(line.toLowerCase(), isNot(contains('streak')));
        expect(line.toLowerCase(), isNot(contains('unread')));
        expect(line.toLowerCase(), isNot(contains('behind')));
      }
    });

    test('names topics once each', () {
      expect(recapTopics(['careers', 'ai', 'careers', '']), 'Careers and AI');
      expect(recapTopics(['a', 'b', 'c', 'd']), 'A, B, C and more');
      expect(recapTopics([]), '');
    });

    test('topics are spelled the way people write them', () {
      expect(topicName('nasa'), 'NASA');
      expect(topicName('ai'), 'AI');
      expect(topicName('ai agents'), 'AI agents');
      expect(topicName('deep learning'), 'Deep learning');
      expect(topicName('nasa missions'), 'NASA missions');
      expect(topicName('state of the art'), 'State of the art');
      expect(topicName('ios'), 'iOS');
      expect(topicName('x'), 'X');
      expect(topicName(''), '');
      expect(recapTopics(['nasa', 'careers']), 'NASA and Careers');
    });

    test('place on Today', () {
      expect(todayPlace(index: 1, total: 5), '2 of 5');
      expect(todayPlace(index: 5, total: 5, extra: true), 'One more');
    });
  });

  group('messages', () {
    testWidgets('Later can be undone or changed from its message',
        (tester) async {
      await setPhone(tester);
      final taps = <String>[];
      await tester.pumpWidget(MaterialApp(
          scaffoldMessengerKey: messengerKey, home: const Scaffold()));
      say('Back Fri 1 January · First card',
          action: 'Undo',
          onAction: () => taps.add('undo'),
          more: 'Change',
          onMore: () => taps.add('change'));
      await tester.pumpAndSettle();
      expect(find.text('Undo'), findsOneWidget);
      expect(find.text('Change'), findsOneWidget);
      expect(tester.getSize(find.widgetWithText(TextButton, 'Undo')).height,
          greaterThanOrEqualTo(48));
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(taps, ['undo']);
      expect(find.text('Undo'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('covers', () {
    test('a card always gets the same cover, and its own', () {
      expect(stableHash('abc'), stableHash('abc'));
      expect(stableHash('abc'), isNot(stableHash('abd')));
      // Known value: the hash must not drift between versions or phones.
      expect(stableHash(''), 0x811c9dc5);
      expect(Cover.hueOf('id-1', 'article', 'careers'),
          Cover.hueOf('id-1', 'article', 'careers'));
      // Cards of one topic stay close in hue.
      final a = Cover.hueOf('id-1', 'article', 'careers');
      final b = Cover.hueOf('id-2', 'pdf', 'careers');
      final gap = (a - b).abs();
      expect(gap > 180 ? 360 - gap : gap, lessThanOrEqualTo(56));
    });

    test('every kind has a glyph of its own', () {
      const kinds = [
        'article', 'note', 'tweet', 'youtube', 'video', 'instagram_reel',
        'instagram_post', 'pdf', 'image' //
      ];
      final seen = <Path>{};
      for (final k in kinds) {
        expect(kindPath(k).computeMetrics().isNotEmpty, isTrue, reason: k);
        expect(seen.add(kindPath(k)), isTrue, reason: k);
      }
    });

    test('a drawing can be drawn part of the way', () {
      final whole = svgPath('M0 0h100');
      final half = drawnPart(whole, 0.5);
      expect(half.getBounds().width, closeTo(50, 0.5));
      expect(drawnPart(whole, 0).computeMetrics().isEmpty, isTrue);
    });
  });

  group('colours', () {
    test('text pairs meet WCAG AA in both themes', () {
      for (final c in [lightScheme, darkScheme]) {
        final x = c.brightness == Brightness.light ? SflColors.light : SflColors.dark;
        for (final (name, fg, bg) in [
          ('text', c.onSurface, c.surface),
          ('secondary', c.onSurfaceVariant, c.surface),
          ('secondary on card', c.onSurfaceVariant, x.card),
          ('secondary on box', c.onSurfaceVariant, c.surfaceContainerHigh),
          ('button', c.onPrimary, c.primary),
          ('link', c.primary, c.surface),
          ('link on card', c.primary, x.card),
          ('tag', c.onPrimaryContainer, c.primaryContainer),
          ('amber tag', c.onTertiaryContainer, c.tertiaryContainer),
          ('error', c.error, c.surface),
          ('message', c.onInverseSurface, c.inverseSurface),
          ('message action', c.inversePrimary, c.inverseSurface),
        ]) {
          expect(_contrast(fg, bg), greaterThanOrEqualTo(4.5),
              reason: '$name, ${c.brightness.name}');
        }
      }
    });
  });

  group('the Today deck', () {
    late List<(Item, Deal)> dealt;
    late List<Item> read;
    final key = GlobalKey<DeckState>();

    Future<void> pump(WidgetTester tester, List<Item> items,
        {bool reduceMotion = false}) async {
      await setPhone(tester);
      await tester.pumpWidget(themed(
        reduceMotion: reduceMotion,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Deck(
              key: key,
              items: items,
              place: '1 of ${items.length}',
              onRead: (i, _) => read.add(i),
              onDeal: (i, what) => dealt.add((i, what)),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 600));
    }

    setUp(() {
      dealt = [];
      read = [];
    });

    /// Let a fly-out or a spring run its course.
    Future<void> rest(WidgetTester tester) async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    final cards = [_item('a', 'First card'), _item('b', 'Second card'), _item('c', 'Third')];

    testWidgets('drag right is Done, drag left is Later, tap is Read',
        (tester) async {
      await pump(tester, cards);
      await tester.drag(find.text('First card'), const Offset(260, 0));
      await rest(tester);
      expect(dealt.single.$1.id, 'a');
      expect(dealt.single.$2, Deal.done);

      await pump(tester, cards.sublist(1));
      await tester.drag(find.text('Second card'), const Offset(-260, 0));
      await rest(tester);
      expect(dealt.last.$1.id, 'b');
      expect(dealt.last.$2, Deal.later);

      await pump(tester, cards.sublist(2));
      await tester.tap(find.text('Third'));
      expect(read.single.id, 'c');
      await rest(tester);
    });

    testWidgets('a small drag springs back and deals nothing', (tester) async {
      await pump(tester, cards);
      await tester.drag(find.text('First card'), const Offset(60, 0));
      await rest(tester);
      expect(dealt, isEmpty);
      expect(read, isEmpty);
    });

    testWidgets('the buttons\' way in does the same as each drag',
        (tester) async {
      for (final what in [Deal.done, Deal.later, Deal.archive]) {
        await pump(tester, cards);
        key.currentState!.send(what);
        await rest(tester);
        expect(dealt.last.$1.id, 'a');
        expect(dealt.last.$2, what);
        await rest(tester);
      }
    });

    testWidgets('with reduced motion a deal is immediate', (tester) async {
      await pump(tester, cards, reduceMotion: true);
      key.currentState!.send(Deal.done);
      await tester.pump();
      expect(dealt.single.$2, Deal.done);
      await rest(tester);
    });

    testWidgets('TalkBack gets the card as one button with three actions',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, cards);
      final node = tester.getSemantics(find.bySemanticsLabel(RegExp('Card 1 of 3')));
      final data = node.getSemanticsData();
      expect(data.customSemanticsActionIds, hasLength(3));
      expect(find.bySemanticsLabel(RegExp('Second card')), findsNothing);
      handle.dispose();
    });

    testWidgets('survives very large text without overflowing', (tester) async {
      await setPhone(tester, size: const Size(360, 640));
      await tester.pumpWidget(themed(
        textScale: 2,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Deck(
                items: cards,
                place: '1 of 3',
                onRead: (_, _) {},
                onDeal: (_, _) {}),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
    });
  });
}
