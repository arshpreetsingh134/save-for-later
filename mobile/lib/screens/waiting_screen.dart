import 'dart:async';
import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../actions.dart';
import '../api.dart';
import '../hub.dart';
import '../ink.dart';
import '../models.dart';
import '../motion.dart';
import '../parts.dart';
import '../queue.dart';
import '../settings.dart';
import '../theme.dart';
import '../widgets.dart';
import '../words.dart';
import 'card_screen.dart';

/// Opens what the yellow row stands for: the one item, or a list of them.
void openWaiting(BuildContext context, List<Item> items) {
  Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => items.length == 1
          ? WaitingScreen(item: items.first)
          : _NeedsList(items: items)));
}

class _NeedsList extends StatelessWidget {
  final List<Item> items;
  const _NeedsList({required this.items});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Needs you')),
        body: ListView(padding: const EdgeInsets.only(top: 4, bottom: 24), children: [
          for (final i in items)
            CardRow(
                item: i,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => WaitingScreen(item: i)))),
        ]),
      );
}

/// One item that isn't a card yet: being made, needing screenshots, waiting
/// for Instagram, or unreadable. Each state gets the part that fits it.
class WaitingScreen extends StatefulWidget {
  final Item item;
  const WaitingScreen({super.key, required this.item});

  @override
  State<WaitingScreen> createState() => _WaitingScreenState();
}

class _WaitingScreenState extends State<WaitingScreen> {
  final _api = Api();
  late Item _item = widget.item;
  Timer? _poll;
  bool _whyOpen = false;
  int _added = 0;

