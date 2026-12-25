import 'package:material_ui/material_ui.dart';

import 'cover.dart';
import 'ink.dart';
import 'models.dart';
import 'motion.dart';
import 'parts.dart';
import 'theme.dart';
import 'words.dart';

IconData kindIcon(String type) => switch (type) {
      'youtube' => Icons.smart_display_outlined,
      'instagram_post' => Icons.photo_library_outlined,
      'instagram_reel' => Icons.movie_outlined,
      'video' => Icons.videocam_outlined,
      'tweet' => Icons.chat_bubble_outline,
      'pdf' => Icons.picture_as_pdf_outlined,
      'image' => Icons.screenshot_outlined,
      'note' => Icons.sticky_note_2_outlined,
      _ => Icons.article_outlined,
    };

bool h24(BuildContext context) => MediaQuery.alwaysUse24HourFormatOf(context);

/// "Cast iron" from "cast iron", and "AI" from "ai".
String topicName(String t) => t.length <= 3
    ? t.toUpperCase() // "AI", "X", "SQL"
    : '${t[0].toUpperCase()}${t.substring(1)}';

/// A stored picture in a fixed frame. While it loads, when there is none and
/// when it can't be had, the frame shows a generated cover instead.
class Pic extends StatelessWidget {
  final String? assetId;
  final int w;
  final double width;
  final double height;
  final double corner;
  final String kind;
  final Alignment alignment;
  final BoxFit fit;
  const Pic({
    super.key,
    required this.assetId,
    required this.width,
    required this.height,
    this.w = 160,
    this.corner = 12,
    this.kind = 'article',
    this.alignment = Alignment.topCenter,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height,
        child: Cover(
            id: assetId ?? kind,
            kind: kind,
            assetId: assetId,
            glyph: assetId == null,
            w: w,
            radius: corner,
            fit: fit,
            alignment: alignment),
      );
}

/// "May be incomplete" and "Needs screenshots" as small amber tags. Amber is
/// only ever this small.
class YellowTag extends StatelessWidget {
  final String text;
  const YellowTag(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 24),
      padding: const EdgeInsets.fromLTRB(7, 3, 9, 3),
      decoration: BoxDecoration(
          color: c.tertiaryContainer, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        ExcludeSemantics(
            child: Icon(Icons.error_outline_rounded,
                size: 14, color: c.onTertiaryContainer)),
        const SizedBox(width: 4),
        Flexible(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall
                  ?.copyWith(color: c.onTertiaryContainer)),
        ),
      ]),
    );
  }
}

/// The kind's glyph and one line: "Instagram · 40 sec · saved yesterday".
class KindLine extends StatelessWidget {
  final String type;
  final String text;
  final Widget? after;
  final Color? color;
  const KindLine(this.type, this.text, {super.key, this.after, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.colors.onSurfaceVariant;
    return Row(children: [
      KindGlyph(type, size: 16, color: c),
      const SizedBox(width: 6),
      Flexible(
        child: Text(text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall?.tnum.copyWith(color: c)),
      ),
      if (after != null) ...[const SizedBox(width: 8), after!],
    ]);
  }
}

/// How a card's kind line reads. [date]: 'today' for the Today screen
/// ("saved yesterday"), 'list' for lists with dates ("Tuesday"), null for
/// lists whose heading already gives the date.
String kindText(Item i, {String? date}) {
  final now = DateTime.now();
  final bits = <String>[
    kindLabel(i.sourceType),
    if (i.card != null && i.card!.readTimeS > 0) readTime(i.card!.readTimeS),
    if (i.isArchived && date != 'today') 'archived',
    if (date == 'today' && i.why == 'returning')
      'back today'
    else if (date == 'today' && i.savedAt != null)
      savedPhrase(i.savedAt!, now)
    else if (date == 'list' && i.savedAt != null)
      when(i.savedAt!, now)
    else if (date == 'saved' && i.savedAt != null)
      'saved ${longDate(i.savedAt!, now)}',
  ];
  return bits.join(' · ');
}

/// What a row says while its item isn't a card yet.
({Widget tile, String line}) waitingLook(BuildContext context, Item i) {
  final c = context.colors;
  Widget box(Widget child, [Color? color]) => Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
          color: color ?? c.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(Corners.tile)),
      alignment: Alignment.center,
      child: child);
  if (i.isFailed) {
    return (
      tile: box(Icon(Icons.error_outline_rounded, color: c.onErrorContainer),
          c.errorContainer),
      line: '${plainError(i.error, sourceType: i.sourceType, h24: h24(context)).text} Tap to fix it',
    );
  }
  if (i.needsCapture) {
    if (i.waitsByItself) {
      final p = plainError(i.error,
          sourceType: i.sourceType, retryAt: i.retryAt, h24: h24(context));
      return (
        tile: box(Icon(Icons.schedule_rounded, color: c.onSurfaceVariant)),
        line: p.text.split('. ').first,
      );
    }
    return (
      tile: box(KindGlyph('image', size: 24, color: c.onTertiaryContainer),
          c.tertiaryContainer),
      line: 'Needs screenshots',
    );
  }
  var line = 'Making your card';
  final err = (i.error ?? '').toLowerCase();
  if (err.contains('llm call failed')) {
    line = 'Waiting for the AI on your server';
  } else if (i.status == 'queued' && err.isNotEmpty) {
    final j = i.job;
    line = j == null
        ? 'Trying again'
        : 'Trying again, ${j.attempts + 1} of ${j.maxAttempts}';
  } else if (i.savedAt != null && i.card == null) {
    final m = DateTime.now().difference(i.savedAt!).inMinutes;
    if (m >= 1 && m <= 3) line = 'Making your card, $m min so far';
    if (m > 3 && m < 15) line = 'Taking longer than usual';
  }
  return (tile: box(const Ring()), line: line);
}

