import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../theme.dart';
import '../words.dart';

/// The full text of one source, as the server read it.
class TextScreen extends StatefulWidget {
  final String title;
  final String from;
  final List<ContentPart> parts;

  /// Words to scroll to and mark, and what on the card they back up.
  final String? quote;
  final String? backs;

  /// The label of the part to open at ("PAGE 14"), when there is no quote.
  final String? openAt;
  final VoidCallback? onOpenOriginal;
  const TextScreen({
    super.key,
    required this.title,
    required this.from,
    required this.parts,
    this.quote,
    this.backs,
    this.openAt,
    this.onOpenOriginal,
  });

  @override
  State<TextScreen> createState() => _TextScreenState();
}

/// "PAGE 14" → "Page 14".
String partHeading(String label) {
  final l = label.toLowerCase();
  return l.isEmpty ? l : '${l[0].toUpperCase()}${l.substring(1)}';
}

class _TextScreenState extends State<TextScreen> {
  late final List<({String? heading, String text, int from, int to})> _rows;
  final _target = GlobalKey();
  final _scroll = ScrollController();
  int? _targetIndex;

  @override
  void initState() {
    super.initState();
    final rows = <({String? heading, String text, int from, int to})>[];
    final many = widget.parts.length > 1;
    final quote = widget.quote?.trim() ?? '';
    // The quote is an exact copy, but line breaks and spacing may differ.
    final words = quote.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final find = words.isEmpty
        ? null
        : RegExp(words.map(RegExp.escape).join(r'\s+'), caseSensitive: false);
    for (final p in widget.parts) {
      final text = p.text;
      final hit = _targetIndex == null ? find?.firstMatch(text) : null;
      var first = true;
      // Paragraphs, and long ones cut at sentence ends so that a wall of
      // text reads in pieces. The quote is never cut in two.
      for (final (s, e) in _pieces(text, hit?.start, hit?.end)) {
        final piece = text.substring(s, e);
        if (piece.trim().isEmpty) continue;
        final lead = piece.length - piece.trimLeft().length;
        final shown = piece.trim();
        final has = hit != null && hit.start >= s && hit.start < e;
        final start = first &&
            _targetIndex == null &&
            find == null &&
            widget.openAt != null &&
            p.label == widget.openAt;
        if (has || start) _targetIndex = rows.length;
        rows.add((
          heading: first && many ? partHeading(p.label) : null,
          text: shown,
          from: has ? (hit.start - s - lead).clamp(0, shown.length) : -1,
          to: has ? (hit.end - s - lead).clamp(0, shown.length) : -1,
        ));
        first = false;
      }
    }
    _rows = rows;
    if (_targetIndex != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  /// Rows are built as they scroll in, so jump near the target first, then
  /// bring it properly into view.
  Future<void> _reveal() async {
    for (var tries = 0; tries < 12 && mounted; tries++) {
      final ctx = _target.currentContext;
      if (ctx != null) {
        if (!ctx.mounted) return;
        await Scrollable.ensureVisible(ctx,
            alignment: 0.2, duration: Durations.medium2);
        return;
      }
      if (!_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      final guess = max * (_targetIndex! / _rows.length);
      _scroll.jumpTo((tries == 0 ? guess : _scroll.offset + 600).clamp(0, max));
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final words = widget.parts.fold(0, (n, p) => n + wordCount(p.text));
    final all = widget.parts.map((p) => p.text).join(' ');
    // Devanagari and Gurmukhi get the right voice in TalkBack.
    final deva = RegExp(r'[\u0900-\u097F]').allMatches(all).length;
    final guru = RegExp(r'[\u0A00-\u0A7F]').allMatches(all).length;
    final locale = deva > all.length / 4
        ? const Locale('hi')
        : guru > all.length / 4
            ? const Locale('pa')
            : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (widget.onOpenOriginal != null)
            IconButton(
                tooltip: 'Open original',
                icon: const Icon(Icons.open_in_new),
                onPressed: widget.onOpenOriginal),
        ],
      ),
      bottomNavigationBar: widget.backs == null
          ? null
          : Material(
              color: c.surfaceContainer,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 12, 10),
                  child: Row(children: [
                    ExcludeSemantics(
                        child: Icon(Icons.format_quote, color: c.primary)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(widget.backs!, style: t.bodyMedium)),
                    TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Back')),
                  ]),
                ),
              ),
            ),
      body: SelectionArea(
        child: ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
          itemCount: _rows.length + 1,
          itemBuilder: (_, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                    '${widget.from} ${words == 1 ? '1 word' : '${_thousands(words)} words'}.',
                    style: t.bodySmall?.copyWith(color: c.onSurfaceVariant)),
              );
            }
            final r = _rows[i - 1];
            return Column(
                key: i - 1 == _targetIndex ? _target : null,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (r.heading != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: Semantics(
                          header: true,
                          child: Text(r.heading!, style: t.titleSmall)),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: r.from >= 0 && r.to > r.from
                        ? _marked(r.text, r.from, r.to, locale)
                        : Text(r.text, locale: locale, style: t.bodyLarge),
                  ),
                ]);
          },
        ),
      ),
    );
  }

  /// Where to cut [text]: at line breaks, and inside a long paragraph at
  /// sentence ends. Nothing is cut between [keepFrom] and [keepTo].
  static List<(int, int)> _pieces(String text, int? keepFrom, int? keepTo) {
    final cuts = <int>{0, text.length};
    for (final m in RegExp(r'\n+').allMatches(text)) {
      cuts.add(m.end);
    }
    var last = 0;
    for (final m in RegExp(r'[.!?]["”’)\]]*\s+').allMatches(text)) {
      final nextBreak = text.indexOf('\n', m.end);
      final rest = (nextBreak < 0 ? text.length : nextBreak) - m.end;
      if (cuts.contains(m.end)) {
        last = m.end;
      } else if (m.end - last >= 420 && rest >= 160) {
        cuts.add(m.end);
        last = m.end;
      }
      final b = text.lastIndexOf('\n', m.end);
      if (b > last) last = b + 1;
    }
    final sorted = cuts
        .where((c) => keepFrom == null || c <= keepFrom || c >= keepTo!)
        .toList()
      ..sort();
    return [
      for (var i = 0; i + 1 < sorted.length; i++) (sorted[i], sorted[i + 1])
    ];
  }

  Widget _marked(String text, int from, int to, Locale? locale) {
    final c = context.colors;
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: text.substring(0, from)),
        TextSpan(
            text: text.substring(from, to),
            style: TextStyle(
                backgroundColor: c.primaryContainer,
                color: c.onPrimaryContainer)),
        TextSpan(text: text.substring(to)),
      ]),
      locale: locale,
      style: context.text.bodyLarge,
    );
  }
}

String _thousands(int n) => n
    .toString()
    .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
