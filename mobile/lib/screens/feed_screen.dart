import 'dart:async';

import 'package:animations/animations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../cache.dart';
import '../hub.dart';
import '../ink.dart';
import '../models.dart';
import '../motion.dart';
import '../open.dart';
import '../parts.dart';
import '../refresh.dart';
import '../settings.dart';
import '../theme.dart';
import '../widgets.dart';
import '../words.dart';
import 'cleanup_screen.dart';
import 'settings_screen.dart';
import 'topics_screen.dart';
import 'waiting_screen.dart';

const _kinds = <String, List<String>>{
  'Videos': ['youtube', 'video'],
  'Instagram': ['instagram_post', 'instagram_reel'],
  'Articles': ['article'],
  'PDFs': ['pdf'],
  'Screenshots': ['image'],
  'X posts': ['tweet'],
  'Notes': ['note'],
};
const _chipKinds = ['Videos', 'Instagram', 'Articles', 'PDFs', 'Notes'];
const _shows = {'all': 'Everything', 'unread': 'Unread', 'done': 'Done', 'archived': 'Archived'};
const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December'];

/// The heading a card falls under: Today, Yesterday, Earlier this week…
String _bucket(DateTime? t, DateTime now) {
  if (t == null) return 'Earlier';
  final n = daysBetween(t, now);
  if (n <= 0) return 'Today';
  if (n == 1) return 'Yesterday';
  final monday = now.weekday - 1;
  if (n <= monday) return 'Earlier this week';
  if (n <= monday + 7) return 'Last week';
  if (t.year == now.year && t.month == now.month) {
    return 'Earlier in ${_months[t.month - 1]}';
  }
  return t.year == now.year
      ? _months[t.month - 1]
      : '${_months[t.month - 1]} ${t.year}';
}

/// Library: everything saved, newest first, with Recent and Topics.
class FeedScreen extends StatefulWidget {
  final VoidCallback onOpenSettings;
  const FeedScreen({super.key, required this.onOpenSettings});

  @override
  State<FeedScreen> createState() => FeedScreenState();
}

class FeedScreenState extends State<FeedScreen> with WidgetsBindingObserver {
  final _scroll = ScrollController();
  final _topicsScroll = ScrollController();
  final _chipsScroll = ScrollController();
  final _chipsRow = GlobalKey();

  /// Goes up when the Topics view should ask the server again.
  final _topicsReload = ValueNotifier<int>(0);
  Api _api = Api();
  int _tab = 0; // 0 Recent, 1 Topics
  String _show = 'all';
  final _kindsOn = <String>{};
  String _saved = 'any'; // any, month, old
  List<Item> _items = [];
  String? _cursor;
  bool _loaded = false;
  bool _loadingMore = false;
  bool _offline = false;
  bool _serverFilters = true;
  int? _totalOfKind;
  ({bool due, List<Item> items})? _cleanup;
  Timer? _poll;
  int _run = 0;

