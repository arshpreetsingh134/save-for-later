import 'package:animations/animations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../actions.dart';
import '../api.dart';
import '../cover.dart';
import '../events.dart';
import '../hub.dart';
import '../ink.dart';
import '../models.dart';
import '../motion.dart';
import '../open.dart';
import '../parts.dart';
import '../settings.dart';
import '../tally.dart';
import '../theme.dart';
import '../video.dart';
import '../widgets.dart';
import '../words.dart';
import 'text_screen.dart';
import 'topics_screen.dart';
import 'viewer_screen.dart';
import 'waiting_screen.dart';

/// One group of source text: "Caption", "Text on the slides", "Transcript".
class _TextGroup {
  final String name;
  final List<ContentPart> parts;
  _TextGroup(this.name, this.parts);
}

String _groupName(String label, String type) {
  final l = label.toUpperCase();
  if (l == 'CAPTION') return 'Caption';
  if (l.contains('SPEECH')) return 'Speech';
  if (l.contains('TRANSCRIPT')) return 'Transcript';
  if (l.contains('DESCRIPTION')) return 'Description';
  if (l.contains('ON-SCREEN')) return 'Text on screen';
  if (l.contains('VISUALS')) return 'What the video shows';
  if (l.startsWith('SLIDE')) return 'Text on the slides';
  if (l.startsWith('SCREENSHOT') || l == 'IMAGE') {
    return type == 'image' ? 'Text in the screenshots' : 'Text on the picture';
  }
  if (l.startsWith('PAGE')) return 'Text of the pages';
  if (l.startsWith('POST TEXT')) return 'Post';
  if (l.startsWith('POST')) return 'Full thread';
  if (l.startsWith('ATTACHMENT')) return 'Text on the pictures';
  if (l.startsWith('ARTICLE') || l == 'BODY') return 'Article text';
  if (l == 'NOTE') return 'Note';
  return partHeading(label);
}

String _originalLabel(String type) => switch (type) {
      'instagram_post' || 'instagram_reel' => 'Open on Instagram',
      'youtube' => 'Open in YouTube',
      'tweet' => 'Open on X',
      'pdf' => 'Open the PDF',
      'article' => 'Open the article',
      _ => 'Open the original',
    };

/// An open card: its cover, the gist as a lead, steps to tick off and points
/// with their sources, then the original on its own ground, and one bar of
/// four with Done as the thing to press.
class CardScreen extends StatefulWidget {
  final Item? item;
  final String? itemId;

  /// Opened from Today or the notification: Done, Later and Archive then
  /// show the next of the five in the same page.
  final bool fromToday;

  /// Where it was opened from, for the log: notification, today, library,
  /// search.
  final String origin;
  const CardScreen(
      {super.key,
      this.item,
      this.itemId,
      this.fromToday = false,
      this.origin = 'library'})
      : assert(item != null || itemId != null);

  @override
  State<CardScreen> createState() => _CardScreenState();
}

class _CardScreenState extends State<CardScreen> {
  final _api = Api();
  late ScrollController _scroll = _newScroll();
  final _oldScrolls = <ScrollController>[];

  /// How far down the card the reader is, 0 to 1: the thin line under the bar.
  final _read = ValueNotifier<double>(0);
  var _sourceKey = GlobalKey();
  var _videoKey = GlobalKey<StoredVideoState>();

