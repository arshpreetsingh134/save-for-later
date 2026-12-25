import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../actions.dart';
import '../deck.dart';
import '../events.dart';
import '../hub.dart';
import '../ink.dart';
import '../models.dart';
import '../motion.dart';
import '../open.dart';
import '../parts.dart';
import '../refresh.dart';
import '../settings.dart';
import '../tally.dart';
import '../theme.dart';
import '../widgets.dart';
import '../words.dart';
import 'waiting_screen.dart';

/// What was just done to a card, shown under the tally with its way back.
typedef _Note = ({
  String text,
  String? action,
  VoidCallback? onAction,
  String? more,
  VoidCallback? onMore
});

/// Today: a small deck of cards, one of them on top, and an end.
class DigestScreen extends StatefulWidget {
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenLibrary;
  const DigestScreen(
      {super.key, required this.onOpenSettings, required this.onOpenLibrary});

  @override
  State<DigestScreen> createState() => DigestScreenState();
}

class DigestScreenState extends State<DigestScreen> {
  final _scroll = ScrollController();
  final _deck = GlobalKey<DeckState>();
  Timer? _poll;
  Timer? _noteTimer;
  _Note? _note;

  /// The last card of the batch went while this screen was up: the end
  /// screen then draws its closing stroke, once.
  bool _celebrate = false;
  bool _hadOpen = false;
  bool _fetching = false;

  @override
  void initState() {
    super.initState();
    Hub.i.addListener(_changed);
    _hadOpen = _open.isNotEmpty;
    _watch();
    Events.log('today_opened', origin: 'today');
  }

  @override
  void dispose() {
    Hub.i.removeListener(_changed);
    _poll?.cancel();
    _noteTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  List<Item> get _open =>
      Hub.i.todayAll.where((i) => !i.isDealtWith).toList();

  void _changed() {
    final open = _open.isNotEmpty;
    if (_hadOpen && !open && Hub.i.today.isNotEmpty) _celebrate = true;
    if (open) _celebrate = false;
    _hadOpen = open;
    if (mounted) setState(() {});
    _watch();
  }

  /// While the first card is being made, look again every 5 seconds. Once
  /// the batch is finished, find out whether "One more" has anything to give.
  void _watch() {
    final hub = Hub.i;
    final waitingForFirst = hub.loaded && hub.today.isEmpty && hub.making.isNotEmpty;
    if (waitingForFirst && _poll == null) {
      _poll = Timer.periodic(const Duration(seconds: 5), (_) => Hub.i.refresh());
    } else if (!waitingForFirst) {
      _poll?.cancel();
      _poll = null;
    }
    if (hub.loaded && hub.today.isNotEmpty && _open.isEmpty && hub.moreToRead == null) {
      hub.lookForMore();
    }
  }

  void scrollToTop() {
    if (!_scroll.hasClients) return;
    if (Motion.reduced(context)) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(0, duration: Motion.base, curve: Motion.enter);
    }
  }

  Future<void> refresh() => Hub.i.refresh();

  void _read(Item item, BuildContext from) => openCard(context,
      item: item, fromToday: true, origin: 'today', from: from, radius: Corners.card);

  void _reopen(BuildContext row, Item item) =>
      openCard(context, item: item, fromToday: true, origin: 'today', from: row);

  /// What a deal says. While there are cards left it is shown under the
  /// tally, where it covers nothing; after the last one, at the bottom.
  void _tell(String text,
      {String? action, VoidCallback? onAction, String? more, VoidCallback? onMore}) {
    if (!mounted || _open.isEmpty) {
      say(text, action: action, onAction: onAction, more: more, onMore: onMore);
      return;
    }
    messengerKey.currentState?.clearSnackBars();
    _noteTimer?.cancel();
    setState(() => _note = (
          text: text,
          action: action,
          onAction: onAction,
          more: more,
          onMore: onMore
        ));
    SemanticsService.sendAnnouncement(View.of(context), text, TextDirection.ltr);
    // With TalkBack on it stays until the next thing happens.
    if (!MediaQuery.accessibleNavigationOf(context)) {
      _noteTimer = Timer(const Duration(seconds: 6), () {
        if (mounted) setState(() => _note = null);
      });
    }
  }

  void _deal(Item item, Deal what) =>
      deal(item, what, origin: 'today', tell: _tell);