  @override
  void initState() {
    super.initState();
    _whyOpen = _item.isFailed;
    _watch();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  /// While it is being made, look every 3 seconds.
  void _watch() {
    _poll?.cancel();
    if (_item.isPending) _poll = Timer(const Duration(seconds: 3), _refresh);
  }

  Future<void> _refresh() async {
    try {
      final i = await _api.getItem(_item.id);
      if (!mounted) return;
      if (i.isReady) {
        Hub.i.learn(i);
        Hub.i.refresh();
        Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => CardScreen(item: i)));
        return;
      }
      setState(() => _item = i);
    } catch (_) {}
    _watch();
  }

  bool get _reel => _item.sourceType == 'instagram_reel';
  String get _kind => kindBeforeCard(_item.sourceType);
  String get _site => switch (_item.sourceType) {
        'instagram_post' || 'instagram_reel' => 'on Instagram',
        'tweet' => 'on X',
        'youtube' => 'in YouTube',
        _ => '',
      };

  Future<void> _open() async {
    final url = _item.sourceUrl;
    if (url == null) return;
    await Settings.setNote('opened_${_item.id}', 'yes');
    if (mounted) setState(() {});
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) say('Couldn’t open the link.');
  }

  Future<void> _add() async {
    List<XFile> picked;
    try {
      picked = await ImagePicker().pickMultipleMedia();
    } catch (_) {
      say('Couldn’t open your photos.');
      return;
    }
    if (picked.isEmpty || !mounted) return;
    final paths = picked.map((x) => x.path).toList();
    final video = paths.length == 1 &&
        RegExp(r'\.(mp4|mov|webm|mkv|3gp)$', caseSensitive: false)
            .hasMatch(paths.first);
    if (video) return _send(paths);
    final ordered = inOrderTaken(paths);
    final sorted = !_same(ordered, paths) || paths.length == 1 || _named(paths);
    final result = await Navigator.of(context).push<List<String>>(
        MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => OrderScreen(paths: ordered, sorted: sorted)));
    if (result != null && result.isNotEmpty) await _send(result);
  }

  bool _same(List<String> a, List<String> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  bool _named(List<String> p) =>
      p.every((x) => RegExp(r'20\d\d[-_.]?\d\d[-_.]?\d\d').hasMatch(x));

  Future<void> _send(List<String> paths) async {
    await ShareQueue.enqueueFiles(paths, attachTo: _item.id);
    if (!mounted) return;
    setState(() {
      _added = paths.length;
      _item = Item.fromJson({..._item.raw, 'status': 'queued', 'error': null});
    });
    await ShareQueue.flush();
    Hub.i.refresh();
    _watch();
  }

  Future<void> _retry() async {
    try {
      await _api.reprocess(_item.id);
      setState(() => _item =
          Item.fromJson({..._item.raw, 'status': 'queued', 'error': null}));
      _watch();
    } catch (e) {
      say(netError(e));
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this save?'),
        content: const Text('It is removed from your server. This can’t be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep it')),
          TextButton(
              style: TextButton.styleFrom(foregroundColor: c.colors.error),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.deleteItem(_item.id);
      Hub.i.forget(_item.id);
      Hub.i.refresh();
      if (mounted) Navigator.of(context).pop();
      say('$_kind: deleted');
    } catch (e) {
      say(netError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = _item;
    final List<Widget> body;
    final List<(IconData, String, VoidCallback, bool)> quiet;
    if (i.isPending) {
      body = _making();
      quiet = [
        if (i.sourceUrl != null)
          (Icons.open_in_new_rounded, 'Open the original', _open, false),
        (Icons.delete_outline_rounded, 'Delete', _delete, true),
      ];
    } else if (i.needsCapture && i.waitsByItself) {
      body = _paused();
      quiet = [
        (Icons.info_outline_rounded, 'What went wrong', () => setState(() => _whyOpen = !_whyOpen), false),
        (Icons.delete_outline_rounded, 'Delete', _delete, true),
      ];
    } else if (i.needsCapture && i.isPost) {
      body = _screenshots();
      quiet = [
        (Icons.refresh_rounded, 'Try the download again', _retry, false),
        (Icons.info_outline_rounded, 'What went wrong', () => setState(() => _whyOpen = !_whyOpen), false),
        (Icons.delete_outline_rounded, 'Delete', _delete, true),
      ];
    } else {
      body = _unreadable();
      quiet = [(Icons.delete_outline_rounded, 'Delete', _delete, true)];
    }
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
            ...body,
            AnimatedSize(
              duration: Motion.of(context, Motion.base),
              curve: Motion.enter,
              alignment: Alignment.topCenter,
              child: !_whyOpen
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Notice(
                        title: 'What went wrong',
                        body: [
                          (i.error ?? '').isEmpty
                              ? 'Your server gave no reason.'
                              : i.error!,
                          if (i.job != null && i.job!.lastTriedAt != null)
                            'Tried ${i.job!.attempts} ${i.job!.attempts == 1 ? 'time' : 'times'}, last at ${clock(i.job!.lastTriedAt!, h24: h24(context))}.',
                        ].join('\n'),
                      ),
                    ),
            ),
            // The quiet things, set apart by space.
            const SizedBox(height: 32),
            for (final (icon, label, tap, red) in quiet)
              InkWell(
                onTap: tap,
                borderRadius: BorderRadius.circular(Corners.tile),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: Row(children: [
                    Icon(icon, size: 22, color: red ? c.error : c.onSurfaceVariant),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(label,
                          style: context.text.bodyLarge?.copyWith(
                              color: red ? c.error : c.onSurfaceVariant)),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  /// The drawing at the top of each state, drawn as the page opens.
  Widget _art(Art art) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 20),
        child: Align(
            alignment: Alignment.centerLeft, child: InkArt(art, height: 112)),
      );

  Widget _lead(String suffix) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: KindLine(
            _item.sourceType,
            _item.savedAt == null
                ? _kind
                : '$_kind, $suffix ${savedAt(_item.savedAt!, DateTime.now(), h24: h24(context)).replaceFirst(', ', ' at ')}'),
      );

  Widget _title(String s) => Semantics(
      header: true, child: Text(s, style: context.text.headlineMedium));

  Widget _text(String s) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(s,
            style: context.text.bodyLarge
                ?.copyWith(color: context.colors.onSurfaceVariant)),
      );

  // F1
  List<Widget> _screenshots() {
    final c = context.colors;
    final t = context.text;
    final opened = Settings.note('opened_${_item.id}') != null;
    final why = plainError(_item.error, sourceType: _item.sourceType).text;
    Widget step(int n, String title, String text, Widget button, {bool done = false}) =>
        Padding(
          padding: const EdgeInsets.only(top: 22),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ExcludeSemantics(
              child: AnimatedContainer(
                duration: Motion.of(context, Motion.base),
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: done ? c.primary : c.primaryContainer,
                    shape: BoxShape.circle),
                child: done
                    ? InkCheck(size: 18, color: c.onPrimary, stroke: 2.8)
                    : Text('$n',
                        textScaler: TextScaler.noScaling,
                        style: t.labelLarge
                            ?.copyWith(color: c.onPrimaryContainer)),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(title, style: t.titleMedium)),
                    const SizedBox(height: 4),
                    Text(text,
                        style: t.bodyLarge?.copyWith(color: c.onSurfaceVariant)),
                    const SizedBox(height: 10),
                    button,
                  ]),
            ),
          ]),
        );
    final openLabel = 'Open $_site'.trim();
    final addLabel = _reel ? 'Add the recording' : 'Add screenshots';
    return [
      _art(Art.needsScreenshots),
      const Align(
          alignment: Alignment.centerLeft, child: YellowTag('Needs screenshots')),
      const SizedBox(height: 12),
      _lead('saved'),
      _title(_reel
          ? 'Finish this one with a recording'
          : 'Finish this one with screenshots'),
      _text(
          '$why ${_reel ? 'A screen recording works just as well: the card is made from what is said and shown.' : 'Your screenshots work just as well: the card is made from the text on them.'}'),
      step(
        1,
        _reel
            ? 'Open the reel and record your screen'
            : 'Open the post and screenshot every slide.',
        _reel
            ? 'Keep the sound on, so the speech is in it too.'
            : 'For a reel, record the screen with sound on.',
        opened
            ? FilledButton.tonalIcon(
                onPressed: _open,
                icon: const Icon(Icons.open_in_new_rounded, size: 20),
                label: Text(openLabel))
            : FilledButton.icon(
                onPressed: _open,
                icon: const Icon(Icons.open_in_new_rounded, size: 20),
                label: Text(openLabel)),
        done: opened,
      ),
      step(
        2,
        'Come back and add them.',
        'Or share them here from your gallery.',
        opened
            ? FilledButton.icon(
                onPressed: _add,
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
                label: Text(addLabel))
            : FilledButton.tonalIcon(
                onPressed: _add,
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
                label: Text(addLabel)),
      ),
    ];
  }

  // F3
  List<Widget> _making() {
    final err = (_item.error ?? '').toLowerCase();
    final ai = err.contains('llm call failed');
    return [
      _art(Art.making),
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: KindLine(
            _item.sourceType,
            _added > 0
                ? '$_kind, $_added ${_added == 1 ? 'file' : 'screenshots'} added'
                : _kind),
      ),
      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          child: Semantics(
              header: true,
              child: Text(
                  ai ? 'Waiting for the AI on your server' : 'Making your card',
                  style: context.text.headlineSmall)),
        ),
        const SizedBox(width: 12),
        const Ring(size: 28),
      ]),
      _text(ai
          ? 'Your save is safe. The card gets made once the AI is running again.'
          : 'Usually one to two minutes. You don’t need to wait here, it will be in your library.'),
      const SizedBox(height: 28),
      // The shape of the card that is coming.
      Breathing(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final w in [0.8, 1.0, 0.95, 0.5])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FractionallySizedBox(
                  widthFactor: w, child: const Bone(height: 16)),
            ),
        ]),
      ),
    ];
  }

  // F4
  List<Widget> _paused() {
    final p = plainError(_item.error,
        sourceType: _item.sourceType, retryAt: _item.retryAt, h24: h24(context));
    final sentences = p.text.split('. ');
    final selfRetry = _item.retryAt != null;
    final thing = _reel ? 'reel' : 'post';
    return [
      _art(Art.moment),
      _lead('saved'),
      _title(sentences.first.replaceAll('.', '')),
      _text(sentences.length > 1
          ? '${sentences.skip(1).join('. ').replaceAll(RegExp(r'\.$'), '')}, so downloads are paused to keep the account safe.'
          : 'Downloads are paused to keep the account safe.'),
      const SizedBox(height: 16),
      if (selfRetry)
        Notice(
            icon: Icons.info_outline_rounded,
            title: 'You don’t have to do anything',
            body: 'Your server will try this $thing again when the pause ends.')
      else
        Notice(
            icon: Icons.info_outline_rounded,
            body: 'Try the download again after that.',
            actions: [('Try the download again', _retry)]),
      const SizedBox(height: 22),
      Text('Want the card now?', style: context.text.titleMedium),
      _text(_reel
          ? 'Record the reel with sound on, then add the recording here.'
          : 'Screenshot every slide, then add them here.'),
      const SizedBox(height: 12),
      Wrap(spacing: 8, children: [
        FilledButton.tonalIcon(
            onPressed: _add,
            icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
            label: Text(_reel ? 'Add a recording' : 'Add screenshots')),
        TextButton(onPressed: _open, child: Text('Open $_site'.trim())),
      ]),
    ];
  }

  // F5
  List<Widget> _unreadable() {
    final raw = (_item.error ?? '').toLowerCase();
    final p = plainError(_item.error, sourceType: _item.sourceType);
    final (title, text) = raw.contains('404') || raw.contains('410')
        ? ('This page is gone', 'It may have moved, or been taken down.')
        : raw.contains('timed out') || raw.contains('timeout')
            ? ('The site didn’t answer', 'It may be busy. Trying again often works.')
            : raw.contains('no captions')
                ? (
                    'This video has no words to work with',
                    'It has no captions and no clear speech, so there’s nothing to make a card from.'
                  )
                : raw.contains('llm call failed')
                    ? (
                        'The AI on your server isn’t answering',
                        'Your save is safe. The card gets made once the AI is running again.'
                      )
                    : raw.contains('could not extract') ||
                            raw.contains('401') ||
                            raw.contains('403') ||
                            _item.needsCapture
                        ? (
                            'Your server couldn’t read this page',
                            'The page needs a login, or only loads in a full browser. You can still turn it into a card.'
                          )
                        : (
                            'Something went wrong on your server',
                            'Trying again often works.'
                          );
    var offers = [...p.offers.where((f) => f != Fix.delete && f != Fix.settings)];
    if (_item.needsCapture && !offers.contains(Fix.addScreenshots)) {
      offers = [Fix.openOriginal, Fix.addScreenshots, Fix.tryAgain];
    }
    if (_item.sourceUrl == null) offers.remove(Fix.openOriginal);
    Widget button(Fix f, int k) {
      final (label, icon, tap) = switch (f) {
        Fix.openOriginal => (
            raw.contains('404') || raw.contains('410')
                ? 'Open it anyway'
                : _item.sourceType == 'article'
                    ? 'Open the article'
                : 'Open it ${_site.isEmpty ? '' : _site}'.trim(),
            Icons.open_in_new_rounded,
            _open
          ),
        Fix.addScreenshots => (
            'Add screenshots of it',
            Icons.add_photo_alternate_outlined,
            _add
          ),
        _ => ('Try again', Icons.refresh_rounded, _retry),
      };
      final child = Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 20),
        const SizedBox(width: 8),
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ]);
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: SizedBox(
          width: double.infinity,
          child: k == 0
              ? FilledButton(onPressed: tap, child: child)
              : k == 1
                  ? FilledButton.tonal(onPressed: tap, child: child)
                  : TextButton(onPressed: tap, child: child),
        ),
      );
    }

    final waiting = raw.contains('timed out') ||
        raw.contains('timeout') ||
        raw.contains('llm call failed');
    return [
      _art(waiting ? Art.offline : Art.nothingFound),
      _lead('saved'),
      _title(title),
      _text(text),
      const SizedBox(height: 10),
      for (final (k, f) in offers.indexed) button(f, k),
    ];
  }
}