/// One card in a list: its cover, title, kind line, and its state at the
/// right. No rules between rows; the covers and the space do that work.
class CardRow extends StatelessWidget {
  final Item item;
  final VoidCallback? onTap;

  /// Like [onTap], and handed the row itself, so the card's page can grow
  /// out of it (see `openCard`).
  final void Function(BuildContext row)? onOpen;

  /// 'today', 'list', 'saved' or null. See [kindText].
  final String? date;

  /// Show the unread dot, tick or clock at the right (Library).
  final bool showState;

  /// The passage that matched a search, shown under the kind line.
  final Widget? below;
  final Widget? trailing;
  const CardRow({
    super.key,
    required this.item,
    this.onTap,
    this.onOpen,
    this.date,
    this.showState = false,
    this.below,
    this.trailing,
  }) : assert(onTap != null || onOpen != null);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final i = item;
    final card = i.card != null && i.isReady;
    final look = card ? null : waitingLook(context, i);
    final incomplete = card && i.card!.lowConfidence;

    Widget? state;
    String spoken = '';
    if (trailing != null) {
      state = trailing;
    } else if (showState && card) {
      if (i.restingUntil != null) {
        state = Icon(Icons.schedule_rounded, size: 20, color: c.outline);
        spoken = 'Back ${longDate(i.restingUntil!, DateTime.now())}';
      } else if (i.isRead) {
        state = InkCheck(size: 20, color: c.outline, animate: false);
        spoken = 'Done';
      } else if (!i.isArchived) {
        state = Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle));
        spoken = 'Unread';
      }
    }

    return Semantics(
      button: true,
      label: spoken.isEmpty ? null : spoken,
      child: InkWell(
        onTap: onOpen != null ? () => onOpen!(context) : onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 76),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Row(children: [
              if (card)
                SizedBox(
                    width: 56,
                    height: 56,
                    child: Cover.of(i, radius: Corners.tile))
              else
                look!.tile,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(i.displayTitle,
                          maxLines: card ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.titleMedium?.copyWith(
                              color: card && showState && i.isRead
                                  ? c.onSurfaceVariant
                                  : null)),
                      const SizedBox(height: 4),
                      if (card)
                        KindLine(
                          i.sourceType,
                          kindText(i, date: incomplete ? null : date),
                          after: incomplete
                              ? const YellowTag('May be incomplete')
                              : null,
                        )
                      else
                        Text(look!.line,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: t.bodySmall
                                ?.copyWith(color: c.onSurfaceVariant)),
                      if (below != null) ...[const SizedBox(height: 6), below!],
                    ]),
              ),
              if (state != null) ...[
                const SizedBox(width: 12),
                ExcludeSemantics(child: state),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// A card that has been dealt with today: one quiet line.
class DealtRow extends StatelessWidget {
  final Item item;
  final VoidCallback? onTap;
  final void Function(BuildContext row)? onOpen;
  const DealtRow({super.key, required this.item, this.onTap, this.onOpen});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final i = item;
    final (Widget icon, word) = i.isArchived
        ? (Icon(Icons.archive_outlined, size: 20, color: c.outline), 'Archived')
        : i.restingUntil != null
            ? (
                Icon(Icons.schedule_rounded, size: 20, color: c.outline),
                'Back ${longDate(i.restingUntil!, DateTime.now())}'
              )
            : (InkCheck(size: 20, color: c.primary, animate: false), 'Done');
    return InkWell(
      onTap: onOpen != null ? () => onOpen!(context) : onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          child: Row(children: [
            SizedBox(
                width: 36,
                height: 36,
                child: Cover.of(i, radius: 10, glyph: false)),
            const SizedBox(width: 14),
            Expanded(
              child: Text(i.displayTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyMedium),
            ),
            const SizedBox(width: 12),
            Text(word,
                style: context.text.bodySmall?.tnum
                    .copyWith(color: c.onSurfaceVariant)),
            const SizedBox(width: 6),
            ExcludeSemantics(child: icon),
          ]),
        ),
      ),
    );
  }
}