  Future<void> _oneMore() async {
    if (_fetching) return;
    setState(() => _fetching = true);
    Events.log('one_more', origin: 'today');
    final got = await Hub.i.oneMore();
    if (!mounted) return;
    setState(() => _fetching = false);
    if (!got) say('Nothing else is waiting to be read.');
  }

  Widget _settings() => IconButton(
        tooltip: 'Settings',
        icon: const Icon(Icons.settings_outlined),
        onPressed: widget.onOpenSettings,
      );

  @override
  Widget build(BuildContext context) {
    final hub = Hub.i;
    final items = hub.today;
    final open = _open;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: TallyRefresh(
          onRefresh: refresh,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: LayoutBuilder(builder: (context, box) {
                final Widget child;
                if (!hub.loaded) {
                  child = hub.offline ? _unreachable() : _firstLoad(box);
                } else if (items.isEmpty) {
                  child = hub.libraryEmpty == true || hub.making.isNotEmpty
                      ? _firstDay()
                      : _nothingToRead();
                } else if (open.isEmpty) {
                  child = _end(items);
                } else {
                  child = _day(items, open, box);
                }
                return SingleChildScrollView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: child,
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  /// The tally, where you are in it, and Settings.
  Widget _top({int total = 5, int done = 0, String? place, bool tally = true}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
        child: Row(children: [
          if (tally) Tally(total: total, done: done, height: 34),
          const SizedBox(width: 12),
          Expanded(
            child: place == null
                ? const SizedBox.shrink()
                : Text(place,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelLarge?.tnum
                        .copyWith(color: context.colors.onSurfaceVariant)),
          ),
          _settings(),
        ]),
      );

  Widget _heading(String title, String line) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
              header: true,
              child: Text(title, style: context.text.headlineMedium)),
          const SizedBox(height: 4),
          Text(line,
              style: context.text.bodyMedium
                  ?.copyWith(color: context.colors.onSurfaceVariant)),
        ]),
      );

