import 'dart:async';
import 'dart:io';

import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'background.dart';
import 'cache.dart';
import 'events.dart';
import 'ink.dart';
import 'models.dart';
import 'motion.dart';
import 'queue.dart';
import 'settings.dart';
import 'theme.dart';
import 'widgets.dart';
import 'words.dart';

/// What runs inside the see-through share activity: write the share to the
/// queue, show "Saved" over the app the person came from, and leave.
Future<void> runShare() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Settings.load();
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    color: Colors.transparent,
    theme: appTheme(Brightness.light),
    darkTheme: appTheme(Brightness.dark),
    themeMode: switch (Settings.themeMode.value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    },
    home: const _ShareOverlay(),
  ));
}

// The confirmation floats over other apps, so it is always dark: warm
// stone, with the one accent for the tick and the action.
const _bg = Stone.s800;
const _title = Stone.s100;
const _line = Stone.s300;
const _accent = Indigo.i300;
const _circle = Stone.s700;

class _Said {
  final IconData icon;
  final String title;
  final String? line;
  final String? action; // Undo, Connect, Open
  const _Said(this.icon, this.title, this.line, [this.action]);
}

/// The confirmation or the chooser as they look, with nothing shared and
/// nothing saved. For drawing them in tests.
@visibleForTesting
Widget shareOverlayPreview(
        {String title = 'Saved',
        String? line = 'Ready to read in a minute or two',
        String? action = 'Undo',
        IconData icon = Icons.check,
        List<Item>? choices}) =>
    _ShareOverlay(
        preview: _Said(icon, title, line, action), previewChoices: choices);

class _ShareOverlay extends StatefulWidget {
  final _Said? preview;
  final List<Item>? previewChoices;
  const _ShareOverlay({this.preview, this.previewChoices});

  @override
  State<_ShareOverlay> createState() => _ShareOverlayState();
}