/// F2: checking the order. The one thing worth checking, shown large.
class OrderScreen extends StatefulWidget {
  final List<String> paths;
  final bool sorted;
  const OrderScreen({super.key, required this.paths, required this.sorted});

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  late List<String> _paths = [...widget.paths];

  Future<void> _more() async {
    try {
      final picked = await ImagePicker().pickMultipleMedia();
      if (picked.isNotEmpty && mounted) {
        setState(() => _paths = [..._paths, ...picked.map((x) => x.path)]);
      }
    } catch (_) {}
  }

  void _move(int from, int to) {
    if (to < 0 || to >= _paths.length) return;
    setState(() => _paths.insert(to, _paths.removeAt(from)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = _paths.length;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
            tooltip: 'Cancel',
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.pop(context)),
        title: Text('$n ${n == 1 ? 'screenshot' : 'screenshots'}'),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
        Text(
            widget.sorted
                ? 'Sorted by the time you took them. The steps on your card follow this order.'
                : 'Check the order. The steps on your card follow it.',
            style: context.text.bodyLarge?.copyWith(color: c.onSurfaceVariant)),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 100 / 168,
          children: [
            for (final (k, p) in _paths.indexed)
              Semantics(
                label: 'Screenshot ${k + 1}',
                customSemanticsActions: {
                  const CustomSemanticsAction(label: 'Move earlier'): () =>
                      _move(k, k - 1),
                  const CustomSemanticsAction(label: 'Move later'): () =>
                      _move(k, k + 1),
                },
                child: GestureDetector(
                  onLongPress: () => showModalBottomSheet<void>(
                    context: context,
                    showDragHandle: true,
                    builder: (s) => SafeArea(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        ListTile(
                            leading: const Icon(Icons.chevron_left),
                            title: const Text('Move earlier'),
                            enabled: k > 0,
                            onTap: () {
                              Navigator.pop(s);
                              _move(k, k - 1);
                            }),
                        ListTile(
                            leading: const Icon(Icons.chevron_right),
                            title: const Text('Move later'),
                            enabled: k < n - 1,
                            onTap: () {
                              Navigator.pop(s);
                              _move(k, k + 1);
                            }),
                      ]),
                    ),
                  ),
                  child: Stack(fit: StackFit.expand, children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(Corners.tile),
                      child: Image.file(File(p),
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          errorBuilder: (_, _, _) => Container(
                              color: c.surfaceContainerHigh,
                              child: const Icon(Icons.videocam_outlined))),
                    ),
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                            color: Color(0xE61C1917), shape: BoxShape.circle),
                        child: Text('${k + 1}',
                            textScaler: TextScaler.noScaling,
                            style: context.text.labelMedium?.tnum
                                .copyWith(color: Stone.s100)),
                      ),
                    ),
                    Positioned(
                      right: -6,
                      top: -6,
                      child: IconButton(
                        tooltip: 'Remove screenshot ${k + 1}',
                        onPressed: () => setState(() => _paths.removeAt(k)),
                        icon: Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(
                              color: Color(0xE61C1917), shape: BoxShape.circle),
                          child: const Icon(Icons.close_rounded,
                              size: 16, color: Stone.s100),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text('Touch and hold a screenshot to move it.',
            style: context.text.bodySmall?.copyWith(color: c.onSurfaceVariant)),
        Wrap(spacing: 8, children: [
          TextButton.icon(
              onPressed: () =>
                  setState(() => _paths = _paths.reversed.toList()),
              icon: const Icon(Icons.swap_vert, size: 20),
              label: const Text('Reverse the order')),
          TextButton.icon(
              onPressed: _more,
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Add more')),
        ]),
      ]),
      bottomNavigationBar: Material(
        color: c.surface,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed: n == 0 ? null : () => Navigator.pop(context, _paths),
              child: const Text('Make the card'),
            ),
          ),
        ),
      ),
    );
  }
}