  // B1, B2, B5, I1
  Widget _day(List<Item> batch, List<Item> open, BoxConstraints box) {
    final c = context.colors;
    final t = context.text;
    final next = open.first;
    final extra = !batch.any((i) => i.id == next.id);
    final dealt = batch.where((i) => i.isDealtWith).length;
    final seconds = open.fold(0, (n, i) => n + (i.card?.readTimeS ?? 60));
    final large = largeText(context);
    final place =
        todayPlace(index: dealt, total: batch.length, extra: extra);
    final note = _note;
    final still = Motion.reduced(context);

    final status = AnimatedSwitcher(
      duration: Motion.of(context, Motion.base),
      switchInCurve: Motion.enter,
      switchOutCurve: Motion.exit,
      layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.centerLeft, children: [...previous, ?current]),
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
            position: Tween(
                    begin: still ? Offset.zero : const Offset(0, 0.3),
                    end: Offset.zero)
                .animate(a),
            child: child),
      ),
      child: note == null
          ? Align(
              key: const ValueKey('date'),
              alignment: Alignment.centerLeft,
              child: Text(
                  batch.length < 5 && dealt == 0 && !extra
                      ? '${todayLine(DateTime.now())} · everything else is read'
                      : '${todayLine(DateTime.now())} · ${timeLeft(seconds)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodyMedium?.tnum.copyWith(color: c.onSurfaceVariant)),
            )
          : Row(key: ValueKey(note.text), children: [
              Expanded(
                child: Text(note.text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodyMedium?.copyWith(color: c.onSurface)),
              ),
              for (final (label, onTap) in [
                if (note.action != null) (note.action!, note.onAction),
                if (note.more != null) (note.more!, note.onMore),
              ])
                TextButton(
                  // Two of them share the line with the card's name.
                  style: note.more == null
                      ? null
                      : TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 10)),
                  onPressed: () {
                    _noteTimer?.cancel();
                    setState(() => _note = null);
                    onTap?.call();
                  },
                  child: Text(label),
                ),
            ]),
    );

    final read = FilledButton.icon(
      style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
      onPressed: () => _read(next, _deck.currentContext ?? context),
      icon: const Icon(Icons.menu_book_rounded, size: 20),
      label: const Text('Read'),
    );
    final three = [
      IconOver(
          icon: Icons.archive_outlined,
          label: 'Archive',
          width: 64,
          onTap: () => _deck.currentState?.send(Deal.archive)),
      IconOver(
          icon: Icons.schedule_rounded,
          label: 'Later',
          onTap: () => _deck.currentState?.send(Deal.later)),
      IconOver(
          icon: Icons.check_rounded,
          label: 'Done',
          onTap: () => _deck.currentState?.send(Deal.done)),
    ];

    // The deck fills the screen. When the text is large it is given a
    // fair height instead, and the page scrolls.
    final height = math.max(box.maxHeight, large ? 820.0 : 540.0);
    return SizedBox(
      height: height,
      child: Column(children: [
        _top(
            total: batch.length,
            done: dealt,
            place: place),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
          child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48), child: status),
        ),
        if (Hub.i.offline) OfflineLine(changes: Hub.i.changes, onRetry: refresh),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Deck(
              key: _deck,
              items: open,
              place: place,
              onRead: _read,
              onDeal: _deal,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 16, 12),
          // At large text the three get a row of their own.
          child: large
              ? Column(children: [
                  Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: three),
                  const SizedBox(height: 8),
                  SizedBox(width: double.infinity, child: read),
                ])
              : Row(children: [
                  three[0],
                  three[1],
                  three[2],
                  const SizedBox(width: 10),
                  Expanded(child: read),
                ]),
        ),
      ]),
    );
  }

  // B4: the end of the day's batch.
  Widget _end(List<Item> items) {
    final c = context.colors;
    final t = context.text;
    final all = Hub.i.todayAll;
    final time = TimeOfDay(hour: Settings.digestHour, minute: Settings.digestMinute)
        .format(context)
        .toLowerCase();
    final five = items.length == 5;
    final waiting = Hub.i.waiting.where((w) => w.needsYou).toList();
    final read = all.where((i) => i.isRead && !i.isArchived).toList();
    final later = all.where((i) => i.isResting && !i.isRead && !i.isArchived).length;
    final archived = all.where((i) => i.isArchived).length;
    final recap = recapLine(
        read: read.length,
        later: later,
        archived: archived,
        seconds: read.fold(0, (n, i) => n + (i.card?.readTimeS ?? 60)));
    final topics = recapTopics([for (final i in read) i.topic ?? '']);
    final fresh = _celebrate;
    var n = 0;
    Widget step(Widget child) => Appear(index: n++, enabled: fresh, child: child);

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
        child: Align(alignment: Alignment.centerRight, child: _settings()),
      ),
      const SizedBox(height: 4),
      Tally(
          total: items.length,
          done: items.length,
          height: 72,
          drawLast: fresh,
          label: 'Today’s cards are done'),
      const SizedBox(height: 8),
      InkArt(Art.allDone,
          height: 148,
          animate: fresh,
          delay: const Duration(milliseconds: 500)),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(children: [
          step(Semantics(
            header: true,
            child: Text('That’s today.',
                textAlign: TextAlign.center, style: t.displaySmall),
          )),
          const SizedBox(height: 10),
          if (recap.isNotEmpty)
            step(Text(recap,
                textAlign: TextAlign.center,
                style: t.bodyLarge?.tnum.copyWith(color: c.onSurface))),
          if (topics.isNotEmpty)
            step(Text(topics,
                textAlign: TextAlign.center,
                style: t.bodyLarge?.copyWith(color: c.onSurfaceVariant))),
          const SizedBox(height: 10),
          step(Text(
              nextBatchLine(five: five, notify: Settings.notify, time: time),
              textAlign: TextAlign.center,
              style: t.bodyMedium?.tnum.copyWith(color: c.onSurfaceVariant))),
        ]),
      ),
      const SizedBox(height: 6),
      // One more, for the days there is time for it. Asked for, never pushed.
      SizedBox(
        height: 48,
        child: Hub.i.moreToRead == true
            ? step(TextButton(
                onPressed: _fetching ? null : _oneMore,
                child: _fetching
                    ? const Ring(size: 22)
                    : const Text('One more'),
              ))
            : null,
      ),
      if (Hub.i.offline) OfflineLine(changes: Hub.i.changes, onRetry: refresh),
      const ListHeading('Today’s cards'),
      for (final i in all)
        DealtRow(
            key: ValueKey('e${i.id}'),
            item: i,
            onOpen: (row) => _reopen(row, i)),
      if (waiting.isNotEmpty) ...[
        const SizedBox(height: 14),
        NeedsRow(
          title: waiting.length == 1 && waiting.first.needsCapture && waiting.first.isPost
              ? '1 post needs screenshots'
              : waiting.length == 1
                  ? needsWords(context, waiting).title
                  : '${waiting.length} things need you',
          line: 'About a minute’s work, whenever you like',
          onTap: () => openWaiting(context, waiting),
        ),
      ],
      const SizedBox(height: 96),
    ]);
  }

  // B6
  Widget _firstDay() {
    final c = context.colors;
    final making = Hub.i.making;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _top(),
      const SizedBox(height: 8),
      Center(
          child: InkArt(making.isEmpty ? Art.share : Art.making, height: 132)),
      _heading(
          making.isEmpty ? 'Save your first thing' : 'Your first card is on its way',
          todayLine(DateTime.now())),
      for (final i in making.take(3))
        CardRow(
            item: i,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => WaitingScreen(item: i)))),
      if (making.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Text(
              'It appears here as soon as it’s ready. From tomorrow, five cards wait for you each morning: three you just saved and two you may have forgotten.',
              style: context.text.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
        ),
      HowToBox(
          title: making.isEmpty
              ? 'How to save something'
              : 'Save something else while you wait'),
      const SizedBox(height: 96),
    ]);
  }

  // B7
  Widget _nothingToRead() {
    final b = Hub.i.batch;
    final now = DateTime.now();
    var line = 'You’re up to date.';
    if (b?.nextReturn != null) {
      final day = '${dayAndDateLong(b!.nextReturn!, now)}.';
      line += b.nextReturnCount <= 1
          ? ' One card is resting until $day'
          : ' ${b.nextReturnCount} cards are resting. The next one is back $day';
    }
    return Column(children: [
      _top(tally: false),
      if (Hub.i.offline) OfflineLine(changes: Hub.i.changes, onRetry: refresh),
      const SizedBox(height: 24),
      Centered(art: Art.upToDate, title: 'Nothing to read today', body: line),
      const SizedBox(height: 32),
      const HowToBox(title: 'To have something here tomorrow'),
      const SizedBox(height: 8),
      Center(
        child: TextButton(
            onPressed: widget.onOpenLibrary,
            child: const Text('Look through the library')),
      ),
      const SizedBox(height: 96),
    ]);
  }

  // B8: the shape of the deck, while the first answer is on its way.
  Widget _firstLoad(BoxConstraints box) => Semantics(
        label: 'Getting today’s cards',
        child: SizedBox(
          height: math.max(box.maxHeight, 540),
          child: Column(children: [
            _top(),
            const SizedBox(height: 48),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 22),
                child: Breathing(
                  child: Container(
                    decoration: BoxDecoration(
                        color: context.sfl.card,
                        borderRadius: BorderRadius.circular(Corners.card)),
                    clipBehavior: Clip.antiAlias,
                    child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: Bone(height: 0, radius: 0)),
                          Expanded(
                            flex: 6,
                            child: Padding(
                              padding: EdgeInsets.all(22),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Bone(height: 12, width: 150, radius: 6),
                                    SizedBox(height: 14),
                                    Bone(height: 24, width: 240),
                                    SizedBox(height: 18),
                                    Bone(height: 14),
                                    SizedBox(height: 10),
                                    Bone(height: 14),
                                    SizedBox(height: 10),
                                    Bone(height: 14, width: 180),
                                  ]),
                            ),
                          ),
                        ]),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 76),
          ]),
        ),
      );

  Widget _unreachable() => Column(children: [
        _top(),
        const SizedBox(height: 48),
        Centered(
          art: Art.offline,
          title: Hub.i.wrongToken
              ? 'Your server doesn’t recognise this phone’s token.'
              : 'Can’t reach your server',
          body: Hub.i.wrongToken
              ? null
              : 'Check that Tailscale is on, and that your server is awake.',
          actions: [
            FilledButton.tonal(onPressed: refresh, child: const Text('Try again')),
            TextButton(
                onPressed: widget.onOpenSettings, child: const Text('Settings')),
          ],
        ),
      ]);
}

/// "Friday 1 January".
String dayAndDateLong(DateTime d, DateTime now) {
  const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  return '${days[d.weekday - 1]} ${longDate(d, now)}';
}