class _ShareOverlayState extends State<_ShareOverlay>
    with SingleTickerProviderStateMixin {
  /// How far in the confirmation is: 0 away, 1 in place. Sprung on the way
  /// in, so it may pass 1 by a hair.
  late final _in = AnimationController.unbounded(vsync: this, value: 0);
  List<Item>? _choices;
  Completer<(bool, String?)>? _choice;
  List<String> _files = [];
  bool _recording = false;

  _Said? _said;
  bool _visible = false;
  bool _changedOnce = false;
  String? _entryId;
  String? _openId;
  Map<String, dynamic>? _answer;
  bool _strip = false;
  bool _closing = false;
  final _launched = DateTime.now();

  /// Shares that arrived while this screen was still up (a second share
  /// within a few seconds lands on the same activity).
  final _more = <List<SharedMediaFile>>[];
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    if (widget.preview != null) {
      _choices = widget.previewChoices;
      if (_choices == null) {
        WidgetsBinding.instance
            .addPostFrameCallback((_) => _show(widget.preview!));
      }
      return;
    }
    _sub = ReceiveSharingIntent.instance.getMediaStream().listen((shared) {
      if (shared.isNotEmpty) _more.add(shared);
    }, onError: (_) {});
    _run();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _in.dispose();
    super.dispose();
  }

  void _appear() {
    if (Motion.reduced(context)) {
      _in.animateTo(1, duration: Motion.fast, curve: Motion.enter);
    } else {
      _in.animateWith(SpringSimulation(Motion.settle, _in.value, 1, 0));
    }
  }

  Future<void> _run() async {
    try {
      var shared = await ReceiveSharingIntent.instance.getInitialMedia();
      while (true) {
        await _save(shared);
        ReceiveSharingIntent.instance.reset();
        if (_more.isEmpty) break;
        // Start afresh for the next one.
        shared = _more.removeAt(0);
        _changedOnce = false;
        _entryId = _openId = null;
        _answer = null;
        _strip = false;
      }
    } catch (e, st) {
      // Nothing usable was shared; just leave.
      debugPrint('share failed: $e\n$st');
    }
    await _close();
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    if (mounted) {
      setState(() => _visible = false);
      await _in.animateTo(0, duration: Motion.fast, curve: Motion.exit);
    }
    await SystemNavigator.pop();
  }

  Future<void> _save(List<SharedMediaFile> shared) async {
    final texts = <String>[];
    final files = <SharedMediaFile>[];
    for (final s in shared) {
      if (s.type == SharedMediaType.text || s.type == SharedMediaType.url) {
        if (s.path.trim().isNotEmpty) texts.add(s.path.trim());
      } else {
        files.add(s);
      }
    }
    bool ok(SharedMediaFile f) {
      final m = f.mimeType ?? '';
      final p = f.path.toLowerCase();
      return f.type == SharedMediaType.image ||
          f.type == SharedMediaType.video ||
          m.startsWith('image/') ||
          m.startsWith('video/') ||
          m == 'application/pdf' ||
          p.endsWith('.pdf');
    }

    if (texts.isEmpty && (files.isEmpty || !files.every(ok))) {
      await _show(const _Said(Icons.close, 'This kind of file can’t be saved',
          'Links, text, pictures, videos and PDFs can'));
      await Future.delayed(const Duration(milliseconds: 2200));
      return;
    }

    bool media(SharedMediaFile f) =>
        f.type == SharedMediaType.image ||
        f.type == SharedMediaType.video ||
        (f.mimeType?.startsWith('image/') ?? false) ||
        (f.mimeType?.startsWith('video/') ?? false);
    bool video(SharedMediaFile f) =>
        f.type == SharedMediaType.video ||
        (f.mimeType?.startsWith('video/') ?? false);

    // Screenshots in the order they were taken: a shuffled how-to is the
    // costliest mistake a card can make.
    var paths = files.map((f) => f.path).toList();
    final pictures = files.isNotEmpty && files.every(media);
    if (pictures && files.length > 1) paths = inOrderTaken(paths);

    // Pictures or a recording may be what a waiting post needs.
    String? attachTo;
    if (texts.isEmpty && pictures) {
      final waiting = await Cache.waiting();
      if (waiting.isNotEmpty && mounted) {
        _choice = Completer();
        setState(() {
          _choices = waiting;
          _files = paths;
          _recording = files.length == 1 && video(files.first);
        });
        _refreshWaiting();
        final (go, id) = await _choice!.future;
        if (mounted) setState(() => _choices = null);
        if (!go) return; // cancelled: nothing is saved
        attachTo = id;
      }
    }

    for (final t in texts) {
      _entryId = await ShareQueue.enqueueText(t);
    }
    if (paths.isNotEmpty) {
      _entryId = await ShareQueue.enqueueFiles(paths, attachTo: attachTo);
    }

    _strip = attachTo != null && paths.length > 1 && !_recording;
    _files = paths;
    await _show(!Settings.isConfigured
        ? const _Said(Icons.smartphone, 'Saved on this phone',
            'Connect your server to turn it into a card', 'Connect')
        : attachTo != null
            ? const _Said(
                Icons.check, 'Added to the post', 'Making the card now', 'Undo')
            : const _Said(Icons.check, 'Saved',
                'Ready to read in a minute or two', 'Undo'));
    // Counted from the moment it is on screen, however long starting took.
    final started = DateTime.now();
    Events.log('save',
        origin: 'share',
        extra: {'ms': started.difference(_launched).inMilliseconds});

    // A link or text is sent from here straight away, with a short limit.
    // Pictures, videos and PDFs are left to the background task.
    if (texts.length == 1 && paths.isEmpty && Settings.isConfigured) {
      final id = _entryId!;
      unawaited(ShareQueue.sendNow(id).then((answer) {
        if (!mounted || _closing) return;
        _answer = answer;
        if (answer == null) {
          _change(const _Said(Icons.smartphone, 'Saved on this phone',
              'Sends when your server is back', 'Undo'));
        } else if (answer['duplicate'] == true) {
          _openId = '${answer['id']}';
          _change(_duplicate(answer));
        }
      }));
    }
    try {
      await Background.scheduleFlush(delay: const Duration(seconds: 3));
    } catch (_) {
      // The app sends the queue the next time it is opened.
    }
    final stay = Duration(milliseconds: _strip ? 2500 : 1200);
    final talkBack = mounted && MediaQuery.accessibleNavigationOf(context);
    final left = stay - DateTime.now().difference(started);
    if (talkBack) {
      await Completer<void>().future; // stays until dismissed
    } else if (!left.isNegative) {
      await Future.delayed(left);
    }
  }

  /// A4: what to say when this link was saved before.
  _Said _duplicate(Map<String, dynamic> a) {
    final status = '${a['status']}';
    if (a['returns_on'] != null) {
      return const _Said(Icons.refresh, 'You already have this',
          'It’ll be in tomorrow’s five', 'Open');
    }
    if (a['in_today'] == true) {
      return const _Said(Icons.refresh, 'You already have this',
          'It’s in today’s five', 'Open');
    }
    if (status == 'queued' || status == 'processing') {
      return const _Said(Icons.refresh, 'Already on its way',
          'Your card is still being made');
    }
    if (status == 'needs_capture') {
      return const _Said(Icons.refresh, 'You already have this',
          'It needs screenshots', 'Open');
    }
    final saved = DateTime.tryParse('${a['saved_at']}')?.toLocal();
    return _Said(
        Icons.refresh,
        'You already have this',
        saved == null ? null : 'Saved ${longDate(saved, DateTime.now())}',
        'Open');
  }

  Future<void> _show(_Said said) async {
    if (!mounted) return;
    final fresh = !_visible;
    setState(() {
      _said = said;
      _visible = true;
    });
    if (fresh) {
      _appear();
      if (said.icon == Icons.check) HapticFeedback.lightImpact();
    }
    SemanticsService.sendAnnouncement(
        View.of(context), '${said.title} to Save for Later', TextDirection.ltr);
    await WidgetsBinding.instance.endOfFrame;
  }

  /// The text changes at most once after it is first shown.
  void _change(_Said said) {
    if (_changedOnce) return;
    _changedOnce = true;
    setState(() => _said = said);
  }

  Future<void> _refreshWaiting() async {
    if (!Settings.isConfigured) return;
    try {
      final api = Api(timeout: const Duration(seconds: 4));
      final fresh = (await api.listItems(state: 'needs_capture', limit: 30)).items;
      final have = _choices?.map((i) => i.id).toSet() ?? {};
      final more = fresh.where((i) => !have.contains(i.id)).toList();
      // Only add rows below the ones already there.
      if (mounted && _choices != null && more.isNotEmpty) {
        setState(() => _choices = [..._choices!, ...more]);
      }
    } catch (_) {}
  }

  Future<void> _act() async {
    final said = _said;
    if (said == null) return;
    switch (said.action) {
      case 'Undo':
        final id = _entryId;
        if (id != null) {
          await ShareQueue.remove(id);
          final a = _answer;
          if (a != null && a['duplicate'] != true && a['id'] != null) {
            try {
              await Api(timeout: const Duration(seconds: 4))
                  .deleteItem('${a['id']}');
            } catch (_) {}
          }
        }
      case 'Connect':
        await launchUrl(Uri.parse('sfl://connect')).catchError((_) => false);
      case 'Open':
        await launchUrl(Uri.parse('sfl://card/$_openId'))
            .catchError((_) => false);
    }
    await _close();
  }

  @override
  Widget build(BuildContext context) {
    final choices = _choices;
    return Scaffold(
      backgroundColor:
          choices != null ? const Color(0x661C1917) : Colors.transparent,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (choices != null) {
            _choice?.complete((false, null));
          } else {
            _close();
          }
        },
        child: SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: choices != null
                ? GestureDetector(onTap: () {}, child: _chooser(context, choices))
                : _said == null
                    ? const SizedBox.shrink()
                    : _confirmation(context, _said!),
          ),
        ),
      ),
    );
  }

  Widget _confirmation(BuildContext context, _Said said) {
    final t = context.text;
    final still = Motion.reduced(context);
    return AnimatedBuilder(
      animation: _in,
      builder: (context, child) {
        final v = _in.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: still
              ? child
              : Transform.translate(
                  offset: Offset(0, 18 * (1 - v)),
                  child: Transform.scale(
                      scale: 0.96 + 0.04 * v,
                      alignment: Alignment.bottomCenter,
                      child: child),
                ),
        );
      },
      child: GestureDetector(
        onTap: () {},
        child: Semantics(
          liveRegion: true,
          container: true,
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
            constraints: const BoxConstraints(maxWidth: 560),
            decoration: BoxDecoration(
              color: _bg,
              borderRadius: BorderRadius.circular(Corners.card),
              boxShadow: const [
                BoxShadow(
                    offset: Offset(0, 12),
                    blurRadius: 36,
                    spreadRadius: -6,
                    color: Color(0x660C0A09)),
                BoxShadow(
                    offset: Offset(0, 2), blurRadius: 6, color: Color(0x330C0A09)),
              ],
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration:
                      const BoxDecoration(color: _circle, shape: BoxShape.circle),
                  // A tick is drawn by hand, each time the words change.
                  child: said.icon == Icons.check
                      ? InkCheck(
                          key: ValueKey(said.title),
                          size: 26,
                          color: _accent,
                          stroke: 2.6,
                          delay: const Duration(milliseconds: 90))
                      : Icon(said.icon, size: 22, color: _accent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: Motion.of(context, Motion.fast),
                    layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...previous, ?current]),
                    child: Column(
                        key: ValueKey('${said.title}|${said.line}'),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(said.title,
                              style: t.titleMedium?.copyWith(color: _title)),
                          if (said.line != null) ...[
                            const SizedBox(height: 2),
                            Text(said.line!,
                                style: t.bodyMedium?.copyWith(color: _line)),
                          ],
                        ]),
                  ),
                ),
                if (said.action != null)
                  TextButton(
                    style: TextButton.styleFrom(
                        foregroundColor: _accent,
                        minimumSize: const Size(48, 48)),
                    onPressed: _act,
                    child: Text(said.action!),
                  )
                else
                  const SizedBox(width: 8),
              ]),
              if (_strip) ...[
                const SizedBox(height: 12),
                SizedBox(height: 76, child: _numbered(46, 76)),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  Widget _numbered(double w, double h) => ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _files.length,
        separatorBuilder: (_, _) => const SizedBox(width: 5),
        itemBuilder: (_, k) => Stack(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.file(File(_files[k]),
                width: w,
                height: h,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorBuilder: (_, _, _) =>
                    Container(width: w, height: h, color: _circle)),
          ),
          Positioned(
            left: 3,
            bottom: 3,
            child: Container(
              width: 18,
              height: 18,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                  color: Color(0xE61C1917), shape: BoxShape.circle),
              child: Text('${k + 1}',
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                      color: _title,
                      fontSize: 12,
                      height: 1,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()])),
            ),
          ),
        ]),
      );

  // A2
  Widget _chooser(BuildContext context, List<Item> items) {
    final t = context.text;
    final c = context.colors;
    final now = DateTime.now();
    final n = _files.length;
    Widget row(
            {required Widget icon,
            required String title,
            required String line,
            required bool filled,
            required VoidCallback onTap}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: filled ? c.primaryContainer : c.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(Corners.small),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 72),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(children: [
                    Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: context.sfl.card,
                            borderRadius: BorderRadius.circular(Corners.tile)),
                        child: IconTheme(
                            data: IconThemeData(
                                size: 22,
                                color: filled ? c.primary : c.onSurfaceVariant),
                            child: icon)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.titleMedium?.copyWith(
                                    color: filled ? c.onPrimaryContainer : null)),
                            const SizedBox(height: 2),
                            Text(line,
                                style: t.bodyMedium?.tnum.copyWith(
                                    color: filled
                                        ? c.onPrimaryContainer
                                        : c.onSurfaceVariant)),
                          ]),
                    ),
                    Icon(Icons.chevron_right_rounded,
                        size: 20,
                        color: filled ? c.onPrimaryContainer : c.onSurfaceVariant),
                  ]),
                ),
              ),
            ),
          ),
        );
    // A post that never downloaded has no title: its kind and the time it
    // was saved are its label. Never a web address for a post.
    String label(Item i) {
      if (i.isPost || i.sourceType == 'youtube') return kindBeforeCard(i.sourceType);
      final host = Uri.tryParse(i.sourceUrl ?? '')?.host.replaceFirst('www.', '');
      return host == null || host.isEmpty ? kindBeforeCard(i.sourceType) : host;
    }

    return Material(
      color: context.sfl.sheet,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          children: [
            Center(
              child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                      color: c.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(2))),
            ),
            Semantics(
              header: true,
              child: Text(
                  _recording
                      ? 'Which post is this recording from?'
                      : n == 1
                          ? 'Which post is this from?'
                          : 'Which post are these $n from?',
                  style: t.titleLarge),
            ),
            if (n > 1 && !_recording) ...[
              const SizedBox(height: 8),
              Text('In the order you took them:',
                  style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
              const SizedBox(height: 8),
              SizedBox(height: 84, child: _numbered(48, 84)),
            ],
            const SizedBox(height: 14),
            for (final (k, i) in items.indexed)
              row(
                icon: KindGlyph(i.sourceType),
                title: label(i),
                line: i.savedAt == null
                    ? 'Saved earlier'
                    : 'Saved ${savedAt(i.savedAt!, now, h24: h24(context))}',
                filled: k == 0,
                onTap: () => _choice?.complete((true, i.id)),
              ),
            row(
              icon: const Icon(Icons.add_rounded),
              title: 'None of these',
              line: 'Make a new card',
              filled: false,
              onTap: () => _choice?.complete((true, null)),
            ),
          ],
        ),
      ),
    );
  }
}