/// Something needs the person: one thin amber line, never a block. The
/// second line is kept for TalkBack.
class NeedsRow extends StatelessWidget {
  final String title;
  final String line;
  final VoidCallback onTap;
  const NeedsRow(
      {super.key, required this.title, required this.line, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Semantics(
        button: true,
        label: '$title. $line',
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: c.tertiaryContainer.withValues(
              alpha: Theme.of(context).brightness == Brightness.dark ? 0.7 : 0.6),
          borderRadius: BorderRadius.circular(Corners.button),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
                child: Row(children: [
                  Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                          color: context.sfl.needsDot, shape: BoxShape.circle)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelLarge
                            ?.copyWith(color: c.onTertiaryContainer)),
                  ),
                  Icon(Icons.chevron_right_rounded,
                      size: 20, color: c.onTertiaryContainer),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The amber row's words for what is waiting.
({String title, String line}) needsWords(BuildContext context, List<Item> list) {
  final now = DateTime.now();
  final first = list.first;
  final saved = first.savedAt == null
      ? ''
      : 'Saved ${savedAt(first.savedAt!, now, h24: h24(context))}.';
  if (list.length > 1) {
    return (
      title: '${list.length} things need you',
      line: first.savedAt == null
          ? 'Whenever you like'
          : 'The newest was saved ${savedAt(first.savedAt!, now, h24: h24(context))}'
    );
  }
  final kind = kindBeforeCard(first.sourceType);
  final why = plainError(first.error, sourceType: first.sourceType).text;
  return (
    title: first.isFailed ? '$kind couldn’t be read' : '$kind needs screenshots',
    line: '$saved ${first.isFailed ? '' : why}'.trim(),
  );
}

/// Icon over label, 56 high: Archive, Later, Done, Original.
class IconOver extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double width;
  final Color? background;
  final Color? color;
  const IconOver({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.width = 60,
    this.background,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.colors.onSurfaceVariant;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: background ?? Colors.transparent,
        borderRadius: BorderRadius.circular(Corners.button),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: width, minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 22, color: c),
                    const SizedBox(height: 3),
                    Text(label,
                        maxLines: 1,
                        style: context.text.labelMedium?.copyWith(color: c)),
                  ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A quiet box with an icon, a title, a line and text actions. [yellow]
/// marks it as worth a look: the icon turns amber, the box stays quiet.
class Notice extends StatelessWidget {
  final IconData? icon;
  final Widget? leading;
  final String? title;
  final String? body;
  final bool yellow;
  final double corner;
  final List<(String, VoidCallback)> actions;
  const Notice({
    super.key,
    this.icon,
    this.leading,
    this.title,
    this.body,
    this.yellow = false,
    this.corner = Corners.button,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: EdgeInsets.fromLTRB(16, 14, 16, actions.isEmpty ? 14 : 4),
      decoration: BoxDecoration(
          color: c.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(corner)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (leading != null || icon != null) ...[
          ExcludeSemantics(
              child: leading ??
                  Icon(icon,
                      size: 20, color: yellow ? c.tertiary : c.onSurfaceVariant)),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (title != null) Text(title!, style: context.text.titleSmall),
            if (title != null && body != null) const SizedBox(height: 3),
            if (body != null)
              Text(body!,
                  style: context.text.bodyMedium?.copyWith(
                      color: title == null ? c.onSurface : c.onSurfaceVariant)),
            if (actions.isNotEmpty)
              Wrap(spacing: 20, children: [
                for (final (label, tap) in actions)
                  InkWell(
                    onTap: tap,
                    borderRadius: BorderRadius.circular(8),
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(minHeight: 48, minWidth: 48),
                      child: Align(
                        widthFactor: 1,
                        alignment: Alignment.centerLeft,
                        child: Text(label,
                            style: context.text.labelLarge
                                ?.copyWith(color: c.primary)),
                      ),
                    ),
                  ),
              ]),
          ]),
        ),
      ]),
    );
  }
}