  /// Steps ticked off while reading. A reading aid: nothing is stored.
  final _ticked = <int>{};
  bool _finishing = false;
  late String _id = widget.item?.id ?? widget.itemId!;
  Item? _item;
  bool _loadingDetails = false;
  bool _detailsFailed = false;
  bool _gone = false;
  final _openQuotes = <int>{};
  final _openTexts = <String>{};
  List<Item>? _close;

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    Hub.i.addListener(_changed);
    Events.log('open', itemId: _id, origin: widget.origin);
    _load();
  }

  @override
  void dispose() {
    Hub.i.removeListener(_changed);
    _scroll.dispose();
    for (final c in _oldScrolls) {
      c.dispose();
    }
    _read.dispose();
    super.dispose();
  }

  ScrollController _newScroll() {
    final c = ScrollController();
    c.addListener(() {
      if (c != _scroll || !c.hasClients) return;
      final max = c.position.maxScrollExtent;
      _read.value = max <= 0 ? 0 : (c.offset / max).clamp(0.0, 1.0);
    });
    return c;
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// The freshest copy: today's five carry their text, and changes that are
  /// waiting to be sent are laid over.
  Item? get _current {
    final today = Hub.i.todayAll.where((i) => i.id == _id);
    final base = today.isNotEmpty && (_item == null || !_item!.hasDetails)
        ? today.first
        : _item;
    if (base == null) return null;
    final o = Hub.i.overlay(base);
    return o.hasDetails || !base.hasDetails ? o : o.withDetailsFrom(base);
  }

  Future<void> _load() async {
    setState(() {
      _loadingDetails = true;
      _detailsFailed = false;
    });
    try {
      final item = await _api.getItem(_id);
      if (!mounted || item.id != _id) return;
      _item = item;
      Hub.i.learn(item);
      if (item.sourceType == 'note') _loadClose(item);
    } catch (e) {
      if (!mounted) return;
      if (statusOf(e) == 404) _gone = true;
      _detailsFailed = true;
    } finally {
      if (mounted) setState(() => _loadingDetails = false);
    }
  }

  Future<void> _loadClose(Item note) async {
    final text = note.contents.map((c) => c.text).join(' ');
    if (text.trim().isEmpty) return;
    try {
      final found = await _api
          .search(text.length > 200 ? text.substring(0, 200) : text);
      if (mounted) {
        setState(() =>
            _close = found.where((i) => i.id != note.id).take(3).toList());
      }
    } catch (_) {}
  }

  // Actions ------------------------------------------------------------

  Future<void> _deal(Deal what) async {
    final item = _current!;
    final stays = what == Deal.unread || what == Deal.bringBack;
    await deal(item, what);
    // (the action itself is logged in deal, with origin "card")
    if (what == Deal.done && mounted && !Motion.reduced(context)) {
      // Long enough to see the tick draw.
      await Future.delayed(const Duration(milliseconds: 400));
    }
    if (!mounted || stays) return;
    if (widget.fromToday) {
      // A list, not a lazy view: the test below reads `_id`, which is about
      // to change.
      final next = Hub.i.todayAll
          .where((i) => !i.isDealtWith && i.id != _id)
          .toList();
      if (next.isNotEmpty) {
        Events.log('open', itemId: next.first.id, origin: 'card');
        setState(() {
          _id = next.first.id;
          _item = next.first;
          _openQuotes.clear();
          _openTexts.clear();
          _ticked.clear();
          _close = null;
          // The page that is leaving keeps the old ones while it slides out.
          _oldScrolls.add(_scroll);
          _scroll = _newScroll();
          _read.value = 0;
          _sourceKey = GlobalKey();
          _videoKey = GlobalKey<StoredVideoState>();
        });
        _load();
        return;
      }
    }
    Navigator.of(context).pop();
  }

  /// Done: the button's label becomes a tick drawing itself, and then the
  /// card makes way for the next one.
  Future<void> _done() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    try {
      await _deal(Deal.done);
    } finally {
      if (mounted) setState(() => _finishing = false);
    }
  }

  Future<void> _openUrl(Uri uri) async {
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) say('Couldn’t open the link.');
  }

  Future<void> _openOriginal({int? atMs}) async {
    final item = _current!;
    final url = item.sourceUrl;
    Events.log('original', itemId: item.id, origin: 'card');
    if (url != null) {
      var uri = Uri.parse(url);
      if (atMs != null && item.sourceType == 'youtube') {
        uri = uri.replace(queryParameters: {
          ...uri.queryParameters,
          't': '${atMs ~/ 1000}s',
        });
      }
      return _openUrl(uri);
    }
    final video = item.assets.where((a) => a.kind == 'video');
    final pdf = item.assets.where((a) => a.kind == 'pdf');
    if (video.isNotEmpty) {
      _toVideo(null);
    } else if (pdf.isNotEmpty) {
      try {
        final dir = await getTemporaryDirectory();
        final path = '${dir.path}/${item.short.replaceAll(RegExp(r'[^\w ]'), '')}.pdf';
        await _api.download('/media/${pdf.first.id}', path);
        final r = await OpenFilex.open(path, type: 'application/pdf');
        if (r.type != ResultType.done) say('No app on this phone can open a PDF.');
      } catch (e) {
        say(netError(e));
      }
    } else if (_pictures(item).isNotEmpty) {
      _openViewer(item, 0);
    }
  }

  void _toVideo(int? atMs) {
    final ctx = _videoKey.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx, duration: Durations.medium2, alignment: 0.1);
    _videoKey.currentState
        ?.playFrom(atMs == null ? null : Duration(milliseconds: atMs));
  }

  List<Asset> _pictures(Item item) =>
      item.assets.where((a) => a.kind == 'image').toList()
        ..sort((a, b) => a.position.compareTo(b.position));

  String _noun(Item item) => item.sourceType == 'image'
      ? 'Screenshot'
      : item.sourceType == 'tweet'
          ? 'Picture'
          : 'Slide';

  /// The viewer, with each picture saying which steps and points it backs.
  void _openViewer(Item item, int index) {
    final pics = _pictures(item);
    if (pics.isEmpty) return;
    final card = item.card;
    List<(String, String)> backs(Asset a, int n) => [
          if (card != null) ...[
            for (final (k, s) in card.stepSrc.indexed)
              if (s != null && (s.assetId == a.id || (s.assetId == null && s.n == n)))
                if (const {'slide', 'shot', 'picture'}.contains(s.kind))
                  ('Step ${k + 1} on your card', card.steps[k]),
            for (final p in card.keyPoints)
              if (p.src != null &&
                  const {'slide', 'shot', 'picture'}.contains(p.src!.kind) &&
                  (p.src!.assetId == a.id ||
                      (p.src!.assetId == null && p.src!.n == n)))
                ('On your card', p.text),
          ]
        ];
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ViewerScreen(
              pictures: [
                for (final (k, a) in pics.indexed)
                  ViewerPicture(a.id, backs(a, k + 1))
              ],
              initial: index.clamp(0, pics.length - 1),
              noun: _noun(item),
              onOpenOriginal: item.sourceUrl == null ? null : _openOriginal,
            )));
  }

  void _openText(Item item, _TextGroup g, {String? quote, String? backs, String? openAt}) {
    final now = DateTime.now();
    final host = Uri.tryParse(item.sourceUrl ?? '')?.host.replaceFirst('www.', '');
    final who = plainAuthor(item.author) ??
        (host == null || host.isEmpty ? kindLabel(item.sourceType) : host);
    Events.log('full_text', itemId: item.id, origin: 'card');
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => TextScreen(
              title: g.name,
              from: item.savedAt == null
                  ? 'As read from $who.'
                  : 'As read from $who on ${longDate(item.savedAt!, now)}.',
              parts: g.parts,
              quote: quote,
              backs: backs,
              openAt: openAt,
              onOpenOriginal: item.sourceUrl == null ? null : _openOriginal,
            )));
  }

  List<_TextGroup> _groups(Item item) {
    final out = <_TextGroup>[];
    for (final c in item.contents) {
      if (c.text.trim().isEmpty) continue;
      final name = _groupName(c.label, item.sourceType);
      final g = out.where((g) => g.name == name);
      if (g.isEmpty) {
        out.add(_TextGroup(name, [c]));
      } else {
        g.first.parts.add(c);
      }
    }
    return out;
  }

  _TextGroup? _groupFor(Item item, String? label) {
    if (label == null) return null;
    for (final g in _groups(item)) {
      if (g.parts.any((p) => p.label == label)) return g;
    }
    return null;
  }

  /// The tag in the right margin of a point or step. Null when nothing
  /// backs it up: no tag beats a guess.
  SourceTag Function(Alignment)? _tag(Item item, Src? src, int index,
      {required bool step}) {
    if (src == null) return null;
    final what = step ? 'Step ${index + 1}' : 'Point ${index + 1}';
    SourceTag make(Alignment a,
            {String? text, IconData? icon, required String say, required VoidCallback onTap}) =>
        SourceTag(
            text: text,
            icon: icon,
            semanticLabel: say,
            alignment: a,
            onTap: () {
              _used(src.kind, item);
              onTap();
            });
    final pics = _pictures(item);
    int picIndex() {
      final byId = pics.indexWhere((p) => p.id == src.assetId);
      return byId >= 0 ? byId : ((src.n ?? 1) - 1);
    }

    switch (src.kind) {
      case 'time':
        final t = src.tMs;
        if (t == null) return null;
        final s = t ~/ 1000;
        final label = '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
        final stored = item.assets.any((a) => a.kind == 'video');
        if (!stored && item.sourceUrl == null) return null;
        return (a) => make(a,
            text: label,
            icon: Icons.play_arrow,
            say: 'Play from ${s ~/ 60} minutes ${s % 60}',
            onTap: () => stored ? _toVideo(t) : _openOriginal(atMs: t));
      case 'slide' || 'shot' || 'picture':
        if (pics.isEmpty) return null;
        final word = switch (src.kind) {
          'slide' => 'Slide',
          'shot' => 'Shot',
          _ => 'Picture'
        };
        return (a) => make(a,
            text: '$word ${src.n ?? picIndex() + 1}',
            say: 'Show ${word.toLowerCase()} ${src.n ?? picIndex() + 1}',
            onTap: () => _openViewer(item, picIndex()));
      case 'page' || 'post':
        final label = src.contentLabel ??
            '${src.kind == 'page' ? 'PAGE' : 'POST'} ${src.n}';
        final g = _groupFor(item, label);
        if (g == null) return null;
        return (a) => make(a,
            text: src.kind == 'page' ? 'p. ${src.n}' : 'Post ${src.n}',
            say: 'Show ${src.kind} ${src.n}',
            onTap: () => _openText(item, g,
                quote: src.quote,
                openAt: label,
                backs: src.quote == null
                    ? null
                    : '$what on your card comes from this sentence.'));
      case 'caption' || 'description':
        final g = _groupFor(item, src.contentLabel) ??
            _groupFor(item, src.kind == 'caption' ? 'CAPTION' : 'VIDEO DESCRIPTION');
        if (g == null) return null;
        return (a) => make(a,
            text: src.kind == 'caption' ? 'Caption' : 'Description',
            say: 'Show the ${src.kind}',
            onTap: () => _openText(item, g,
                quote: src.quote,
                backs: src.quote == null
                    ? null
                    : '$what on your card comes from this sentence.'));
      case 'quote':
        if ((src.quote ?? '').isEmpty) return null;
        final key = step ? -index - 1 : index;
        return (a) => make(a,
            icon: Icons.format_quote,
            say: 'Show the sentence this comes from',
            onTap: () => setState(() => _openQuotes.contains(key)
                ? _openQuotes.remove(key)
                : _openQuotes.add(key)));
    }
    return null;
  }

  /// A source was tapped: log it, and retire that kind's hint for good.
  void _used(String kind, Item item) {
    Events.log('evidence',
        itemId: item.id, origin: 'card', extra: {'kind': kind});
    final hint = _hintFor(kind);
    if (hint != null && Settings.note('hint_$hint') == null) {
      Settings.setNote('hint_$hint', 'used').then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  String? _hintFor(String kind) => switch (kind) {
        'slide' => 'Tap a slide to check it',
        'time' => 'Tap a time to play from there',
        'page' => 'Tap a page to see it',
        'shot' => 'Tap a shot to see it',
        _ => null,
      };

  /// Why the card may be incomplete. A post finished with screenshots has
  /// its own reason, which the general wording doesn't cover.
  String _why(Item item) {
    final shots = item.contents
        .where((c) =>
            c.label.startsWith('SCREENSHOT') || c.label == 'IMAGE')
        .length;
    final onlyShots = shots > 0 && shots == item.contents.length;
    if (onlyShots && item.sourceType != 'image') {
      return shots == 1
          ? 'This comes from the one screenshot you added. Anything on other slides isn’t in it.'
          : 'This comes from the $shots screenshots you added. Anything they don’t show isn’t in it.';
    }
    return whyIncomplete(item.parts, item.sourceType);
  }

  Widget _quoteBox(Item item, Src src, String what) {
    final c = context.colors;
    final g = _groupFor(item, src.contentLabel);
    return Container(
      margin: const EdgeInsets.fromLTRB(54, 0, 20, 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
      decoration: BoxDecoration(
          color: c.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(Corners.button)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('“${src.quote}”', style: context.text.bodyMedium),
        if (g != null)
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => _openText(item, g,
                quote: src.quote,
                backs: '$what on your card comes from this sentence.'),
            child: Text('Read it in the ${g.name.toLowerCase()}'),
          )
        else
          const SizedBox(height: 10),
      ]),
    );
  }

  // Menu ---------------------------------------------------------------

  Future<void> _menu(String v) async {
    final item = _current!;
    switch (v) {
      case 'topics':
        final tags = await showTopicsSheet(context, item);
        if (tags != null) {
          try {
            Hub.i.learn(await _api.patchItem(item.id, {'tags': tags}));
            _load();
          } catch (e) {
            say(netError(e));
          }
        }
      case 'collection':
        await showCollectionSheet(context, item);
        _load();
      case 'share':
        await SharePlus.instance.share(ShareParams(uri: Uri.parse(item.sourceUrl!)));
      case 'export':
        try {
          final dir = await getTemporaryDirectory();
          final name = item.short.replaceAll(RegExp(r'[^\w ]'), '').trim();
          final path = '${dir.path}/${name.isEmpty ? 'card' : name}.md';
          await _api.download('/items/${item.id}/export.md', path);
          await SharePlus.instance
              .share(ShareParams(files: [XFile(path, mimeType: 'text/markdown')]));
        } catch (e) {
          say(netError(e));
        }
      case 'again':
        try {
          await _api.reprocess(item.id);
          say('Making this card again');
          _load();
        } catch (e) {
          say(netError(e));
        }
      case 'delete':
        await _delete(item);
    }
  }

  Future<void> _delete(Item item) async {
    final pics = _pictures(item).length;
    final what = item.assets.any((a) => a.kind == 'video')
        ? 'The card, its video and its text'
        : item.assets.any((a) => a.kind == 'pdf')
            ? 'The card, its PDF and its text'
            : pics > 0
                ? 'The card, its $pics ${item.sourceType == 'image' ? (pics == 1 ? 'screenshot' : 'screenshots') : (pics == 1 ? 'slide' : 'slides')} and its text'
                : 'The card and its text';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this card?'),
        content: Text(
            '$what are removed from your server. This can’t be undone.'),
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
    if (ok != true || !mounted) return;
    try {
      await _api.deleteItem(item.id);
      Hub.i.forget(item.id);
      Hub.i.refresh();
      if (mounted) Navigator.of(context).pop();
      say('${item.short}: deleted');
    } catch (e) {
      say(netError(e));
    }
  }

  // Build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final item = _current;
    if (item == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: _gone
              ? Centered(title: 'This card was deleted', actions: [
                  FilledButton.tonal(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Back'))
                ])
              : _detailsFailed
                  ? Centered(
                      title: 'This card isn’t on this phone',
                      body: 'It opens when your server is back.',
                      actions: [
                          FilledButton.tonal(
                              onPressed: _load, child: const Text('Try again'))
                        ])
                  : const Ring(size: 28),
        ),
      );
    }
    // Not a card yet: the page that says what to do about it.
    if (!item.isReady && item.card == null) return WaitingScreen(item: item);

    final c = context.colors;
    final batch = Hub.i.today;
    final extra = Hub.i.extras.any((i) => i.id == item.id);
    final inToday = extra || batch.any((i) => i.id == item.id);
    final dealt = batch.where((i) => i.isDealtWith).length;
    final still = Motion.reduced(context);
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          // The next card of the day comes in from the side.
          child: PageTransitionSwitcher(
            duration: still ? Motion.fast : Motion.slow,
            transitionBuilder: (child, a, b) => still
                ? FadeTransition(opacity: a, child: child)
                : SharedAxisTransition(
                    animation: a,
                    secondaryAnimation: b,
                    transitionType: SharedAxisTransitionType.horizontal,
                    fillColor: c.surface,
                    child: child),
            child: KeyedSubtree(
              key: ValueKey(item.id),
              child: _scrolling(item,
                  place: !inToday || item.isDealtWith
                      ? null
                      : todayPlace(
                          index: dealt, total: batch.length, extra: extra),
                  tally: inToday ? (batch.length, dealt) : null),
            ),
          ),
        ),
      ),
      bottomNavigationBar: _bar(item),
    );
  }

  /// A round button that reads on any cover.
  ButtonStyle _onCover() => IconButton.styleFrom(
        backgroundColor: context.colors.surface.withValues(alpha: 0.9),
        foregroundColor: context.colors.onSurface,
        fixedSize: const Size(40, 40),
        minimumSize: const Size(40, 40),
        tapTargetSize: MaterialTapTargetSize.padded,
      );

  /// The page: a cover that folds away into the bar, then the card.
  Widget _scrolling(Item item, {String? place, (int, int)? tally}) {
    final c = context.colors;
    final large = largeText(context);
    final scroll = _scroll;
    return CustomScrollView(
      controller: scroll,
      slivers: [
        SliverAppBar(
          pinned: true,
          stretch: true,
          expandedHeight: large ? 148 : 228,
          backgroundColor: c.surface,
          surfaceTintColor: Colors.transparent,
          titleSpacing: 4,
          leading: Center(
            child: IconButton(
              style: _onCover(),
              tooltip: widget.fromToday ? 'Back to Today' : 'Back',
              icon: const Icon(Icons.arrow_back_rounded, size: 22),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          title: tally == null
              ? null
              : Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                      color: c.surface.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(99)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Tally(total: tally.$1, done: tally.$2, height: 20),
                    if (place != null) ...[
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(place,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.labelLarge?.tnum
                                .copyWith(color: c.onSurfaceVariant)),
                      ),
                    ],
                  ]),
                ),
          actions: [
            PopupMenuButton<String>(
              tooltip: 'More actions',
              style: _onCover(),
              icon: const Icon(Icons.more_vert_rounded, size: 22),
              onSelected: _menu,
              itemBuilder: (c) {
                PopupMenuItem<String> row(String v, IconData icon, String label,
                        {Color? color}) =>
                    PopupMenuItem(
                      value: v,
                      height: 52,
                      child: Row(children: [
                        Icon(icon, size: 22, color: color ?? c.colors.onSurfaceVariant),
                        const SizedBox(width: 14),
                        Text(label,
                            style: c.text.bodyLarge?.copyWith(color: color)),
                      ]),
                    );
                return [
                  row('topics', Icons.sell_outlined, 'Edit topics'),
                  row('collection', Icons.folder_outlined, 'Add to a collection'),
                  if (item.sourceUrl != null)
                    row('share', Icons.share_outlined, 'Share the original'),
                  row('export', Icons.download_outlined, 'Export as Markdown'),
                  row('again', Icons.refresh_rounded, 'Make this card again'),
                  const PopupMenuDivider(),
                  row('delete', Icons.delete_outline_rounded, 'Delete',
                      color: c.colors.error),
                ];
              },
            ),
            const SizedBox(width: 4),
          ],
          flexibleSpace: FlexibleSpaceBar(
            collapseMode: CollapseMode.parallax,
            stretchModes: const [StretchMode.zoomBackground],
            background: Cover.of(item,
                w: 320,
                radius: 0,
                framed: true,
                framePadding: EdgeInsets.fromLTRB(
                    64, MediaQuery.paddingOf(context).top + 10, 64, 14)),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(3),
            child: ExcludeSemantics(
              child: ValueListenableBuilder<double>(
                valueListenable: _read,
                builder: (context, v, _) => Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: scroll == _scroll ? v : 0,
                    child: Container(
                      height: 3,
                      decoration: BoxDecoration(
                          color: c.primary,
                          borderRadius: const BorderRadius.horizontal(
                              right: Radius.circular(2))),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: item.sourceType == 'note' ? _note(item) : _page(item)),
        ),
      ],
    );
  }

  Widget _titleArea(Item item) {
    final t = context.text;
    final now = DateTime.now();
    final pics = _pictures(item).length;
    final pages = item.contents.where((c) => c.label.startsWith('PAGE')).length;
    final lead = item.sourceType == 'pdf' && pages > 0
        ? '$pages ${pages == 1 ? 'page' : 'pages'}'
        : item.sourceType == 'image' && pics > 0
            ? '$pics ${pics == 1 ? 'screenshot' : 'screenshots'}'
            : item.sourceType == 'note' && item.savedAt != null
                ? 'Note · ${savedAt(item.savedAt!, now, h24: h24(context))}'
                : plainAuthor(item.author) ?? kindLabel(item.sourceType);
    final line = [
      lead,
      if (item.card != null && item.card!.readTimeS > 0 && item.sourceType != 'note')
        readTime(item.card!.readTimeS),
      if (item.isArchived) 'Archived',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        KindLine(item.sourceType, line),
        const SizedBox(height: 8),
        Semantics(
            header: true,
            child: Text(item.displayTitle, style: t.headlineMedium)),
      ]),
    );
  }

  Widget _heading(String text, [String? hint]) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic, children: [
          Expanded(
              child: Semantics(
                  header: true,
                  child: Text(text, style: context.text.titleLarge))),
          if (hint != null && Settings.note('hint_$hint') == null)
            Text(hint,
                style: context.text.bodySmall
                    ?.copyWith(color: context.colors.onSurfaceVariant)),
        ]),
      );

  /// The hint beside the heading: for the first kind of source this card
  /// has whose hint hasn't been used yet.
  String? _hint(Item item) {
    final kinds = [
      ...?item.card?.stepSrc,
      ...?item.card?.keyPoints.map((p) => p.src)
    ].whereType<Src>().map((s) => s.kind).toSet();
    for (final k in const ['slide', 'time', 'page', 'shot']) {
      if (kinds.contains(k)) return _hintFor(k);
    }
    return null;
  }

  List<Widget> _page(Item item) {
    final c = context.colors;
    final t = context.text;
    final card = item.card;
    final built = item.hasDetails ? builtFrom(item.parts, item.sourceType) : null;
    final hint = _hint(item);
    final now = DateTime.now();
    final again = item.isPending;
    final still = Motion.reduced(context);
    void toSource() {
      final ctx = _sourceKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx,
            duration: still ? Motion.fast : Motion.slow, curve: Motion.enter);
      }
    }

    return [
        _titleArea(item),
        if (built != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              button: true,
              label: 'Built from $built. Jump to the source',
              excludeSemantics: true,
              onTap: toSource,
              child: InkWell(
                onTap: toSource,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Flexible(
                        child: Text('Built from $built',
                            style: t.bodySmall?.copyWith(
                                color: c.onSurfaceVariant,
                                decoration: TextDecoration.underline)),
                      ),
                      Icon(Icons.expand_more, size: 18, color: c.onSurfaceVariant),
                    ]),
                  ),
                ),
              ),
            ),
          )
        else
          const SizedBox(height: 10),
        if (again)
          _pad(Notice(
              leading: const Ring(size: 22),
              body: 'Making this card again. This is the earlier one.'))
        else if (item.isFailed && card != null)
          _pad(Notice(
              icon: Icons.warning_amber_rounded,
              body: 'Couldn’t make this again. This is the earlier card.',
              actions: [('Try again', () => _menu('again'))])),
        if (item.restingUntil != null && !item.isArchived)
          _pad(Notice(
            icon: Icons.schedule,
            title: 'Resting until ${dayAndDateLongCard(item.restingUntil!, now)}',
            actions: [
              (
                'Change',
                () => showLaterSheet(context, item, chosen: item.restingUntil!)
              ),
              ('Bring it back now', () => _deal(Deal.bringBack)),
            ],
          )),
        if (card?.lowConfidence == true)
          _pad(Notice(
            yellow: true,
            icon: Icons.warning_amber_rounded,
            title: 'This card may be incomplete',
            body: item.hasDetails
                ? _why(item)
                : 'Little of this one could be read, so points may be missing.',
            actions: [
              if (item.sourceUrl != null) ('Open original', _openOriginal)
            ],
          )),
        if (card != null) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Text(card.gist, style: SflText.gist),
          ),
          if (card.steps.isNotEmpty) ...[
            _heading('Steps', hint),
            for (final (k, s) in card.steps.indexed) _step(item, k, s),
          ],
          if (card.keyPoints.isNotEmpty) ...[
            _heading(card.steps.isEmpty ? 'Key points' : 'Good to know',
                card.steps.isEmpty ? hint : null),
            for (final (k, p) in card.keyPoints.indexed) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: PointRow(
                    text: p.text,
                    number: k + 1,
                    first: k == 0,
                    tag: _tag(item, p.src, k, step: false)),
              ),
              if (_openQuotes.contains(k) && p.src?.quote != null)
                _quoteBox(item, p.src!, 'Point ${k + 1}'),
            ],
          ],
        ],
        const SizedBox(height: 32),
        _source(item),
      ];
  }

  Widget _pad(Widget child) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4), child: child);

  Widget _step(Item item, int k, String text) {
    final c = context.colors;
    final src = k < (item.card?.stepSrc.length ?? 0) ? item.card!.stepSrc[k] : null;
    final pics = _pictures(item);
    Widget? side;
    if (src != null &&
        const {'slide', 'shot', 'picture'}.contains(src.kind) &&
        pics.isNotEmpty) {
      final byId = pics.indexWhere((p) => p.id == src.assetId);
      final index = byId >= 0 ? byId : ((src.n ?? 1) - 1).clamp(0, pics.length - 1);
      side = Semantics(
        button: true,
        label: 'Open ${_noun(item).toLowerCase()} ${index + 1}',
        child: InkWell(
          onTap: () {
            _used(src.kind, item);
            _openViewer(item, index);
          },
          child: Pic(
              assetId: pics[index].id,
              width: 48,
              height: 60,
              corner: 8,
              kind: item.sourceType),
        ),
      );
    } else {
      final tag = _tag(item, src, k, step: true);
      if (tag != null) side = tag(Alignment.centerRight);
    }
    final ticked = _ticked.contains(k);
    void tick() {
      HapticFeedback.selectionClick();
      setState(() => ticked ? _ticked.remove(k) : _ticked.add(k));
    }

    return Column(children: [
      Semantics(
        label: 'Step ${k + 1} of ${item.card!.steps.length}',
        checked: ticked,
        onTap: tick,
        child: InkWell(
          onTap: tick,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // A box to tick, with the step's number until it is.
              AnimatedContainer(
                duration: Motion.of(context, Motion.base),
                curve: Motion.enter,
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: ticked ? c.primary : Colors.transparent,
                    border: Border.all(
                        color: ticked ? c.primary : c.outline, width: 1.5),
                    borderRadius: BorderRadius.circular(9)),
                child: ExcludeSemantics(
                  child: ticked
                      ? InkCheck(
                          key: const ValueKey('tick'),
                          size: 18,
                          color: c.onPrimary)
                      : Text('${k + 1}',
                          style: context.text.labelMedium?.tnum
                              .copyWith(color: c.onSurfaceVariant)),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: AnimatedDefaultTextStyle(
                    duration: Motion.of(context, Motion.base),
                    style: context.text.bodyLarge!.copyWith(
                        color: ticked ? c.onSurfaceVariant : c.onSurface),
                    child: Text(text),
                  ),
                ),
              ),
              if (side != null) ...[const SizedBox(width: 12), side],
            ]),
          ),
        ),
      ),
      if (_openQuotes.contains(-k - 1) && src?.quote != null)
        _quoteBox(item, src!, 'Step ${k + 1}'),
    ]);
  }

  Widget _source(Item item) {
    final c = context.colors;
    final t = context.text;
    final now = DateTime.now();
    final pics = _pictures(item);
    final videos = item.assets.where((a) => a.kind == 'video').toList();
    final pdf = item.assets.where((a) => a.kind == 'pdf').toList();
    final groups = _groups(item);
    final who = plainAuthor(item.author);
    final saved = item.savedAt == null
        ? ''
        : savedAt(item.savedAt!, now, h24: h24(context));
    final mb = pdf.isNotEmpty && pdf.first.bytes != null
        ? ' · ${(pdf.first.bytes! / 1048576).toStringAsFixed(1)} MB'
        : '';
    final line = item.sourceUrl == null && item.sourceType != 'pdf'
        ? 'Shared from this phone · $saved'
        : who != null
            ? '$who · saved $saved'
            : 'Saved $saved$mb';
    final tall = item.sourceType == 'image';

    return Container(
      key: _sourceKey,
      decoration: BoxDecoration(
          color: c.surfaceContainer,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28))),
      padding: const EdgeInsets.fromLTRB(0, 24, 0, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text('Source', style: t.titleLarge)),
            const SizedBox(height: 2),
            Text(line, style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
          ]),
        ),
        if (item.sourceType == 'youtube' && item.thumbnailAssetId != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Semantics(
              button: true,
              label: 'Play on YouTube',
              child: InkWell(
                onTap: _openOriginal,
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: LayoutBuilder(
                    builder: (_, box) => Stack(alignment: Alignment.center, children: [
                      Pic(
                          assetId: item.thumbnailAssetId,
                          w: 320,
                          width: box.maxWidth,
                          height: box.maxHeight,
                          corner: 16,
                          alignment: Alignment.center,
                          kind: 'youtube'),
                      Container(
                        width: 60,
                        height: 60,
                        decoration: const BoxDecoration(
                            color: Colors.white, shape: BoxShape.circle),
                        child: const Icon(Icons.play_arrow_rounded,
                            size: 32, color: Stone.s900),
                      ),
                      if (item.durationS != null)
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                                color: const Color(0xE60C0A09),
                                borderRadius: BorderRadius.circular(99)),
                            child: Text(
                                '${item.durationS! ~/ 60}:${(item.durationS! % 60).toString().padLeft(2, '0')}',
                                style: t.labelSmall?.tnum
                                    .copyWith(color: Stone.s100)),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        for (final v in videos)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: StoredVideo(
              key: v == videos.first ? _videoKey : null,
              url: _api.mediaUrl(v.id),
              headers: _api.authHeaders,
              playLabel: item.sourceType == 'instagram_reel'
                  ? 'Play the saved reel'
                  : 'Play the saved video',
              poster: SizedBox(
                height: 192,
                width: double.infinity,
                child: Pic(
                    assetId: item.thumbnailAssetId ?? v.id,
                    w: 320,
                    width: double.infinity,
                    height: 192,
                    corner: 0,
                    fit: BoxFit.contain,
                    alignment: Alignment.center,
                    kind: item.sourceType),
              ),
            ),
          ),
        if (videos.isNotEmpty && item.sourceType == 'instagram_reel')
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Text(
                'The reel is stored on your server, so it still plays if the post is taken down.',
                style: t.bodySmall?.copyWith(color: c.onSurfaceVariant)),
          ),
        if (pics.isNotEmpty)
          SizedBox(
            height: (tall ? 192 : 130) + 14,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              itemCount: pics.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, k) => Semantics(
                button: true,
                label: 'Open ${_noun(item).toLowerCase()} ${k + 1}',
                child: InkWell(
                  onTap: () => _openViewer(item, k),
                  child: Pic(
                      assetId: pics[k].id,
                      w: 320,
                      width: tall ? 96 : 104,
                      height: tall ? 192 : 130,
                      kind: item.sourceType),
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        if (!item.hasDetails)
          _loadingDetails
              ? const Padding(
                  padding: EdgeInsets.only(top: 4), child: Bars(rows: 2))
              : Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
                  child: Text(
                      'The full text is on your server. It opens when you’re back online.',
                      style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
                ),
        for (final g in groups) _textRow(item, g),
        if (item.sourceUrl != null || pdf.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _openOriginal,
                icon: const Icon(Icons.open_in_new, size: 20),
                label: Text(_originalLabel(item.sourceType)),
              ),
            ),
          ),
        if (item.tags.isNotEmpty) ...[
          const ListHeading('Topics'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(spacing: 8, children: [
              for (final tag in item.tags)
                ActionChip(
                  label: Text(topicName(tag)),
                  backgroundColor: tag == item.topic
                      ? c.primaryContainer
                      : c.surfaceContainerHighest,
                  labelStyle: SflText.chip.copyWith(
                      color: tag == item.topic
                          ? c.onPrimaryContainer
                          : c.onSurface),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => TopicScreen(topic: tag))),
                ),
            ]),
          ),
        ],
        if (item.collections.isNotEmpty) ...[
          const ListHeading('Collections'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(spacing: 8, children: [
              for (final col in item.collections)
                ActionChip(
                  avatar: const Icon(Icons.folder_outlined, size: 18),
                  backgroundColor: c.surfaceContainerHighest,
                  label: Text(col.name),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => TopicScreen(collection: col))),
                ),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _textRow(Item item, _TextGroup g) {
    final c = context.colors;
    final t = context.text;
    final words = g.parts.fold(0, (n, p) => n + wordCount(p.text));
    final many = g.parts.length;
    final first = g.parts.first.label;
    final size = first.startsWith('SLIDE') && many > 0
        ? '$many ${many == 1 ? 'slide' : 'slides'}'
        : first.startsWith('PAGE')
            ? '$many ${many == 1 ? 'page' : 'pages'}'
            : first.startsWith('SCREENSHOT')
                ? '$many ${many == 1 ? 'shot' : 'shots'}'
                : first.startsWith('POST') && many > 1
                    ? '$many posts'
                    : g.name == 'Transcript' && item.durationS != null
                        ? '${(item.durationS! / 60).round()} min'
                        : '$words ${words == 1 ? 'word' : 'words'}';
    final short = words <= 150;
    final open = _openTexts.contains(g.name);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InkWell(
        onTap: () => short
            ? setState(() =>
                open ? _openTexts.remove(g.name) : _openTexts.add(g.name))
            : _openText(item, g),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(children: [
              Expanded(child: Text(g.name, style: t.titleMedium)),
              Text(size,
                  style: t.bodySmall?.tnum.copyWith(color: c.onSurfaceVariant)),
              const SizedBox(width: 6),
              Icon(
                  short
                      ? (open ? Icons.expand_less : Icons.expand_more)
                      : Icons.chevron_right,
                  size: 20,
                  color: c.onSurfaceVariant),
            ]),
          ),
        ),
      ),
      if (short && open)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          child: SelectableText(
              g.parts
                  .map((p) => many > 1 ? '${partHeading(p.label)}\n${p.text}' : p.text)
                  .join('\n\n'),
              style: t.bodyMedium),
        ),
    ]);
  }

  // C8
  List<Widget> _note(Item item) {
    final t = context.text;
    final text = item.contents.map((c) => c.text).join('\n\n');
    return [
      _titleArea(item),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: text.isNotEmpty
            ? SelectableText(text, style: SflText.gist)
            : _loadingDetails
                ? const SizedBox(height: 60)
                : Text(item.card?.gist ?? '', style: SflText.gist),
      ),
      if (item.tags.isNotEmpty) ...[
        const ListHeading('Topics'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(spacing: 8, children: [
            for (final tag in item.tags)
              ActionChip(
                label: Text(topicName(tag)),
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => TopicScreen(topic: tag))),
              ),
          ]),
        ),
      ],
      if ((_close ?? []).isNotEmpty) ...[
        const SizedBox(height: 8),
        const ListHeading('Close to this'),
        for (final i in _close!)
          CardRow(
              item: i,
              date: 'list',
              onOpen: (row) => openCard(row, item: i, from: row)),
      ],
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Text('Your words, as you wrote them.',
            style: t.bodySmall
                ?.copyWith(color: context.colors.onSurfaceVariant)),
      ),
    ];
  }

  Widget _bar(Item item) {
    final c = context.colors;
    final note = item.sourceType == 'note';
    final yellow = item.card?.lowConfidence == true && !item.isRead;
    final buttons = <Widget>[
      if (!note)
        IconOver(
            icon: Icons.open_in_new,
            label: 'Original',
            width: yellow ? 66 : 62,
            background: yellow ? c.tertiaryContainer : null,
            color: yellow ? c.onTertiaryContainer : null,
            onTap: _openOriginal),
      item.isArchived
          ? IconOver(
              icon: Icons.unarchive_outlined,
              label: 'Unarchive',
              width: 68,
              onTap: () => _deal(Deal.unarchive))
          : IconOver(
              icon: Icons.archive_outlined,
              label: 'Archive',
              onTap: () => _deal(Deal.archive)),
      IconOver(
          icon: Icons.schedule, label: 'Later', onTap: () => _deal(Deal.later)),
    ];
    final main = item.isRead && !_finishing
        ? FilledButton.tonal(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: () => _deal(Deal.unread),
            child: const Text('Mark unread'))
        : Semantics(
            button: true,
            label: 'Done',
            excludeSemantics: true,
            onTap: _done,
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
              onPressed: _done,
              // The label gives way to a tick that draws itself.
              child: AnimatedSwitcher(
                duration: Motion.of(context, Motion.fast),
                child: _finishing
                    ? InkCheck(
                        key: const ValueKey('done'),
                        size: 26,
                        stroke: 2.8,
                        color: c.onPrimary)
                    : const Row(
                        key: ValueKey('label'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                            Icon(Icons.check_rounded, size: 20),
                            SizedBox(width: 8),
                            Text('Done'),
                          ]),
              ),
            ),
          );
    return DecoratedBox(
      decoration: BoxDecoration(color: context.sfl.card, boxShadow: [
        BoxShadow(
            color: Color.fromRGBO(28, 25, 23,
                Theme.of(context).brightness == Brightness.dark ? 0.5 : 0.07),
            blurRadius: 16,
            offset: const Offset(0, -4)),
      ]),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
          child: largeText(context)
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: buttons),
                  const SizedBox(height: 10),
                  SizedBox(width: double.infinity, child: main),
                ])
              : Row(children: [
                  for (final b in buttons) ...[b, const SizedBox(width: 2)],
                  const SizedBox(width: 8),
                  Expanded(child: main),
                ]),
        ),
      ),
    );
  }
}

String dayAndDateLongCard(DateTime d, DateTime now) {
  const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  return '${days[d.weekday - 1]} ${longDate(d, now)}';
}