  /// True until the first rows have come in: only those rows are staggered.
  bool _arriving = true;
  bool _arrived = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Hub.i.addListener(_changed);
    _start();
  }

  Future<void> _start() async {
    final stored = await Cache.cards();
    if (mounted && !_loaded && stored.isNotEmpty) {
      setState(() => _items = stored);
    }
    await refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Hub.i.removeListener(_changed);
    _poll?.cancel();
    _scroll.dispose();
    _topicsScroll.dispose();
    _chipsScroll.dispose();
    _topicsReload.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  void scrollToTop() {
    _toStart(_scroll, Motion.slow);
    _toStart(_topicsScroll, Motion.slow);
  }

  /// Back to the beginning: gliding, or at once when motion is reduced.
  /// While the two views cross over there can be two lists for a moment.
  void _toStart(ScrollController c, Duration d) {
    for (final p in c.positions.toList()) {
      if (Motion.reduced(context)) {
        p.jumpTo(0);
      } else {
        p.animateTo(0, duration: d, curve: Motion.enter);
      }
    }
  }

  bool get _filtered => _show != 'all' || _kindsOn.isNotEmpty || _saved != 'any';

  List<String> get _types =>
      [for (final k in _kindsOn) ..._kinds[k]!];

  (String?, String?) get _range {
    final now = DateTime.now();
    return switch (_saved) {
      'month' => (dayString(DateTime(now.year, now.month, 1)), null),
      'old' => (null, dayString(DateTime(now.year, now.month - 3, now.day))),
      _ => (null, null),
    };
  }

  /// The same filters, applied on the phone: for the stored cards when
  /// offline, and for a server that doesn't filter by kind yet.
  bool _matches(Item i) {
    if (!i.isReady) return _show == 'all' && _kindsOn.isEmpty;
    if (_types.isNotEmpty && !_types.contains(i.sourceType)) return false;
    final (after, before) = _range;
    final day = i.savedAt == null ? null : dayString(i.savedAt!);
    if (after != null && day != null && day.compareTo(after) < 0) return false;
    if (before != null && day != null && day.compareTo(before) >= 0) return false;
    return switch (_show) {
      'unread' => !i.isRead && !i.isArchived && !i.isResting,
      'done' => i.isRead && !i.isArchived,
      'archived' => i.isArchived,
      _ => !i.isArchived,
    };
  }

  Future<ItemPage> _page({String? cursor, int limit = 30, String? show, bool kinds = true}) {
    final (after, before) = _range;
    return _api.listItems(
      state: show ?? _show,
      types: kinds ? _types : const [],
      savedAfter: after,
      savedBefore: before,
      cursor: cursor,
      limit: limit,
    );
  }

  Future<void> refresh() async {
    _api = Api();
    if (!Settings.isConfigured) return;
    final run = ++_run;
    try {
      final page = await _page();
      if (!mounted || run != _run) return;
      _serverFilters = page.total != null;
      setState(() {
        _items = page.items;
        _cursor = page.nextCursor;
        _loaded = true;
        _offline = false;
      });
      if (!_filtered && Settings.keepOffline) unawaited(Cache.setCards(page.items));
      unawaited(Hub.i.refresh());
      _askCleanup();
      _totalOfKind = null;
      if (_show == 'unread' && _kindsOn.isNotEmpty && page.items.isEmpty && _serverFilters) {
        final all = await _page(limit: 1, show: 'all');
        if (mounted && run == _run) setState(() => _totalOfKind = all.total);
      }
    } catch (_) {
      if (mounted && run == _run) {
        setState(() {
          _offline = true;
          _loaded = true;
        });
      }
    }
    _schedulePoll();
  }

  /// Pulled down: the list, and the topics if they are what is showing.
  Future<void> _pulled() {
    if (_tab == 1) _topicsReload.value++;
    return refresh();
  }

  /// Ask the server once a day whether the weekly clean-up is due.
  Future<void> _askCleanup() async {
    final today = dayString(DateTime.now());
    if (Settings.note('cleanup_asked') == today) return;
    await Settings.setNote('cleanup_asked', today);
    try {
      final c = await _api.cleanup();
      if (mounted && c.due && c.items.isNotEmpty) setState(() => _cleanup = c);
    } catch (_) {}
  }

  void _schedulePoll() {
    _poll?.cancel();
    if (_items.any((i) => i.isPending)) {
      _poll = Timer(const Duration(seconds: 4), refresh);
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _cursor == null) return;
    setState(() => _loadingMore = true);
    try {
      final page = await _page(cursor: _cursor);
      final have = _items.map((i) => i.id).toSet();
      if (!mounted) return;
      setState(() {
        _items = [..._items, ...page.items.where((i) => !have.contains(i.id))];
        _cursor = page.nextCursor;
      });
    } catch (_) {
      // Keep what is on screen; the next scroll tries again.
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _apply(VoidCallback change) {
    setState(() {
      change();
      _cursor = null;
    });
    refresh();
  }

  /// The card's page grows out of [row], the row that was tapped.
  Future<void> _open(BuildContext row, Item item) async {
    await openCard(row, item: item, from: row);
    refresh();
  }

  Future<void> _filters() async {
    final result = await showModalBottomSheet<(String, Set<String>, String)>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _FilterSheet(
          show: _show, kinds: {..._kindsOn}, saved: _saved, count: _count),
    );
    if (result != null) {
      _apply(() {
        _show = result.$1;
        _kindsOn
          ..clear()
          ..addAll(result.$2);
        _saved = result.$3;
      });
    }
  }

  Future<int?> _count(String show, Set<String> kinds, String saved) async {
    final now = DateTime.now();
    try {
      final p = await _api.listItems(
        state: show,
        types: [for (final k in kinds) ..._kinds[k]!],
        savedAfter:
            saved == 'month' ? dayString(DateTime(now.year, now.month, 1)) : null,
        savedBefore: saved == 'old'
            ? dayString(DateTime(now.year, now.month - 3, now.day))
            : null,
        limit: 1,
      );
      return p.total;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    final c = context.colors;
    final still = Motion.reduced(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(children: [
              // The title and the switch stay put; the lists move under them.
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
                  child: Row(children: [
                    Expanded(
                        child: Semantics(
                            header: true,
                            child: Text('Library',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.headlineMedium))),
                    IconButton(
                      tooltip: 'Settings',
                      icon: const Icon(Icons.settings_outlined),
                      onPressed: widget.onOpenSettings,
                    ),
                  ]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Segmented(
                  label: 'Show by',
                  options: const ['Recent', 'Topics'],
                  selected: _tab,
                  onSelected: (i) => setState(() => _tab = i),
                ),
              ),
              Expanded(
                child: Stack(children: [
                  TallyRefresh(
                    onRefresh: _pulled,
                    child: PageTransitionSwitcher(
                      duration: still ? Motion.fast : Motion.slow,
                      reverse: _tab == 0,
                      // Both lists fill the space, however little is in them.
                      layoutBuilder: (entries) =>
                          Stack(fit: StackFit.expand, children: entries),
                      transitionBuilder: (child, a, b) => still
                          ? FadeTransition(opacity: a, child: child)
                          : FadeThroughTransition(
                              animation: a,
                              secondaryAnimation: b,
                              fillColor: c.surface,
                              child: child),
                      child: KeyedSubtree(
                        key: ValueKey(_tab),
                        child: _tab == 1 ? _topicsView() : _recentView(),
                      ),
                    ),
                  ),
                  // Rows slip under the header through a short fade, not a rule.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 10,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [c.surface, c.surface.withValues(alpha: 0)]),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _topicsView() => SingleChildScrollView(
        key: const PageStorageKey('library-topics'),
        controller: _topicsScroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 4, bottom: 96),
        child: TopicsList(reload: _topicsReload),
      );

  Widget _recentView() => NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.depth == 0 &&
              n.metrics.axis == Axis.vertical &&
              n.metrics.pixels > n.metrics.maxScrollExtent - 600) {
            _loadMore();
          }
          return false;
        },
        child: CustomScrollView(
          key: const PageStorageKey('library-recent'),
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            ..._recent(),
            const SliverToBoxAdapter(child: SizedBox(height: 96)),
          ],
        ),
      );

  List<Widget> _recent() {
    final now = DateTime.now();
    final hub = Hub.i;
    final c = context.colors;
    final list = _items.map(hub.overlay).where(_matches).toList();
    final needs = hub.waiting.where((w) => w.needsYou).toList();

    final chips = <(String, bool, VoidCallback)>[
      ('Unread', _show == 'unread',
          () => _apply(() => _show = _show == 'unread' ? 'all' : 'unread')),
      if (_serverFilters || _offline)
        for (final k in _chipKinds)
          (k, _kindsOn.contains(k),
              () => _apply(() => _kindsOn.contains(k) ? _kindsOn.remove(k) : _kindsOn.add(k))),
    ]..sort((a, b) => (b.$2 ? 1 : 0) - (a.$2 ? 1 : 0));
    final more = _saved != 'any' || _show == 'done' || _show == 'archived';

    final notices = <Widget>[
      if (needs.isNotEmpty)
        Builder(builder: (context) {
          final w = needsWords(context, needs);
          return NeedsRow(
              title: w.title,
              line: w.line,
              onTap: () => openWaiting(context, needs));
        }),
      if (hub.saves > 0)
        _QuietRow(
          icon: Icons.outbox_outlined,
          title:
              '${hub.saves} ${hub.saves == 1 ? 'save is' : 'saves are'} waiting on this phone',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const WaitingToSendScreen())),
        ),
      if (needs.isEmpty && hub.saves == 0 && _cleanup != null)
        _QuietRow(
          icon: Icons.archive_outlined,
          title: cleanupTitle(_cleanup!.items.length),
          actions: [
            TextButton(
              onPressed: () async {
                final c = _cleanup!;
                setState(() => _cleanup = null);
                await Navigator.of(context).push(MaterialPageRoute(
                    fullscreenDialog: true,
                    builder: (_) => CleanupScreen(items: c.items)));
                refresh();
              },
              child: const Text('Take a look'),
            ),
            IconButton(
              tooltip: 'Not now',
              icon: const Icon(Icons.close_rounded, size: 20),
              onPressed: () {
                setState(() => _cleanup = null);
                _api.answerCleanup(const []).catchError((_) {});
              },
            ),
          ],
        ),
    ];

    // Only the rows that are there when the list first fills come in one
    // after another. Rows that scroll in, page in or change later just appear.
    if (list.isNotEmpty && !_arrived) {
      _arrived = true;
      Future.delayed(const Duration(milliseconds: 700), () => _arriving = false);
    }
    final rows = <Widget>[];
    String? heading;
    for (final i in list) {
      final b = _bucket(i.savedAt, now);
      if (b != heading) {
        heading = b;
        rows.add(_Arrive(
            key: ValueKey('heading:$b'),
            animate: _arriving,
            index: rows.length,
            child: ListHeading(b)));
      }
      rows.add(_Arrive(
          key: ValueKey(i.id),
          animate: _arriving,
          index: rows.length,
          child: CardRow(
              item: i, showState: true, onOpen: (row) => _open(row, i))));
    }

    final nothing = list.isEmpty && _loaded;
    return [
      SliverToBoxAdapter(
        child: SingleChildScrollView(
          controller: _chipsScroll,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 2, 8, 2),
          child: Row(key: _chipsRow, children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Semantics(
                button: true,
                label: 'All filters',
                child: ActionChip(
                  tooltip: 'All filters',
                  backgroundColor: more ? c.primaryContainer : null,
                  label: Icon(Icons.tune_rounded,
                      size: 18,
                      color: more ? c.onPrimaryContainer : c.onSurface),
                  onPressed: _filters,
                ),
              ),
            ),
            for (final (label, on, tap) in chips)
              _Flip(
                key: ValueKey(label),
                within: _chipsRow,
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                      label: Text(label),
                      showCheckmark: false,
                      selected: on,
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        tap();
                        // A chosen chip goes to the front; go there with it.
                        _toStart(_chipsScroll, Motion.base);
                      }),
                ),
              ),
          ]),
        ),
      ),
      // With nothing at all to show, the page itself says the server is away.
      if (_offline && !(nothing && !_filtered))
        SliverToBoxAdapter(
            child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: OfflineLine(changes: hub.changes, onRetry: refresh),
        )),
      for (final n in notices.take(2))
        SliverToBoxAdapter(
            child: Padding(padding: const EdgeInsets.only(top: 6), child: n)),
      if (!_loaded && list.isEmpty)
        const SliverToBoxAdapter(
            child: Padding(
                padding: EdgeInsets.only(top: 12), child: Bars(rows: 6)))
      else if (list.isEmpty)
        SliverToBoxAdapter(child: _empty())
      else
        SliverList.list(children: rows),
      if (_cursor != null && list.isNotEmpty)
        const SliverToBoxAdapter(child: Bars(rows: 3)),
    ];
  }

  Widget _empty() {
    if (!_filtered) {
      return _offline
          ? Padding(
              padding: const EdgeInsets.only(top: 48),
              child: Centered(
                  art: Art.offline,
                  title: 'Can’t reach your server',
                  body:
                      'Check that Tailscale is on, and that your server is awake.',
                  actions: [
                    FilledButton.tonal(
                        onPressed: refresh, child: const Text('Try again')),
                  ]))
          : const Column(children: [
              SizedBox(height: 32),
              Centered(art: Art.emptyLibrary, title: 'Nothing saved yet'),
              SizedBox(height: 28),
              HowToBox(title: 'How to save something'),
            ]);
    }
    final kinds = _kindsOn.toList();
    final what = [
      if (_show != 'all') _shows[_show]!.toLowerCase(),
      kinds.isEmpty ? 'cards' : kinds.join(' or '),
    ].join(' ');
    final n = _totalOfKind;
    void clear() => _apply(() {
          _show = 'all';
          _kindsOn.clear();
          _saved = 'any';
        });
    final showAll = _show != 'all' && kinds.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Centered(
        art: Art.nothingFound,
        title: 'No $what',
        body: _show == 'unread' && kinds.length == 1 && n != null && n > 0
            ? (n == 1
                ? 'The one you saved is done.'
                : 'All $n ${kinds.first} you saved are done.')
            : null,
        actions: [
          if (showAll)
            FilledButton.tonal(
                onPressed: () => _apply(() => _show = 'all'),
                child: Text('Show all ${kinds.join(' and ')}')),
          if (showAll)
            TextButton(onPressed: clear, child: const Text('Clear filters'))
          else
            FilledButton.tonal(
                onPressed: clear, child: const Text('Clear filters')),
        ],
      ),
    );
  }
}

