import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../actions.dart';
import '../api.dart';
import '../cache.dart';
import '../cover.dart';
import '../hub.dart';
import '../ink.dart';
import '../models.dart';
import '../motion.dart';
import '../open.dart';
import '../settings.dart';
import '../tally.dart';
import '../theme.dart';
import '../widgets.dart';
import '../words.dart';
import 'text_screen.dart';
import 'topics_screen.dart';

const _askWords = {
  'what', 'why', 'how', 'when', 'where', 'which', 'who', 'is', 'are', 'can',
  'do', 'does', 'did', 'should'
};

/// A question ends with "?", or has three words and starts like one.
bool looksLikeQuestion(String q) {
  final s = q.trim().toLowerCase();
  if (s.endsWith('?')) return true;
  final words = s.split(RegExp(r'\s+'));
  return words.length >= 3 && _askWords.contains(words.first);
}

/// One box for both: a search finds cards, a question gets an answer.
class SearchScreen extends StatefulWidget {
  /// Keeps search and answers inside one topic (opened from D3).
  final String? topic;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onAllTopics;
  const SearchScreen({super.key, this.topic, this.onOpenSettings, this.onAllTopics});

  @override
  State<SearchScreen> createState() => SearchScreenState();
}

class SearchScreenState extends State<SearchScreen> {
  final _box = TextEditingController();
  final _focus = FocusNode();
  Timer? _wait;
  int _run = 0;
  String _query = '';
  List<Item>? _results;
  bool _offline = false;
  bool _asking = false;
  bool _asked = false;
  bool _askFailed = false;
  Answer? _answer;
  List<Topic> _topics = [];
  List<String> _questions = [];

  /// The suggestions come in one after another the first time only; after a
  /// search they are simply there.
  bool _introDone = false;

