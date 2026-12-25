// Draws the app's own graphics to PNG files, to look at them without a phone.
// Does nothing unless PREVIEW_OUT names a folder:
//   PREVIEW_OUT=/tmp/sfl flutter test test/preview_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_for_later/cover.dart';
import 'package:save_for_later/ink.dart';
import 'package:save_for_later/theme.dart';

import 'support/render.dart';

void main() {
  final skip = previewOut == null ? 'PREVIEW_OUT not set' : null;

  setUpAll(loadAppFonts);

  for (final b in Brightness.values) {
    testWidgets('graphics ${b.name}', (tester) async {
      await setPhone(tester, size: const Size(900, 1500));
      const kinds = [
        'article', 'note', 'tweet', 'youtube', 'video', 'instagram_reel',
        'instagram_post', 'pdf', 'image' //
      ];
      await tester.pumpWidget(themed(
        brightness: b,
        Builder(
          builder: (context) => Scaffold(
            body: ListView(padding: const EdgeInsets.all(16), children: [
              Wrap(spacing: 12, runSpacing: 12, children: [
                for (final a in Art.values)
                  Column(children: [
                    InkArt(a, height: 144, animate: false),
                    Text(a.name, style: context.text.labelSmall),
                  ]),
              ]),
              const SizedBox(height: 16),
              Wrap(spacing: 16, children: [
                for (final k in kinds)
                  KindGlyph(k, size: 32, color: context.colors.onSurface),
                const InkCheck(size: 32, animate: false),
              ]),
              const SizedBox(height: 16),
              Wrap(spacing: 12, runSpacing: 12, children: [
                for (final (i, k) in kinds.indexed)
                  SizedBox(
                      width: 56,
                      height: 56,
                      child: Cover(id: 'small$i', kind: k, topic: i.isEven ? 'careers' : null)),
              ]),
              const SizedBox(height: 16),
              Wrap(spacing: 12, runSpacing: 12, children: [
                for (final (i, k) in kinds.indexed)
                  SizedBox(
                      width: 270,
                      height: 170,
                      child: Cover(
                          id: 'big$i',
                          kind: k,
                          radius: 20,
                          topic: const ['careers', 'ai', 'nasa', null][i % 4])),
              ]),
            ]),
          ),
        ),
      ));
      await tester.pump(const Duration(seconds: 2));
      await snap(tester, 'graphics-${b.name}');
    }, skip: skip != null);
  }
}
