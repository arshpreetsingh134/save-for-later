// Helpers for drawing widgets to PNG files on the computer, without a phone.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:save_for_later/cache.dart';
import 'package:save_for_later/settings.dart';
import 'package:save_for_later/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where previews go, or null when none were asked for:
///   PREVIEW_OUT=/some/folder flutter test test/preview_test.dart
String? get previewOut => Platform.environment['PREVIEW_OUT'];

Future<void> loadAppFonts() async {
  for (final (family, file) in [
    ('Schibsted Grotesk', 'assets/fonts/SchibstedGrotesk.ttf'),
    ('Atkinson Hyperlegible Next', 'assets/fonts/AtkinsonHyperlegibleNext.ttf'),
  ]) {
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(File(file).readAsBytesSync())));
    await loader.load();
  }
  final icons = File(
      '${Platform.environment['FLUTTER_ROOT'] ?? ''}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await loader.load();
  }
}

final _shot = GlobalKey();

/// The app's theme around [child], on a surface of [size].
Widget themed(Widget child,
        {Brightness brightness = Brightness.light,
        double textScale = 1,
        bool reduceMotion = false}) =>
    RepaintBoundary(
      key: _shot,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appTheme(brightness),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                disableAnimations: reduceMotion),
            child: child,
          ),
        ),
      ),
    );

Future<void> setPhone(WidgetTester tester,
    {Size size = const Size(411, 914)}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

/// Write what is on screen to `$PREVIEW_OUT/[name].png`.
Future<void> snap(WidgetTester tester, String name) async {
  final out = previewOut;
  if (out == null) return;
  final boundary =
      _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(out).createSync(recursive: true);
    File('$out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// A phone that has been set up, with nothing on it or with the library in
/// `$PREVIEW_FIXTURES` (cards.json, today.json, topics.json, waiting.json and
/// media/, in the shapes lib/cache.dart keeps). No server answers in tests,
/// so screens show what is stored and say they are offline.
Future<Directory> fakePhone({bool fixtures = true, Map<String, Object> prefs = const {}}) async {
  SharedPreferences.setMockInitialValues({
    'server_url': 'http://127.0.0.1:9',
    'token': 'test',
    'setup_done': true,
    ...prefs,
  });
  await Settings.load();
  final dir = Directory.systemTemp.createTempSync('sfl_preview');
  final from = Platform.environment['PREVIEW_FIXTURES'];
  if (fixtures && from != null) {
    for (final f in Directory(from).listSync(recursive: true).whereType<File>()) {
      final to = File('${dir.path}${f.path.substring(from.length)}');
      to.parent.createSync(recursive: true);
      f.copySync(to.path);
    }
  }
  Cache.useDir(dir);
  return dir;
}

/// Let real file reads (stored pictures) finish, then draw a frame. Several
/// short rounds: a picture is found, read and decoded in separate steps.
Future<void> settle(WidgetTester tester, [int rounds = 10]) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 250));
  }
  await tester.pump(const Duration(seconds: 1));
}