  /// Goes up each time a new set of results arrives, so they fade in once.
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
    _loadSuggestions();
    if (widget.topic != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
    }
  }

  Future<void> _loadSuggestions() async {
    final topics = await Cache.topics();
    final cards = await Cache.cards();
    final seen = <String>{};
    final questions = <String>[];
    for (final c in cards) {
      final q = c.card?.question;
      if (q != null && q.isNotEmpty && seen.add(c.topic ?? c.id)) questions.add(q);
      if (questions.length == 3) break;
    }
    if (mounted) {
      setState(() {
        _topics = ([...topics]..sort((a, b) => b.count.compareTo(a.count)));
        _questions = questions;
      });
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _box.dispose();
    _focus.dispose();
    super.dispose();
  }

  void scrollToTop() => _focus.requestFocus();

  /// For previews and tests, where no server answers: show this state.
  @visibleForTesting
  void debugShow({
    required String query,
    List<Item>? results,
    Answer? answer,
    bool asking = false,
    bool failed = false,
    bool offline = false,
  }) {
    _wait?.cancel();
    _box.text = query;
    setState(() {
      _run++;
      _introDone = true;
      _query = query;
      _results = results;
      _shown++;
      _answer = answer;
      _asking = asking;
      _askFailed = failed;
      _asked = asking || failed || answer != null;
      _offline = offline;
    });
  }

  void _typed(String text) {
    _wait?.cancel();
    if (text.trim().isEmpty) {
      setState(_clear);
      return;
    }
    setState(() {});
    _wait = Timer(const Duration(milliseconds: 300), () => _search(text.trim()));
  }

  void _clear() {
    _run++;
    _query = '';
    _results = null;
    _answer = null;
    _asking = _asked = _askFailed = false;
  }

  void _submit(String text) {
    _wait?.cancel();
    final q = text.trim();
    if (q.isEmpty) return;
    _focus.unfocus();
    Settings.addRecentSearch(q);
    _search(q, ask: looksLikeQuestion(q));
  }

  Future<void> _search(String q, {bool ask = false}) async {
    final run = ++_run;
    setState(() {
      _introDone = true;
      _query = q;
      _answer = null;
      _asked = ask;
      _asking = ask;
      _askFailed = false;
    });
    final api = Api();
    api.search(q, topic: widget.topic).then((r) {
      if (mounted && run == _run) {
        setState(() {
          _results = r;
          _shown++;
          _offline = false;
        });
      }
    }).catchError((Object e) async {
      // Offline: titles, gists, points, steps and topics on this phone.
      final words = q.toLowerCase().split(RegExp(r'\W+')).where((w) => w.length > 1);
      final local = (await Cache.cards()).where((i) {
        final hay = [
          i.displayTitle,
          i.card?.gist ?? '',
          ...?i.card?.keyPoints.map((p) => p.text),
          ...?i.card?.steps,
          ...i.tags
        ].join(' ').toLowerCase();
        return words.every(hay.contains);
      }).toList();
      if (mounted && run == _run) {
        setState(() {
          _results = local;
          _shown++;
          _offline = true;
          _asking = false;
          _asked = false;
        });
      }
    });
    if (ask) _ask(q, run);
  }

  Future<void> _ask(String q, int run) async {
    try {
      final a = await Api().ask(q, topic: widget.topic);
      if (!mounted || run != _run) return;
      setState(() {
        _answer = a;
        _asking = false;
      });
      if (a.covered) {
        final n = a.citations.map((c) => c.itemId).toSet().length;
        SemanticsService.sendAnnouncement(View.of(context),
            'Answer ready, from $n of your cards', TextDirection.ltr);
      }
    } catch (_) {
      if (mounted && run == _run) {
        setState(() {
          _asking = false;
          _askFailed = true;
        });
      }
    }
  }

  void _answerThis() {
    Settings.addRecentSearch(_query);
    final run = _run;
    setState(() {
      _asked = true;
      _asking = true;
      _askFailed = false;
    });
    _ask(_query, run);
  }

  /// A result opens by growing out of its row; a cited card out of its box.
  void _open(Item i, BuildContext row) =>
      openCard(row, item: i, origin: 'search', from: row);
  void _openId(String id, {BuildContext? from}) => openCard(from ?? context,
      itemId: id, origin: 'search', from: from, radius: Corners.small);

  void _cited(Citation cite, {BuildContext? from}) =>
      cite.quote == null ? _openId(cite.itemId, from: from) : _source(cite);

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    final body = _query.isEmpty ? _before() : _found();
    return Scaffold(
      appBar: widget.topic == null
          ? null
          : AppBar(title: Text('In ${topicName(widget.topic!)}')),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
                padding: const EdgeInsets.only(bottom: 96),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  if (widget.topic == null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 64),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
                        child: Row(children: [
                          Expanded(
                              child: Semantics(
                                  header: true,
                                  child: Text('Search',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: t.headlineMedium))),
                          if (widget.onOpenSettings != null)
                            IconButton(
                                tooltip: 'Settings',
                                icon: const Icon(Icons.settings_outlined),
                                onPressed: widget.onOpenSettings),
                        ]),
                      ),
                    )
                  else
                    const SizedBox(height: 4),
                  _field(),
                  ...body,
                ]),
          ),
        ),
      ),
    );
  }

  /// The box: paper-white, floating a little, with an indigo ring that
  /// draws in when it has the keyboard.
  Widget _field() {
    final c = context.colors;
    final t = context.text;
    final typing = _focus.hasFocus;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.base),
        curve: Motion.enter,
        constraints: const BoxConstraints(minHeight: 56),
        decoration: BoxDecoration(
            color: context.sfl.card,
            borderRadius: BorderRadius.circular(Corners.small),
            boxShadow: context.sfl.lift,
            border: Border.all(
                color: typing ? c.primary : c.primary.withValues(alpha: 0),
                width: 2)),
        child: Row(children: [
          const SizedBox(width: 14),
          ExcludeSemantics(
            child: Icon(Icons.search_rounded,
                size: 22, color: typing ? c.primary : c.onSurfaceVariant),
          ),
          Expanded(
            child: TextField(
              controller: _box,
              focusNode: _focus,
              minLines: 1,
              maxLines: _asked && !typing ? 4 : 1,
              textInputAction: TextInputAction.search,
              onChanged: _typed,
              onSubmitted: _submit,
              style: t.bodyLarge,
              decoration: InputDecoration(
                hintText: 'Search or ask a question',
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                hintStyle: t.bodyLarge?.copyWith(color: c.onSurfaceVariant),
              ),
            ),
          ),
          if (_box.text.isNotEmpty)
            IconButton(
              tooltip: 'Clear',
              icon: const Icon(Icons.close_rounded),
              onPressed: () {
                _box.clear();
                setState(_clear);
                _focus.requestFocus();
              },
            ),
        ]),
      ),
    );
  }

  // E1
  List<Widget> _before() {
    final c = context.colors;
    final t = context.text;
    final recent = Settings.recentSearches;
    final intro = !_introDone;
    void run(String q) {
      _box.text = q;
      _submit(q);
    }

    var place = 0;
    Widget inTurn(Widget child) =>
        Appear(index: place++, enabled: intro, child: child);

    return [
      if (_questions.isNotEmpty) ...[
        inTurn(const ListHeading('Questions your cards can answer')),
        for (final q in _questions)
          inTurn(Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Material(
              color: context.sfl.card,
              borderRadius: BorderRadius.circular(Corners.small),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => run(q),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 64),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
                    child: Row(children: [
                      ExcludeSemantics(
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                              color: c.primaryContainer, shape: BoxShape.circle),
                          child: Icon(Icons.format_quote_rounded,
                              size: 18, color: c.onPrimaryContainer),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(q, style: t.titleMedium)),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded,
                          size: 20, color: c.outline),
                    ]),
                  ),
                ),
              ),
            ),
          )),
      ],
      if (recent.isNotEmpty) ...[
        inTurn(ListHeading('Recent',
            trailing: TextButton(
                onPressed: () async {
                  await Settings.clearRecentSearches();
                  if (mounted) setState(() {});
                },
                child: const Text('Clear')))),
        for (final q in recent)
          inTurn(InkWell(
            onTap: () => run(q),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                child: Row(children: [
                  ExcludeSemantics(
                    child: Icon(
                        looksLikeQuestion(q)
                            ? Icons.format_quote_rounded
                            : Icons.history_rounded,
                        size: 20,
                        color: c.outline),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Text(q,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyLarge)),
                ]),
              ),
            ),
          )),
      ],
      if (_topics.isNotEmpty && widget.topic == null) ...[
        inTurn(const ListHeading('Browse topics')),
        inTurn(Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(spacing: 8, children: [
            for (final topic in _topics.take(6))
              ActionChip(
                  label: Text(topicName(topic.name)),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => TopicScreen(topic: topic.name)))),
          ]),
        )),
        if (widget.onAllTopics != null)
          inTurn(Padding(
            padding: const EdgeInsets.only(left: 8, top: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                  onPressed: widget.onAllTopics,
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.chevron_right_rounded, size: 20),
                  label: const Text('All topics')),
            ),
          )),
      ],
      if (recent.isEmpty && _topics.isEmpty && _questions.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 40, 32, 0),
          child: Column(children: [
            const InkArt(Art.nothingFound, height: 128),
            const SizedBox(height: 20),
            Text(
                'Search matches words and meaning, across titles, cards and the full text of everything you saved.',
                textAlign: TextAlign.center,
                style: t.bodyLarge?.copyWith(color: c.onSurfaceVariant)),
          ]),
        ),
    ];
  }

  // E2, E3, E5, E6, I3
  List<Widget> _found() {
    final c = context.colors;
    final t = context.text;
    final a = _answer;
    final covered = a != null && a.covered;
    final cited = covered ? a.citations.map((x) => x.itemId).toSet() : <String>{};
    final results = _results?.map(Hub.i.overlay).toList();
    final others = results?.where((i) => !cited.contains(i.id)).toList();
    final n = others?.length ?? 0;
    final nothing = results != null && results.isEmpty && !_asked;

    return [
      if (_offline)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Notice(
              icon: Icons.cloud_off_rounded,
              body: 'Offline. Searching titles and cards on this phone only.'),
        ),
      if (_asked) _answerBox(a) else if (!_offline && !nothing) _offer(),
      if (results == null)
        const Bars(rows: 3)
      else if (nothing)
        Padding(
          padding: const EdgeInsets.only(top: 32),
          child: Centered(
              art: Art.nothingFound,
              title: 'No cards match “$_query”',
              body: _offline ? null : 'Try fewer words, or ask it as a question.',
              actions: [
                if (_offline)
                  FilledButton.tonal(
                      onPressed: () => _search(_query),
                      child: const Text('Try again'))
                else
                  FilledButton.tonal(
                      onPressed: _answerThis,
                      child: const Text('Answer this from my cards')),
              ]),
        )
      else if (n > 0)
        Appear(
          key: ValueKey('results$_shown'),
          rise: 6,
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListHeading(_asked
                    ? (_asking
                        ? '$n matching ${n == 1 ? 'card' : 'cards'}'
                        : covered
                            ? 'Other matches'
                            : 'Closest cards')
                    : _offline
                        ? '$n ${n == 1 ? 'card' : 'cards'} on this phone'
                        : '$n ${n == 1 ? 'card' : 'cards'}'),
                for (final i in others!)
                  CardRow(
                    key: ValueKey(i.id),
                    item: i,
                    date: 'list',
                    onOpen: (row) => _open(i, row),
                    below: i.match != null
                        ? Text.rich(
                            TextSpan(children: [
                              for (final p in i.match!)
                                TextSpan(
                                    text: p.text,
                                    style: p.hit
                                        ? TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: c.onSurface)
                                        : null)
                            ]),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodyMedium
                                ?.copyWith(color: c.onSurfaceVariant))
                        : (i.card?.gist ?? '').isEmpty
                            ? null
                            : Text(i.card!.gist,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: t.bodyMedium
                                    ?.copyWith(color: c.onSurfaceVariant)),
                  ),
              ]),
        ),
      if (results != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Text(
              _offline
                  ? 'Full-text search and answers need your server.'
                  : 'Search matches words and meaning, across titles, cards and the full text of everything you saved.',
              style: t.bodySmall?.copyWith(color: c.onSurfaceVariant)),
        ),
    ];
  }

  /// "Answer this from my cards": a quiet line of indigo, not a button
  /// shouting for a press.
  Widget _offer() {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Material(
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(Corners.button),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _answerThis,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
              child: Row(children: [
                ExcludeSemantics(
                    child: Icon(Icons.format_quote_rounded,
                        size: 20, color: c.onPrimaryContainer)),
                const SizedBox(width: 10),
                Expanded(
                    child: Text('Answer this from my cards',
                        style: context.text.labelLarge
                            ?.copyWith(color: c.onPrimaryContainer))),
                Icon(Icons.chevron_right_rounded,
                    size: 20, color: c.onPrimaryContainer),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// The answer sits on the page itself, set apart by space, with the cards
  /// it rests on under it.
  Widget _answerBox(Answer? a) {
    final c = context.colors;
    final t = context.text;
    Widget child;
    if (_asking) {
      child = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const InkLoader(size: 22),
          const SizedBox(width: 12),
          Flexible(child: Text('Reading your cards', style: t.titleSmall)),
        ]),
        const SizedBox(height: 18),
        Breathing(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final w in [1.0, 0.92, 0.97, 0.6])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: FractionallySizedBox(
                        widthFactor: w, child: const Bone(height: 14, radius: 7)),
                  ),
              ]),
        ),
      ]);
    } else if (_askFailed || a == null) {
      child = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Couldn’t write an answer. The cards below still match.',
            style: t.bodyLarge),
        TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: _answerThis,
            child: const Text('Try again')),
      ]);
    } else if (!a.covered) {
      child = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const InkArt(Art.nothingFound, height: 96),
        const SizedBox(height: 14),
        Semantics(
            header: true,
            child: Text('Nothing you saved covers this.', style: t.titleLarge)),
        const SizedBox(height: 6),
        Text(
            'Answers only come from your own cards, never from general knowledge.',
            style: t.bodyLarge?.copyWith(color: c.onSurfaceVariant)),
        const SizedBox(height: 4),
        TextButton.icon(
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: () => launchUrl(
              Uri.https('www.google.com', '/search', {'q': _query}),
              mode: LaunchMode.externalApplication),
          icon: const Icon(Icons.open_in_new_rounded, size: 18),
          label: const Text('Search the web instead'),
        ),
      ]);
    } else {
      final cards = a.citations.map((x) => x.itemId).toSet().length;
      final paragraphs = answerParagraphs(a.answer);
      child = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (k, p) in paragraphs.indexed)
          Padding(
            padding: EdgeInsets.only(top: k == 0 ? 0 : 14),
            child: _paragraph(p, a),
          ),
        const SizedBox(height: 22),
        Semantics(
          header: true,
          child: Text('From $cards of your cards',
              style: t.titleSmall?.copyWith(color: c.onSurfaceVariant)),
        ),
        const SizedBox(height: 8),
        for (final cite in a.citations) _sourceCard(cite),
      ]);
    }
    return Appear(
      // Each state comes in once: the waiting sign, then what was found.
      key: ValueKey(
          _asking ? 'asking' : _askFailed || a == null ? 'failed' : a),
      rise: 8,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
        child: child,
      ),
    );
  }

  /// One card the answer rests on: its cover with the source's number on
  /// it, what it is, and the sentence that was used.
  Widget _sourceCard(Citation cite) {
    final c = context.colors;
    final t = context.text;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: context.sfl.card,
        borderRadius: BorderRadius.circular(Corners.small),
        clipBehavior: Clip.antiAlias,
        child: Builder(
          builder: (box) => InkWell(
            onTap: () => _cited(cite, from: box),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      SizedBox(
                        width: 58,
                        height: 56,
                        child: Stack(clipBehavior: Clip.none, children: [
                          Positioned(
                            left: 0,
                            top: 0,
                            width: 52,
                            height: 52,
                            child: Cover(
                                id: cite.itemId,
                                kind: cite.sourceType ?? 'article',
                                assetId: cite.thumb,
                                radius: Corners.tile),
                          ),
                          Positioned(
                              right: 0, bottom: 0, child: _number(cite.n)),
                        ]),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(cite.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.titleMedium),
                              if (cite.sourceType != null) ...[
                                const SizedBox(height: 3),
                                KindLine(cite.sourceType!, _citeLine(cite)),
                              ],
                            ]),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded,
                          size: 20, color: c.outline),
                    ]),
                    if (cite.quote != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 12, 4, 2),
                        child: IntrinsicHeight(
                          child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Container(
                                    width: 3,
                                    decoration: BoxDecoration(
                                        color: c.outlineVariant,
                                        borderRadius: BorderRadius.circular(2))),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text('“${cite.quote}”',
                                      style: t.bodyMedium?.copyWith(
                                          color: c.onSurfaceVariant)),
                                ),
                              ]),
                        ),
                      ),
                  ]),
            ),
          ),
        ),
      ),
    );
  }

  String _citeLine(Citation cite) {
    final now = DateTime.now();
    final t = cite.tMs;
    return [
      kindLabel(cite.sourceType!),
      if (cite.savedAt != null) longDate(cite.savedAt!, now),
      if (t != null)
        'at ${t ~/ 60000}:${((t ~/ 1000) % 60).toString().padLeft(2, '0')}',
    ].join(' · ');
  }

  /// The source's number, as a small indigo disc on its cover.
  Widget _number(int n) {
    final c = context.colors;
    return Semantics(
      label: 'Source $n',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(
            color: c.primary,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: context.sfl.card, width: 2)),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text('$n',
              style: context.text.labelSmall?.tnum
                  .copyWith(color: c.onPrimary, height: 1)),
        ),
      ),
    );
  }

  /// One paragraph of the answer, with each [1] set as a small raised
  /// numeral in indigo that opens its source. A numeral is laid out in one
  /// piece with the word before it and any full stop after it, so a line
  /// never breaks between them. The source cards under the answer open the
  /// same things, with a full-size target.
  Widget _paragraph(String text, Answer a) {
    final c = context.colors;
    final body = SflText.answer.copyWith(color: c.onSurface);
    final small = context.text.labelSmall!.tnum
        .copyWith(color: c.primary, fontWeight: FontWeight.w700, height: 1);
    // How far a numeral is lifted off the line the words sit on.
    final lift = body.fontSize! * 0.42;
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in RegExp(r'(?:\s*\[\d+\])+').allMatches(text)) {
      if (m.start < last) continue;
      final before = text.substring(last, m.start);
      final cut = before.lastIndexOf(RegExp(r'\s')) + 1;
      final after =
          RegExp(r'^[.,;:!?)\]”’"]+').firstMatch(text.substring(m.end))?[0] ?? '';
      spans.add(TextSpan(text: before.substring(0, cut)));
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        // The paragraph already scales what is set inside it to the phone's
        // text size; the pieces must not do it a second time.
        child: MediaQuery.withNoTextScaling(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(before.substring(cut), style: body),
              for (final n in RegExp(r'\d+').allMatches(m[0]!))
                () {
                  final cite =
                      a.citations.where((x) => '${x.n}' == n[0]);
                  return Semantics(
                    label: 'Source ${n[0]}',
                    button: cite.isNotEmpty,
                    excludeSemantics: true,
                    onTap: cite.isEmpty ? null : () => _cited(cite.first),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: cite.isEmpty ? null : () => _cited(cite.first),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(2, 2, 1, 2),
                        child: Transform.translate(
                            offset: Offset(0, -lift),
                            child: Text(n[0]!, style: small)),
                      ),
                    ),
                  );
                }(),
              if (after.isNotEmpty) Text(after, style: body),
            ],
          ),
        ),
      ));
      last = m.end + after.length;
    }
    spans.add(TextSpan(text: text.substring(last)));
    return Text.rich(TextSpan(children: spans), style: body);
  }

  String _textName(String label) {
    final l = label.toUpperCase();
    if (l.contains('TRANSCRIPT')) return 'Transcript';
    if (l.contains('SPEECH')) return 'Speech';
    if (l == 'CAPTION') return 'Caption';
    if (l.contains('DESCRIPTION')) return 'Description';
    if (l.startsWith('PAGE')) return partHeading(label);
    if (l.startsWith('ARTICLE')) return 'Article text';
    return 'Full text';
  }

  /// The full text of the source, opened at the quote.
  Future<void> _fullText(Citation cite) async {
    try {
      final item = await Api().getItem(cite.itemId);
      if (!mounted) return;
      final label = cite.contentLabel!;
      // The whole family of parts: every page of a PDF, every post.
      final family = label.split(' ').first;
      final numbered = RegExp(r'^\w+ \d+$').hasMatch(label);
      final parts = item.contents
          .where((p) => numbered ? p.label.startsWith('$family ') : p.label == label)
          .toList();
      if (parts.isEmpty) {
        _openId(cite.itemId);
        return;
      }
      final host = Uri.tryParse(item.sourceUrl ?? '')?.host.replaceFirst('www.', '');
      final who = plainAuthor(item.author) ??
          (host == null || host.isEmpty ? kindLabel(item.sourceType) : host);
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => TextScreen(
                title: _textName(label),
                from: item.savedAt == null
                    ? 'As read from $who.'
                    : 'As read from $who on ${longDate(item.savedAt!, DateTime.now())}.',
                parts: parts,
                quote: cite.quote,
                openAt: label,
                backs: 'Source ${cite.n} of the answer rests on this sentence.',
              )));
    } catch (e) {
      say(netError(e));
    }
  }

  // E4
  void _source(Citation cite) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) {
        final cs = c.colors;
        final t = c.text;
        final passage = cite.passage ?? cite.quote ?? '';
        final at = cite.quote == null ? -1 : passage.indexOf(cite.quote!);
        return SafeArea(
          child: ConstrainedBox(
            constraints:
                BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.85),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      SizedBox(
                        width: 56,
                        height: 56,
                        child: Cover(
                            id: cite.itemId,
                            kind: cite.sourceType ?? 'article',
                            assetId: cite.thumb,
                            radius: Corners.tile),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                header: true,
                                child: Text(cite.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.titleMedium),
                              ),
                              if (cite.sourceType != null) ...[
                                const SizedBox(height: 3),
                                KindLine(cite.sourceType!, _citeLine(cite)),
                              ],
                            ]),
                      ),
                    ]),
                    const SizedBox(height: 18),
                    Text.rich(
                      at < 0
                          ? TextSpan(text: passage)
                          : TextSpan(children: [
                              TextSpan(text: passage.substring(0, at)),
                              TextSpan(
                                  text: cite.quote,
                                  style: TextStyle(
                                      backgroundColor: cs.primaryContainer,
                                      color: cs.onPrimaryContainer)),
                              TextSpan(
                                  text: passage
                                      .substring(at + cite.quote!.length)),
                            ]),
                      style: t.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 22),
                    if (cite.contentLabel != null && cite.quote != null) ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                            onPressed: () {
                              Navigator.pop(c);
                              _fullText(cite);
                            },
                            child: Text(_textName(cite.contentLabel!))),
                      ),
                      const SizedBox(height: 8),
                    ],
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                          onPressed: () {
                            Navigator.pop(c);
                            _openId(cite.itemId);
                          },
                          child: const Text('Open card')),
                    ),
                  ]),
            ),
          ),
        );
      },
    );
  }
}
