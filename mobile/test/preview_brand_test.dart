// Draws the brand, first run, waiting, settings and share screens to PNG
// files, to look at them without a phone. Does nothing unless PREVIEW_OUT
// names a folder:
//   PREVIEW_OUT=/tmp/sfl flutter test test/preview_brand_test.dart
//
// With BRAND_ICONS=1 it also redraws the launcher's PNG icons from the app
// mark into android/app/src/main/res/mipmap-*/ic_launcher.png (or under
// BRAND_ICONS_OUT, if that names another res folder):
//   BRAND_ICONS=1 flutter test test/preview_brand_test.dart --plain-name "launcher icons"
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_for_later/brand.dart';
import 'package:save_for_later/models.dart';
import 'package:save_for_later/screens/settings_screen.dart';
import 'package:save_for_later/screens/setup_screens.dart';
import 'package:save_for_later/screens/waiting_screen.dart';
import 'package:save_for_later/share.dart';
import 'package:save_for_later/tally.dart';

import 'support/render.dart';

Item _item(String type, String status, {String? error, String? retryAt, String? url}) =>
    Item.fromJson({
      'id': 'preview-$type-$status',
      'source_type': type,
      'status': status,
      'source_url': url ?? 'https://www.instagram.com/p/abc/',
      'saved_at': DateTime.now().subtract(const Duration(hours: 3)).toIso8601String(),
      'error': error,
      'retry_at': retryAt,
      'job': {
        'attempts': 2,
        'max_attempts': 3,
        'last_tried_at': DateTime.now().subtract(const Duration(hours: 1)).toIso8601String(),
      },
    });