/// One quiet line above the list: saves waiting to send, the weekly
/// clean-up. Either the whole line is the button, or it carries [actions].
class _QuietRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback? onTap;
  final List<Widget> actions;
  const _QuietRow(
      {required this.icon, required this.title, this.onTap, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: c.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(Corners.button),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: EdgeInsets.fromLTRB(14, 4, actions.isEmpty ? 10 : 2, 4),
              child: Row(children: [
                ExcludeSemantics(
                    child: Icon(icon, size: 18, color: c.onSurfaceVariant)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelLarge),
                ),
                ...actions,
                if (actions.isEmpty && onTap != null)
                  Icon(Icons.chevron_right_rounded,
                      size: 20, color: c.onSurfaceVariant),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Wraps a row in [Appear] if the list was still arriving when the row was
/// first built. Decided once, so the row is never rebuilt from scratch when
/// the arriving is over.
class _Arrive extends StatefulWidget {
  final bool animate;
  final int index;
  final Widget child;
  const _Arrive(
      {super.key, required this.animate, required this.index, required this.child});

  @override
  State<_Arrive> createState() => _ArriveState();
}

class _ArriveState extends State<_Arrive> {
  late final bool _animate = widget.animate;
  late final int _index = widget.index;

  @override
  Widget build(BuildContext context) =>
      Appear(enabled: _animate, index: _index, child: widget.child);
}

/// A chip that slides to its new place when the row is put in a new order
/// (chosen filters move to the front). It is laid out where it now belongs
/// and painted from where it was, catching up over a short moment.
class _Flip extends StatefulWidget {
  /// The row the chip's place is measured in.
  final GlobalKey within;
  final Widget child;
  const _Flip({super.key, required this.within, required this.child});

  @override
  State<_Flip> createState() => _FlipState();
}

class _FlipState extends State<_Flip> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Motion.base, value: 1);
  Offset? _place;
  Offset _from = Offset.zero;
  bool _waiting = false;

  Offset get _shift =>
      _waiting ? _from : _from * (1 - Motion.enter.transform(_c.value));

  /// Called while painting, when the chip's place in the row is known.
  Offset _painting(RenderBox box) {
    final row = widget.within.currentContext?.findRenderObject();
    if (row is! RenderBox || !row.attached) return Offset.zero;
    final now = box.localToGlobal(Offset.zero, ancestor: row);
    final was = _place;
    _place = now;
    if (was != null && (was - now).distance > 1 && !Motion.reduced(context)) {
      _from = was - now + _shift;
      if (!_waiting) {
        _waiting = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _waiting = false;
          if (mounted) _c.forward(from: 0);
        });
      }
    }
    return _shift;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _FlipBox(state: this, child: widget.child);
}

