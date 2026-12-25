// Draws Today, its end and an open card to PNG files. Does nothing unless
// PREVIEW_OUT names a folder (and PREVIEW_FIXTURES a stored library).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_for_later/hub.dart';
import 'package:save_for_later/models.dart';
import 'package:save_for_later/screens/card_screen.dart';
import 'package:save_for_later/screens/digest_screen.dart';

import 'support/render.dart';

Future<void> _library(WidgetTester tester,
    {int done = 0, bool all = false, bool pictures = false}) async {
  final dir = await fakePhone();
  final f = File('${dir.path}/today.json');
  final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
  if (pictures) {
    // A day of cards that have pictures of their own.
    final full = jsonDecode(File(
            '${Platform.environment['PREVIEW_FIXTURES']}/items_full.json')
        .readAsStringSync()) as Map<String, dynamic>;
    j['items'] = [
      for (final v in full.values)
        if ((v as Map)['thumbnail_asset_id'] != null) v
    ].take(5).toList();
  }
  final items = (j['items'] as List).cast<Map<String, dynamic>>();
  final now = DateTime.now().toIso8601String();
  for (final (k, i) in items.indexed) {
    i['snoozed_until'] = null;
    i['returns_on'] = null;
    i['read_at'] = all || k < done ? now : null;
  }
  final batch = TodayBatch.fromJson({...j, 'date': dayString(DateTime.now())});
  Hub.i
    ..batch = batch
    ..extras = []
    ..loaded = true
    ..offline = false
    ..moreToRead = all ? true : null;
}

void main() {
  final skip = previewOut == null || Platform.environment['PREVIEW_FIXTURES'] == null;

  setUpAll(loadAppFonts);

  for (final (name, b, scale) in [
    ('light', Brightness.light, 1.0),
    ('dark', Brightness.dark, 1.0),
    ('large', Brightness.light, 1.3),
    ('huge', Brightness.light, 2.0),
  ]) {
    testWidgets('today $name', (tester) async {
      await setPhone(tester);
      await _library(tester, done: 1);
      await tester.pumpWidget(themed(
          brightness: b,
          textScale: scale,
          DigestScreen(onOpenSettings: () {}, onOpenLibrary: () {})));
      await settle(tester);
      await snap(tester, 'today-$name');
    }, skip: skip);

    testWidgets('today pictures $name', (tester) async {
      await setPhone(tester);
      await _library(tester, pictures: true);
      await tester.pumpWidget(themed(
          brightness: b,
          textScale: scale,
          DigestScreen(onOpenSettings: () {}, onOpenLibrary: () {})));
      await settle(tester);
      await snap(tester, 'today-pictures-$name');
    }, skip: skip);

    testWidgets('today end $name', (tester) async {
      await setPhone(tester);
      await _library(tester, all: true);
      await tester.pumpWidget(themed(
          brightness: b,
          textScale: scale,
          DigestScreen(onOpenSettings: () {}, onOpenLibrary: () {})));
      await settle(tester);
      await tester.pump(const Duration(seconds: 3));
      await snap(tester, 'end-$name');
    }, skip: skip);

    testWidgets('card $name', (tester) async {
      await setPhone(tester);
      await _library(tester, done: 1);
      final full = jsonDecode(File(
              '${Platform.environment['PREVIEW_FIXTURES']}/items_full.json')
          .readAsStringSync()) as Map<String, dynamic>;
      final items = [
        for (final v in full.values) Item.fromJson(v as Map<String, dynamic>)
      ];
      final reel = items.firstWhere((i) => i.sourceType == 'instagram_reel');
      await tester.pumpWidget(themed(
          brightness: b, textScale: scale, CardScreen(item: reel)));
      await settle(tester);
      await snap(tester, 'card-$name');
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -520));
      await settle(tester);
      await snap(tester, 'card-$name-2');
      final steps = items.where((i) => (i.card?.steps ?? []).isNotEmpty);
      if (steps.isNotEmpty && scale == 1.0) {
        await tester.pumpWidget(themed(
            brightness: b,
            textScale: scale,
            CardScreen(key: const ValueKey('s'), item: steps.first)));
        await settle(tester);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -420));
        await settle(tester);
        await snap(tester, 'card-steps-$name');
      }
    }, skip: skip);
  }
}
