import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../cache.dart';
import '../actions.dart';
import '../hub.dart';
import '../models.dart';
import '../parts.dart';
import '../settings.dart';
import '../theme.dart';
import '../widgets.dart';
import '../words.dart';
import 'card_screen.dart';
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

  void _open(Item i) => Navigator.of(context)
      .push(MaterialPageRoute(
          builder: (_) => CardScreen(item: i, origin: 'search')));
  void _openId(String id) => Navigator.of(context)
      .push(MaterialPageRoute(
          builder: (_) => CardScreen(itemId: id, origin: 'search')));

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final typing = _focus.hasFocus;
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
                    SizedBox(
                      height: 64,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
                        child: Row(children: [
                          Expanded(
                              child: Semantics(
                                  header: true,
                                  child:
                                      Text('Search', style: t.headlineMedium))),
                          if (widget.onOpenSettings != null)
                            IconButton(
                                tooltip: 'Settings',
                                icon: const Icon(Icons.settings_outlined),
                                onPressed: widget.onOpenSettings),
                        ]),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 56),
                      decoration: BoxDecoration(
                          color: c.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                              color: typing ? c.primary : Colors.transparent,
                              width: 2)),
                      child: Row(children: [
                        const SizedBox(width: 14),
                        Icon(Icons.search, size: 22, color: c.onSurfaceVariant),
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
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 14),
                              hintStyle: t.bodyLarge
                                  ?.copyWith(color: c.onSurfaceVariant),
                            ),
                          ),
                        ),
                        if (_box.text.isNotEmpty)
                          IconButton(
                            tooltip: 'Clear',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _box.clear();
                              setState(_clear);
                              _focus.requestFocus();
                            },
                          ),
                      ]),
                    ),
                  ),
                  ...body,
                ]),
          ),
        ),
      ),
    );
  }

  // E1
  List<Widget> _before() {
    final c = context.colors;
    final recent = Settings.recentSearches;
    void run(String q) {
      _box.text = q;
      _submit(q);
    }

    return [
      if (recent.isNotEmpty) ...[
        ListHeading('Recent',
            trailing: TextButton(
                onPressed: () async {
                  await Settings.clearRecentSearches();
                  if (mounted) setState(() {});
                },
                child: const Text('Clear'))),
        for (final q in recent)
          InkWell(
            onTap: () => run(q),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(children: [
                  Icon(looksLikeQuestion(q) ? Icons.format_quote : Icons.search,
                      size: 20, color: c.onSurfaceVariant),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Text(q,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodyLarge)),
                ]),
              ),
            ),
          ),
      ],
      if (_questions.isNotEmpty) ...[
        const ListHeading('Questions your cards can answer'),
        for (final q in _questions)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Material(
              color: context.sfl.card,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: c.outlineVariant)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => run(q),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(children: [
                      Expanded(child: Text(q, style: context.text.bodyLarge)),
                      Icon(Icons.chevron_right, size: 20, color: c.onSurfaceVariant),
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ],
      if (_topics.isNotEmpty && widget.topic == null) ...[
        const ListHeading('Browse topics'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(spacing: 8, children: [
            for (final topic in _topics.take(6))
              ActionChip(
                  label: Text(topicName(topic.name)),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => TopicScreen(topic: topic.name)))),
          ]),
        ),
        if (widget.onAllTopics != null)
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                  onPressed: widget.onAllTopics,
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.chevron_right, size: 20),
                  label: const Text('All topics')),
            ),
          ),
      ],
      if (recent.isEmpty && _topics.isEmpty && _questions.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 30, 20, 0),
          child: Text(
              'Search matches words and meaning, across titles, cards and the full text of everything you saved.',
              style: context.text.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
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

    return [
      if (_offline)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
          child: Notice(
              icon: Icons.cloud_off_outlined,
              corner: 14,
              body: 'Offline. Searching titles and cards on this phone only.'),
        ),
      if (_asked) _answerBox(a) else if (!_offline) _offer(),
      if (results == null)
        const Bars(rows: 3)
      else if (results.isEmpty && !_asked)
        Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Centered(
              title: 'No cards match “$_query”',
              body: _offline ? null : 'Try fewer words, or ask it as a question.'),
        )
      else if (n > 0) ...[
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
            onTap: () => _open(i),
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
                    style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant))
                : (i.card?.gist ?? '').isEmpty
                    ? null
                    : Text(i.card!.gist,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style:
                            t.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
          ),
      ],
      if (results != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Text(
              _offline
                  ? 'Full-text search and answers need your server.'
                  : 'Search matches words and meaning, across titles, cards and the full text of everything you saved.',
              style: t.bodySmall?.copyWith(color: c.onSurfaceVariant)),
        ),
    ];
  }

  Widget _offer() {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Material(
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _answerThis,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                Expanded(
                    child: Text('Answer this from my cards',
                        style: context.text.labelLarge
                            ?.copyWith(color: c.onPrimaryContainer))),
                Icon(Icons.chevron_right, color: c.onPrimaryContainer),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _answerBox(Answer? a) {
    final c = context.colors;
    final t = context.text;
    Widget child;
    if (_asking) {
      child = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Ring(),
          const SizedBox(width: 12),
          Text('Reading your cards', style: t.titleSmall),
        ]),
        const SizedBox(height: 14),
        for (final w in [1.0, 0.92, 0.6])
          FractionallySizedBox(
            widthFactor: w,
            child: Container(
                height: 14,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                    color: c.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(7))),
          ),
      ]);
    } else if (_askFailed || a == null) {
      child = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Couldn’t write an answer. The cards below still match.',
            style: t.bodyLarge),
        TextButton(onPressed: _answerThis, child: const Text('Try again')),
      ]);
    } else if (!a.covered) {
      child = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Nothing you saved covers this.', style: t.titleLarge),
        const SizedBox(height: 6),
        Text(
            'Answers only come from your own cards, never from general knowledge.',
            style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
        const SizedBox(height: 4),
        TextButton.icon(
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: () => launchUrl(
              Uri.https('www.google.com', '/search', {'q': _query}),
              mode: LaunchMode.externalApplication),
          icon: const Icon(Icons.open_in_new, size: 18),
          label: const Text('Search the web instead'),
        ),
      ]);
    } else {
      final cards = a.citations.map((x) => x.itemId).toSet().length;
      child = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('From $cards of your cards', style: t.titleSmall),
        const SizedBox(height: 8),
        _answerText(a),
        const SizedBox(height: 6),
        for (final cite in a.citations) ...[
          const Divider(),
          InkWell(
            onTap: () => cite.quote == null ? _openId(cite.itemId) : _source(cite),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _number(cite.n),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(cite.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleMedium),
                        if (cite.sourceType != null)
                          Text(_citeLine(cite),
                              style: t.bodySmall
                                  ?.copyWith(color: c.onSurfaceVariant)),
                        if (cite.quote != null) ...[
                          const SizedBox(height: 4),
                          Text('“${cite.quote}”', style: t.bodyMedium),
                        ],
                      ]),
                ),
              ]),
            ),
          ),
        ],
      ]);
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 6),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      decoration: BoxDecoration(
          color: context.sfl.card,
          border: Border.all(color: c.outlineVariant),
          borderRadius: BorderRadius.circular(22)),
      child: child,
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

  Widget _number(int n) {
    final c = context.colors;
    return Semantics(
      label: 'Source $n',
      excludeSemantics: true,
      child: Container(
        height: 24,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
            color: c.primaryContainer, borderRadius: BorderRadius.circular(7)),
        child: Center(
          widthFactor: 1,
          child: Text('$n',
              style: context.text.labelMedium
                  ?.copyWith(color: c.onPrimaryContainer, height: 1)),
        ),
      ),
    );
  }

  /// The answer, with each [1] turned into a small button.
  Widget _answerText(Answer a) {
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in RegExp(r'\[(\d+)\]').allMatches(a.answer)) {
      spans.add(TextSpan(text: a.answer.substring(last, m.start)));
      final n = int.parse(m[1]!);
      final cite = a.citations.where((x) => x.n == n);
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: GestureDetector(
            onTap: cite.isEmpty
                ? null
                : () => cite.first.quote == null
                    ? _openId(cite.first.itemId)
                    : _source(cite.first),
            child: _number(n),
          ),
        ),
      ));
      last = m.end;
    }
    spans.add(TextSpan(text: a.answer.substring(last)));
    return Text.rich(TextSpan(children: spans), style: SflText.answer);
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
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Pic(
                          assetId: cite.thumb,
                          width: 54,
                          height: 54,
                          kind: cite.sourceType ?? 'article'),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(cite.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.titleMedium),
                              if (cite.sourceType != null)
                                Text(_citeLine(cite),
                                    style: t.bodySmall?.copyWith(
                                        color: cs.onSurfaceVariant)),
                            ]),
                      ),
                    ]),
                    const SizedBox(height: 14),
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
                    const SizedBox(height: 18),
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
