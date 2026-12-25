import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../cache.dart';
import '../hub.dart';
import '../models.dart';
import '../parts.dart';
import '../settings.dart';
import '../theme.dart';
import '../widgets.dart';
import '../words.dart';
import 'card_screen.dart';
import 'cleanup_screen.dart';
import 'settings_screen.dart';
import 'topics_screen.dart';
import 'waiting_screen.dart';

const _kinds = <String, (List<String>, IconData)>{
  'Videos': (['youtube', 'video'], Icons.smart_display_outlined),
  'Instagram': (['instagram_post', 'instagram_reel'], Icons.photo_library_outlined),
  'Articles': (['article'], Icons.article_outlined),
  'PDFs': (['pdf'], Icons.picture_as_pdf_outlined),
  'Screenshots': (['image'], Icons.screenshot_outlined),
  'X posts': (['tweet'], Icons.chat_bubble_outline),
  'Notes': (['note'], Icons.sticky_note_2_outlined),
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Hub.i.addListener(_changed);
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 600) {
        _loadMore();
      }
    });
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
    if (_scroll.hasClients) {
      _scroll.animateTo(0, duration: Durations.medium2, curve: Easing.standard);
    }
  }

  bool get _filtered => _show != 'all' || _kindsOn.isNotEmpty || _saved != 'any';

  List<String> get _types =>
      [for (final k in _kindsOn) ..._kinds[k]!.$1];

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

  Future<void> _open(Item item) async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => item.isReady || item.card != null
            ? CardScreen(item: item)
            : WaitingScreen(item: item)));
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
        types: [for (final k in kinds) ..._kinds[k]!.$1],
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
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: refresh,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: CustomScrollView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Column(children: [
                      SizedBox(
                        height: 64,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
                          child: Row(children: [
                            Expanded(
                                child: Semantics(
                                    header: true,
                                    child: Text('Library',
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
                    ]),
                  ),
                  if (_tab == 1)
                    const SliverToBoxAdapter(child: TopicsList())
                  else
                    ..._recent(),
                  const SliverToBoxAdapter(child: SizedBox(height: 96)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _recent() {
    final now = DateTime.now();
    final hub = Hub.i;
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: InkWell(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const WaitingToSendScreen())),
            child: Notice(
                icon: Icons.outbox_outlined,
                title:
                    '${hub.saves} ${hub.saves == 1 ? 'save is' : 'saves are'} waiting on this phone'),
          ),
        ),
      if (needs.isEmpty && hub.saves == 0 && _cleanup != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Notice(
            icon: Icons.archive_outlined,
            title: cleanupTitle(_cleanup!.items.length),
            actions: [
              ('Take a look', () async {
                final c = _cleanup!;
                setState(() => _cleanup = null);
                await Navigator.of(context).push(MaterialPageRoute(
                    fullscreenDialog: true,
                    builder: (_) => CleanupScreen(items: c.items)));
                refresh();
              }),
              ('Not now', () {
                setState(() => _cleanup = null);
                _api.answerCleanup(const []).catchError((_) {});
              }),
            ],
          ),
        ),
    ];

    final rows = <Widget>[];
    String? heading;
    for (final i in list) {
      final b = _bucket(i.savedAt, now);
      if (b != heading) {
        heading = b;
        rows.add(ListHeading(b));
      }
      rows.add(CardRow(
          key: ValueKey(i.id),
          item: i,
          showState: true,
          onTap: () => _open(i)));
    }

    return [
      SliverToBoxAdapter(
        child: SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Center(
                  child: Semantics(
                    button: true,
                    label: 'All filters',
                    child: ActionChip(
                      tooltip: 'All filters',
                      label: Icon(Icons.tune,
                          size: 18,
                          color: _saved != 'any' || _show == 'done' || _show == 'archived'
                              ? context.colors.primary
                              : null),
                      onPressed: _filters,
                    ),
                  ),
                ),
              ),
              for (final (label, on, tap) in chips)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Center(
                    child: FilterChip(
                        label: Text(label),
                        showCheckmark: false,
                        selected: on,
                        onSelected: (_) => tap()),
                  ),
                ),
            ],
          ),
        ),
      ),
      if (_offline)
        SliverToBoxAdapter(
            child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: OfflineLine(changes: hub.changes, onRetry: refresh),
        )),
      for (final n in notices.take(2))
        SliverToBoxAdapter(
            child: Padding(padding: const EdgeInsets.only(top: 6), child: n)),
      if (!_loaded && list.isEmpty)
        const SliverToBoxAdapter(child: Bars(rows: 5))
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
          ? const Padding(
              padding: EdgeInsets.only(top: 60),
              child: Centered(
                  title: 'Can’t reach your server',
                  body:
                      'Check that Tailscale is on, and that your server is awake.'))
          : Column(children: [
              const SizedBox(height: 40),
              const Centered(title: 'Nothing saved yet'),
              const SizedBox(height: 24),
              const HowToBox(title: 'How to save something'),
            ]);
    }
    final kinds = _kindsOn.toList();
    final what = [
      if (_show != 'all') _shows[_show]!.toLowerCase(),
      kinds.isEmpty ? 'cards' : kinds.join(' or '),
    ].join(' ');
    final n = _totalOfKind;
    return Padding(
      padding: const EdgeInsets.only(top: 84),
      child: Centered(
        title: 'No $what',
        body: _show == 'unread' && kinds.length == 1 && n != null && n > 0
            ? (n == 1
                ? 'The one you saved is done.'
                : 'All $n ${kinds.first} you saved are done.')
            : null,
        actions: [
          if (_show != 'all' && kinds.isNotEmpty)
            FilledButton.tonal(
                onPressed: () => _apply(() => _show = 'all'),
                child: Text('Show all ${kinds.join(' and ')}')),
          TextButton(
              onPressed: () => _apply(() {
                    _show = 'all';
                    _kindsOn.clear();
                    _saved = 'any';
                  }),
              child: const Text('Clear filters')),
        ],
      ),
    );
  }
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
    Widget chip(String label, bool on, VoidCallback tap, [IconData? icon]) =>
        FilterChip(
            avatar: icon == null ? null : Icon(icon, size: 18),
            showCheckmark: false,
            label: Text(label),
            selected: on,
            onSelected: (_) => _set(tap));
    Widget head(String s) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 4),
        child: Semantics(header: true, child: Text(s, style: t.titleSmall)));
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
                Wrap(spacing: 8, children: [
                  for (final s in _shows.entries)
                    chip(s.value, _show == s.key, () => _show = s.key),
                ]),
                head('Kind'),
                Wrap(spacing: 8, children: [
                  for (final k in _kinds.entries)
                    chip(
                        k.key,
                        _kindsOn.contains(k.key),
                        () => _kindsOn.contains(k.key)
                            ? _kindsOn.remove(k.key)
                            : _kindsOn.add(k.key),
                        k.value.$2),
                ]),
                head('Saved'),
                Wrap(spacing: 8, children: [
                  chip('Any time', _saved == 'any', () => _saved = 'any'),
                  chip('This month', _saved == 'month', () => _saved = 'month'),
                  chip('Over 3 months ago', _saved == 'old', () => _saved = 'old'),
                ]),
                const SizedBox(height: 18),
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