/// "In any app, tap Share." and the two lines after it.
class HowToBox extends StatelessWidget {
  final String title;
  const HowToBox({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget line(int n, String text) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(children: [
            ExcludeSemantics(
              child: Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: c.primaryContainer, shape: BoxShape.circle),
                child: Text('$n',
                    style: context.text.labelMedium
                        ?.copyWith(color: c.onPrimaryContainer)),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(child: Text(text, style: context.text.bodyLarge)),
          ]),
        );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      decoration: BoxDecoration(
          color: context.sfl.card,
          borderRadius: BorderRadius.circular(Corners.card),
          boxShadow: context.sfl.lift),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: context.text.titleMedium),
        const SizedBox(height: 6),
        line(1, 'In any app, tap Share.'),
        line(2, 'Choose Save for Later.'),
        line(3, 'You’re back where you were.'),
      ]),
    );
  }
}

/// A soft grey shape that stands in for something still loading, breathing
/// slowly. Still when motion is reduced.
class Bone extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  const Bone({super.key, this.width, required this.height, this.radius = 8});

  @override
  Widget build(BuildContext context) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
          color: context.colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(radius)));
}

/// Makes the [Bone]s inside it breathe together.
class Breathing extends StatefulWidget {
  final Widget child;
  const Breathing({super.key, required this.child});

  @override
  State<Breathing> createState() => _BreathingState();
}

class _BreathingState extends State<Breathing>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _c.stop();
      _c.value = 0;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween(begin: 1.0, end: 0.45)
              .animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
          child: widget.child,
        ),
      );
}

/// Skeleton rows, the shape of the list that is coming. Shown only after
/// 300 ms, so a fast answer never flashes them.
class Bars extends StatefulWidget {
  final int rows;
  const Bars({super.key, this.rows = 3});

  @override
  State<Bars> createState() => _BarsState();
}

class _BarsState extends State<Bars> {
  bool _show = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _show = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_show) return const SizedBox.shrink();
    return Breathing(
      child: Column(children: [
        for (var r = 0; r < widget.rows; r++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Row(children: [
              const Bone(width: 56, height: 56, radius: Corners.tile),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FractionallySizedBox(
                          widthFactor: r.isEven ? 0.9 : 0.7,
                          child: const Bone(height: 16)),
                      const SizedBox(height: 8),
                      const Bone(height: 12, width: 140, radius: 6),
                    ]),
              ),
            ]),
          ),
      ]),
    );
  }
}

/// "Earlier today", "Yesterday", "Topics": a small quiet heading in a list.
class ListHeading extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const ListHeading(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
        child: Row(children: [
          Expanded(
            child: Semantics(
                header: true,
                child: Text(text,
                    style: context.text.titleSmall
                        ?.copyWith(color: context.colors.onSurfaceVariant))),
          ),
          ?trailing,
        ]),
      );
}

/// A centred message for a page with nothing else on it: a drawing, a line
/// or two, and the one thing to do next.
class Centered extends StatelessWidget {
  final String title;
  final String? body;
  final Art? art;
  final List<Widget> actions;
  const Centered(
      {super.key, required this.title, this.body, this.art, this.actions = const []});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (art != null) ...[
            InkArt(art!, height: 128),
            const SizedBox(height: 20),
          ],
          Semantics(
            header: true,
            child: Text(title,
                textAlign: TextAlign.center, style: context.text.titleLarge),
          ),
          if (body != null) ...[
            const SizedBox(height: 8),
            Text(body!,
                textAlign: TextAlign.center,
                style: context.text.bodyLarge
                    ?.copyWith(color: context.colors.onSurfaceVariant)),
          ],
          if (actions.isNotEmpty) const SizedBox(height: 20),
          ...actions,
        ]),
      );
}

/// The quiet line shown after a request has failed.
class OfflineLine extends StatelessWidget {
  final int changes;
  final VoidCallback onRetry;
  const OfflineLine({super.key, required this.changes, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final more = changes == 0
        ? ''
        : ' $changes ${changes == 1 ? 'change' : 'changes'} will sync when your server is back.';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.fromLTRB(14, 2, 4, 2),
      decoration: BoxDecoration(
          color: c.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(Corners.button)),
      child: Row(children: [
        ExcludeSemantics(
            child: Icon(Icons.cloud_off_rounded,
                size: 18, color: c.onSurfaceVariant)),
        const SizedBox(width: 10),
        Expanded(
            child: Text('Reading from this phone.$more',
                style: context.text.bodyMedium)),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ]),
    );
  }
}