class _FlipBox extends SingleChildRenderObjectWidget {
  final _FlipState state;
  const _FlipBox({required this.state, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFlip(state);
}

class _RenderFlip extends RenderProxyBox {
  final _FlipState state;
  _RenderFlip(this.state);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    state._c.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    state._c.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      super.paint(context, offset + state._painting(this));
}

/// D4: every filter in one sheet, with a count that follows each choice.
class _FilterSheet extends StatefulWidget {
  final String show;
  final Set<String> kinds;
  final String saved;
  final Future<int?> Function(String, Set<String>, String) count;
  const _FilterSheet(
      {required this.show,
      required this.kinds,
      required this.saved,
      required this.count});

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String _show = widget.show;
  late final Set<String> _kindsOn = widget.kinds;
  late String _saved = widget.saved;
  int? _n;
  bool _known = false;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    _recount();
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  void _recount() {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 200), () async {
      final n = await widget.count(_show, _kindsOn, _saved);
      if (mounted) {
        setState(() {
          _n = n;
          _known = n != null;
        });
      }
    });
  }

  void _set(VoidCallback f) {
    setState(f);
    _recount();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    final c = context.colors;
    Widget chip(String label, bool on, VoidCallback tap, [String? kind]) =>
        FilterChip(
            avatar: kind == null
                ? null
                : KindGlyph(kind,
                    size: 18, color: on ? c.onPrimary : c.onSurfaceVariant),
            showCheckmark: false,
            label: Text(label),
            selected: on,
            onSelected: (_) {
              HapticFeedback.selectionClick();
              _set(tap);
            });
    Widget head(String s) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 6),
        child: Semantics(
            header: true,
            child: Text(s,
                style: t.titleSmall
                    ?.copyWith(color: context.colors.onSurfaceVariant))));
    return SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                    header: true, child: Text('All filters', style: t.titleLarge)),
                head('Show'),
                Wrap(spacing: 8, runSpacing: 2, children: [
                  for (final s in _shows.entries)
                    chip(s.value, _show == s.key, () => _show = s.key),
                ]),
                head('Kind'),
                Wrap(spacing: 8, runSpacing: 2, children: [
                  for (final k in _kinds.entries)
                    chip(
                        k.key,
                        _kindsOn.contains(k.key),
                        () => _kindsOn.contains(k.key)
                            ? _kindsOn.remove(k.key)
                            : _kindsOn.add(k.key),
                        k.value.first),
                ]),
                head('Saved'),
                Wrap(spacing: 8, runSpacing: 2, children: [
                  chip('Any time', _saved == 'any', () => _saved = 'any'),
                  chip('This month', _saved == 'month', () => _saved = 'month'),
                  chip('Over 3 months ago', _saved == 'old', () => _saved = 'old'),
                ]),
                const SizedBox(height: 24),
                Row(children: [
                  TextButton(
                      onPressed: () => _set(() {
                            _show = 'all';
                            _kindsOn.clear();
                            _saved = 'any';
                          }),
                      child: const Text('Clear')),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: _known && _n == 0
                          ? null
                          : () =>
                              Navigator.pop(context, (_show, _kindsOn, _saved)),
                      child: Text(!_known
                          ? 'Show cards'
                          : _n == 0
                              ? 'Nothing to show'
                              : 'Show $_n ${_n == 1 ? 'card' : 'cards'}'),
                    ),
                  ),
                ]),
              ]),
        ),
      ),
    );
  }
}
