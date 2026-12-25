import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../actions.dart';
import '../events.dart';
import '../hub.dart';
import '../models.dart';
import '../settings.dart';
import '../tally.dart';
import '../theme.dart';
import '../widgets.dart';
import '../words.dart';
import 'card_screen.dart';
import 'waiting_screen.dart';

/// Today: five cards, one of them next, and an end.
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
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    Hub.i.addListener(_changed);
    _watch();
    Events.log('today_opened', origin: 'today');
  }

  @override
  void dispose() {
    Hub.i.removeListener(_changed);
    _poll?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
    _watch();
  }

  /// While the first card is being made, look again every 5 seconds.
  void _watch() {
    final waitingForFirst = Hub.i.loaded && Hub.i.today.isEmpty && Hub.i.making.isNotEmpty;
    if (waitingForFirst && _poll == null) {
      _poll = Timer.periodic(const Duration(seconds: 5), (_) => Hub.i.refresh());
    } else if (!waitingForFirst) {
      _poll?.cancel();
      _poll = null;
    }
  }

  void scrollToTop() {
    if (_scroll.hasClients) {
      _scroll.animateTo(0,
          duration: Durations.medium2, curve: Easing.standard);
    }
  }

  Future<void> refresh() => Hub.i.refresh();

  void _open(Item item) => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          CardScreen(item: item, fromToday: true, origin: 'today')));

  Widget _settings() => IconButton(
        tooltip: 'Settings',
        icon: const Icon(Icons.settings_outlined),
        onPressed: widget.onOpenSettings,
      );

  @override
  Widget build(BuildContext context) {
    final hub = Hub.i;
    final items = hub.today;
    final open = items.where((i) => !i.isDealtWith).toList();
    final dealt = items.where((i) => i.isDealtWith).toList();

    List<Widget> children;
    if (!hub.loaded) {
      children = hub.offline ? _unreachable() : _firstLoad();
    } else if (items.isEmpty) {
      children = hub.libraryEmpty == true || hub.making.isNotEmpty
          ? _firstDay()
          : _nothingToRead();
    } else if (open.isEmpty) {
      children = _end(items);
    } else {
      children = _day(items, open, dealt);
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: refresh,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 96),
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _top(int total, int done, {bool tally = true}) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (tally)
            Transform.translate(
              offset: const Offset(-5, 0),
              child: Tally(total: total, done: done, height: 56),
            ),
          const Spacer(),
          _settings(),
        ]),
      );

  Widget _heading(String title, String line) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
              header: true,
              child: Text(title, style: context.text.headlineMedium)),
          const SizedBox(height: 2),
          Text(line,
              style: context.text.bodyMedium
                  ?.copyWith(color: context.colors.onSurfaceVariant)),
        ]),
      );

  // B1, B2, B5, I1
  List<Widget> _day(List<Item> items, List<Item> open, List<Item> dealt) {
    final now = DateTime.now();
    final next = open.first;
    final seconds = open.fold(0, (n, i) => n + (i.card?.readTimeS ?? 60));
    return [
      _top(items.length, dealt.length),
      _heading(
          todayHeading(
              total: items.length, done: dealt.length, secondsLeft: seconds),
          todayLine(now)),
      if (Hub.i.offline)
        OfflineLine(changes: Hub.i.changes, onRetry: refresh),
      AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : Durations.medium2,
        switchInCurve: Easing.standard,
        child: NextCard(
          key: ValueKey(next.id),
          item: next,
          onRead: () => _open(next),
          onDone: () => deal(next, Deal.done, origin: 'today'),
          onLater: () => deal(next, Deal.later, origin: 'today'),
          onArchive: () => deal(next, Deal.archive, origin: 'today'),
        ),
      ),
      const SizedBox(height: 6),
      for (final i in open.skip(1)) _swipeRow(i),
      if (items.length < 5 && dealt.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
          child: Text(
              'You’ve read everything else you saved. Anything you save now is ready to read in a minute or two, and shows up here tomorrow.',
              style: context.text.bodyMedium
                  ?.copyWith(color: context.colors.onSurfaceVariant)),
        ),
      if (dealt.isNotEmpty) ...[
        const ListHeading('Earlier today'),
        for (final i in dealt.reversed)
          DealtRow(key: ValueKey('d${i.id}'), item: i, onTap: () => _open(i)),
      ],
    ];
  }

  Widget _swipeRow(Item i) {
    final c = context.colors;
    Widget side(Color color, Color on, IconData icon, String word, bool left) =>
        Container(
          color: color,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          alignment: left ? Alignment.centerLeft : Alignment.centerRight,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (left) Icon(icon, color: on),
            if (left) const SizedBox(width: 8),
            Text(word, style: context.text.labelLarge?.copyWith(color: on)),
            if (!left) const SizedBox(width: 8),
            if (!left) Icon(icon, color: on),
          ]),
        );
    return Semantics(
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Done'): () => deal(i, Deal.done, origin: 'today'),
        const CustomSemanticsAction(label: 'Later'): () => deal(i, Deal.later, origin: 'today'),
        const CustomSemanticsAction(label: 'Archive'): () =>
            deal(i, Deal.archive, origin: 'today'),
      },
      child: Dismissible(
        key: ValueKey('o${i.id}'),
        background: side(c.primary, c.onPrimary, Icons.check, 'Done', true),
        secondaryBackground:
            side(c.secondary, c.onSecondary, Icons.schedule, 'Later', false),
        onUpdate: (d) {
          if (d.reached && !d.previousReached) HapticFeedback.lightImpact();
        },
        onDismissed: (dir) => deal(
            i, dir == DismissDirection.startToEnd ? Deal.done : Deal.later,
            origin: 'today'),
        child: CardRow(item: i, date: 'today', onTap: () => _open(i)),
      ),
    );
  }

  // B4
  List<Widget> _end(List<Item> items) {
    final c = context.colors;
    final time = TimeOfDay(hour: Settings.digestHour, minute: Settings.digestMinute)
        .format(context)
        .toLowerCase();
    final five = items.length == 5;
    final waiting = Hub.i.waiting.where((w) => w.needsYou).toList();
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
        child: Align(alignment: Alignment.centerRight, child: _settings()),
      ),
      const SizedBox(height: 20),
      Center(child: Tally(total: items.length, done: items.length, height: 160)),
      const SizedBox(height: 30),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(children: [
          Semantics(
            header: true,
            child: Text(five ? 'That’s today’s five.' : 'That’s all for today.',
                textAlign: TextAlign.center, style: context.text.displaySmall),
          ),
          const SizedBox(height: 8),
          Text(
              five
                  ? (Settings.notify
                      ? 'The next five are here at $time tomorrow.'
                      : 'The next five are here tomorrow.')
                  : 'Anything you save now shows up here tomorrow.',
              textAlign: TextAlign.center,
              style: context.text.bodyLarge?.copyWith(color: c.onSurfaceVariant)),
        ]),
      ),
      const SizedBox(height: 30),
      if (Hub.i.offline) OfflineLine(changes: Hub.i.changes, onRetry: refresh),
      for (final i in items)
        DealtRow(key: ValueKey('e${i.id}'), item: i, onTap: () => _open(i)),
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
    ];
  }

  // B6
  List<Widget> _firstDay() {
    final c = context.colors;
    final making = Hub.i.making;
    return [
      _top(5, 0),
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
    ];
  }

  // B7
  List<Widget> _nothingToRead() {
    final b = Hub.i.batch;
    final now = DateTime.now();
    var line = 'You’re up to date.';
    if (b?.nextReturn != null) {
      final day = '${dayAndDateLong(b!.nextReturn!, now)}.';
      line += b.nextReturnCount <= 1
          ? ' One card is resting until $day'
          : ' ${b.nextReturnCount} cards are resting. The next one is back $day';
    }
    return [
      _top(5, 0, tally: false),
      if (Hub.i.offline) OfflineLine(changes: Hub.i.changes, onRetry: refresh),
      const SizedBox(height: 56),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(children: [
          Semantics(
              header: true,
              child: Text('Nothing to read today',
                  textAlign: TextAlign.center,
                  style: context.text.displaySmall)),
          const SizedBox(height: 12),
          Text(line,
              textAlign: TextAlign.center,
              style: context.text.bodyLarge
                  ?.copyWith(color: context.colors.onSurfaceVariant)),
        ]),
      ),
      const SizedBox(height: 44),
      const HowToBox(title: 'To have something here tomorrow'),
      const SizedBox(height: 8),
      Center(
        child: TextButton(
            onPressed: widget.onOpenLibrary,
            child: const Text('Look through the library')),
      ),
    ];
  }

  // B8
  List<Widget> _firstLoad() => [
        Semantics(label: 'Getting today’s cards', child: _top(5, 0)),
        const SizedBox(height: 90),
        const Bars(rows: 5),
      ];

  List<Widget> _unreachable() => [
        _top(5, 0),
        const SizedBox(height: 60),
        Centered(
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
      ];
}

/// "Friday 1 January".
String dayAndDateLong(DateTime d, DateTime now) {
  const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  return '${days[d.weekday - 1]} ${longDate(d, now)}';
}
