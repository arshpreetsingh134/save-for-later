import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../motion.dart';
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
            alignment: 0.2,
            duration: Motion.of(ctx, Motion.slow),
            curve: Motion.enter);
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
                icon: const Icon(Icons.open_in_new_rounded),
                onPressed: widget.onOpenOriginal),
        ],
      ),
      // What this text backs up, on a sheet of its own that floats over it.
      bottomNavigationBar: widget.backs == null
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(
                  color: context.sfl.sheet,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: context.sfl.shadow),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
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
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 48),
              itemCount: _rows.length + 1,
              itemBuilder: (_, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                        '${widget.from} ${words == 1 ? '1 word' : '${_thousands(words)} words'}.',
                        style: t.bodyMedium?.tnum
                            .copyWith(color: c.onSurfaceVariant)),
                  );
                }
                final r = _rows[i - 1];
                final marked = r.from >= 0 && r.to > r.from;
                return Column(
                    key: i - 1 == _targetIndex ? _target : null,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (r.heading != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 28),
                          child: Semantics(
                              header: true,
                              child: Text(r.heading!,
                                  style: t.titleSmall?.tnum
                                      .copyWith(color: c.onSurfaceVariant))),
                        ),
                      Padding(
                        padding: EdgeInsets.only(top: r.heading != null ? 8 : 16),
                        child: marked
                            ? _marked(r.text, r.from, r.to, locale)
                            : Text(r.text, locale: locale, style: t.bodyLarge),
                      ),
                    ]);
              },
            ),
          ),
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

  /// The paragraph that holds the quote: a line of ink in the margin finds
  /// it, and the quoted words themselves are marked.
  Widget _marked(String text, int from, int to, Locale? locale) {
    final c = context.colors;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ExcludeSemantics(
          child: Container(
              width: 3,
              decoration: BoxDecoration(
                  color: c.primary, borderRadius: BorderRadius.circular(2))),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Text.rich(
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
          ),
        ),
      ]),
    );
  }
}

String _thousands(int n) => n
    .toString()
    .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