/// Let the drawings draw: time has to pass over several frames.
Future<void> _run(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  final skip = previewOut == null;
  final icons = Platform.environment['BRAND_ICONS'] == '1';

  setUpAll(loadAppFonts);

  late Directory dir;
  setUp(() async {
    // The queue asks the phone where to keep its files.
    dir = Directory.systemTemp.createTempSync('sfl_brand');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => dir.path);
  });

  testWidgets('launcher icons', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RepaintBoundary(
          key: key,
          // The mark takes 5/6 of the old square icon, as launchers expect.
          child: const SizedBox(
              width: 192,
              height: 192,
              child: Padding(padding: EdgeInsets.all(16), child: AppMark(size: 160))),
        ),
      ),
    ));
    await settle(tester);
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final res = Platform.environment['BRAND_ICONS_OUT'] ?? 'android/app/src/main/res';
    await tester.runAsync(() async {
      for (final (name, px) in [
        ('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192) //
      ]) {
        final image = await boundary.toImage(pixelRatio: px / 192);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$res/mipmap-$name/ic_launcher.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      }
    });
  }, skip: !icons);

  for (final b in Brightness.values) {
    testWidgets('brand ${b.name}', (tester) async {
      await setPhone(tester);
      await fakePhone(fixtures: false);
      await tester.pumpWidget(themed(
        brightness: b,
        Scaffold(
          body: SafeArea(
            child: ListView(padding: const EdgeInsets.all(24), children: const [
              Wrap(spacing: 16, runSpacing: 16, crossAxisAlignment: WrapCrossAlignment.end, children: [
                AppMark(size: 96),
                AppMark(size: 48),
                AppMark(size: 24),
                BrandTally(height: 40),
              ]),
              SizedBox(height: 24),
              Wordmark(height: 28),
              SizedBox(height: 16),
              Wordmark(height: 44),
            ]),
          ),
        ),
      ));
      await settle(tester);
      await snap(tester, 'brand-${b.name}');

      // The first frame Flutter draws after Android's splash.
      await tester.pumpWidget(themed(
        brightness: b,
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(platformBrightness: b),
            child: const SplashHandoff(
                key: ValueKey('splash'),
                child: Scaffold(body: Center(child: Text('The app')))),
          ),
        ),
      ));
      await snap(tester, 'splash-${b.name}');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      // Once it has faded it is out of the tree altogether.
      expect(
          find.byWidgetPredicate(
              (w) => w is CustomPaint && w.painter is TallyPainter),
          findsNothing);
      expect(find.text('The app'), findsOneWidget);
    }, skip: skip);
  }

  for (final (name, b, scale) in [
    ('light', Brightness.light, 1.0),
    ('dark', Brightness.dark, 1.0),
    ('light-130', Brightness.light, 1.3),
    ('light-200', Brightness.light, 2.0),
  ]) {
    testWidgets('first run $name', (tester) async {
      await setPhone(tester);
      await fakePhone(fixtures: false, prefs: {'server_url': '', 'token': '', 'setup_done': false});
      await tester.pumpWidget(themed(
          brightness: b, textScale: scale, SetupFlow(onDone: () {})));
      await _run(tester);
      await snap(tester, 'setup-0-$name');
      await tester.pumpWidget(const SizedBox());

      // Already connected: starts at "pick your moment".
      await fakePhone(fixtures: false, prefs: {'setup_done': false});
      await tester.pumpWidget(themed(
          brightness: b, textScale: scale, SetupFlow(key: UniqueKey(), onDone: () {})));
      await _run(tester);
      await snap(tester, 'setup-2-$name');
      await tester.tap(find.textContaining('No reminder'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      await snap(tester, 'setup-2to3-$name');
      await _run(tester);
      await snap(tester, 'setup-3-$name');
      await tester.pumpWidget(const SizedBox());
    }, skip: skip);

    testWidgets('waiting $name', (tester) async {
      await setPhone(tester);
      await fakePhone(fixtures: false);
      final states = {
        'screenshots': _item('instagram_post', 'needs_capture',
            error: 'Instagram download failed: login required'),
        'making': _item('article', 'queued', url: 'https://example.com/a-long-read'),
        'paused': _item('instagram_reel', 'needs_capture',
            error: 'Instagram paused until 2026-12-26T03:00 UTC',
            retryAt: DateTime.now().add(const Duration(hours: 5)).toIso8601String()),
        'unreadable': _item('article', 'failed',
            error: 'could not extract readable text', url: 'https://example.com/paywalled'),
      };
      for (final e in states.entries) {
        await tester.pumpWidget(themed(
            brightness: b,
            textScale: scale,
            WaitingScreen(key: ValueKey(e.key), item: e.value)));
        await _run(tester);
        await snap(tester, 'waiting-${e.key}-$name');
      }
      await tester.pumpWidget(themed(
          brightness: b,
          textScale: scale,
          OrderScreen(paths: const ['/none/1.png', '/none/2.png', '/none/3.png'], sorted: true)));
      await _run(tester);
      await snap(tester, 'waiting-order-$name');
      await tester.pumpWidget(const SizedBox());
    }, skip: skip);

    testWidgets('settings $name', (tester) async {
      await setPhone(tester);
      await fakePhone(fixtures: false);
      await tester.pumpWidget(
          themed(brightness: b, textScale: scale, const SettingsScreen()));
      await settle(tester);
      await snap(tester, 'settings-$name');
      await tester.drag(find.byType(ListView), const Offset(0, -900));
      await _run(tester);
      await snap(tester, 'settings-end-$name');

      await tester.pumpWidget(themed(
          brightness: b, textScale: scale, const WaitingToSendScreen()));
      await settle(tester);
      await _run(tester);
      await snap(tester, 'tosend-$name');

      await tester.pumpWidget(
          themed(brightness: b, textScale: scale, const ServerScreen()));
      await settle(tester);
      await snap(tester, 'server-$name');
      await tester.pumpWidget(const SizedBox());
    }, skip: skip);

    testWidgets('share $name', (tester) async {
      await setPhone(tester);
      await fakePhone(fixtures: false);
      // Over somebody else's app: a busy page behind it.
      Widget over(Widget overlay) => themed(
          brightness: b,
          textScale: scale,
          Stack(fit: StackFit.expand, children: [
            ColoredBox(
                color: b == Brightness.dark
                    ? const Color(0xFF101418)
                    : const Color(0xFFE9EEF3)),
            overlay,
          ]));
      await tester.pumpWidget(over(shareOverlayPreview()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await snap(tester, 'share-saved-entering-$name');
      await _run(tester);
      await snap(tester, 'share-saved-$name');

      await tester.pumpWidget(over(KeyedSubtree(
          key: const ValueKey('dup'),
          child: shareOverlayPreview(
              title: 'You already have this',
              line: 'It’s in today’s five',
              action: 'Open',
              icon: Icons.refresh))));
      await tester.pump();
      await _run(tester);
      await snap(tester, 'share-duplicate-$name');

      await tester.pumpWidget(over(KeyedSubtree(
          key: const ValueKey('choose'),
          child: shareOverlayPreview(choices: [
            _item('instagram_post', 'needs_capture'),
            _item('tweet', 'needs_capture', url: 'https://x.com/a/status/1'),
          ]))));
      await _run(tester);
      await snap(tester, 'share-chooser-$name');
      await tester.pumpWidget(const SizedBox());
    }, skip: skip);
  }
}
