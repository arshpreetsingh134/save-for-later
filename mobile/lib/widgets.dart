import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'cache.dart';
import 'models.dart';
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

/// A stored picture. Shows a quiet tile with the kind's icon while loading,
/// when there is none, and when it can't be had.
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
  Widget build(BuildContext context) {
    final tile = Container(
      width: width,
      height: height,
      color: context.colors.surfaceContainerHigh,
      alignment: Alignment.center,
      child: Icon(kindIcon(kind), size: 24, color: context.colors.onSurfaceVariant),
    );
    Widget image(File f) => Image.file(f,
        width: width,
        height: height,
        fit: fit,
        alignment: alignment,
        errorBuilder: (_, _, _) => tile);
    final id = assetId;
    final stored = id == null ? null : Cache.pictureIfStored(id, w);
    return ClipRRect(
      borderRadius: BorderRadius.circular(corner),
      child: ExcludeSemantics(
        child: id == null
            ? tile
            : stored != null
                ? image(stored)
                : FutureBuilder<File?>(
                    future: Cache.picture(id, w),
                    builder: (_, s) => s.data == null ? tile : image(s.data!),
                  ),
      ),
    );
  }
}

/// The frame a card's picture gets, by kind. Null means no picture.
Size? pictureSize(String type, {bool open = false}) => switch (type) {
      'instagram_post' => open ? const Size(76, 95) : const Size(84, 105),
      'article' => const Size(84, 84),
      'youtube' => const Size(112, 63),
      'video' => const Size(112, 63),
      'instagram_reel' => const Size(64, 112),
      'pdf' => const Size(74, 98),
      'image' => open ? const Size(58, 112) : const Size(76, 112),
      _ => null,
    };

/// "May be incomplete" and "Needs screenshots" as small yellow tags.
class YellowTag extends StatelessWidget {
  final String text;
  const YellowTag(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 22),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
          color: c.tertiaryContainer, borderRadius: BorderRadius.circular(6)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        ExcludeSemantics(
            child: Icon(Icons.warning_amber_rounded,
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

/// The kind's icon and one line: "Instagram · 40 sec · saved yesterday".
class KindLine extends StatelessWidget {
  final String type;
  final String text;
  final Widget? after;
  const KindLine(this.type, this.text, {super.key, this.after});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(children: [
      ExcludeSemantics(
          child: Icon(kindIcon(type), size: 16, color: c.onSurfaceVariant)),
      const SizedBox(width: 6),
      Flexible(
        child: Text(text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall?.copyWith(color: c.onSurfaceVariant)),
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
      width: 54,
      height: 54,
      decoration: BoxDecoration(
          color: color ?? c.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12)),
      alignment: Alignment.center,
      child: child);
  if (i.isFailed) {
    return (
      tile: box(Icon(Icons.warning_amber_rounded, color: c.onErrorContainer),
          c.errorContainer),
      line: '${plainError(i.error, sourceType: i.sourceType, h24: h24(context)).text} Tap to fix it',
    );
  }
  if (i.needsCapture) {
    if (i.waitsByItself) {
      final p = plainError(i.error,
          sourceType: i.sourceType, retryAt: i.retryAt, h24: h24(context));
      return (
        tile: box(Icon(Icons.schedule, color: c.onSurfaceVariant)),
        line: p.text.split('. ').first,
      );
    }
    return (
      tile: box(Icon(Icons.warning_amber_rounded, color: c.onTertiaryContainer),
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

/// One card in a list: picture, title, kind line, and its state at the right.
class CardRow extends StatelessWidget {
  final Item item;
  final VoidCallback onTap;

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
    required this.onTap,
    this.date,
    this.showState = false,
    this.below,
    this.trailing,
  });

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
        state = Icon(Icons.schedule, size: 20, color: c.onSurfaceVariant);
        spoken = 'Back ${longDate(i.restingUntil!, DateTime.now())}';
      } else if (i.isRead) {
        state = Icon(Icons.check, size: 20, color: c.onSurfaceVariant);
        spoken = 'Done';
      } else if (!i.isArchived) {
        state = Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle));
        spoken = 'Unread';
      }
    }

    return Semantics(
      button: true,
      label: spoken.isEmpty ? null : spoken,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 76),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
            child: Row(children: [
              if (card)
                Pic(
                    assetId: i.thumbnailAssetId,
                    width: 54,
                    height: 54,
                    kind: i.sourceType)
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
                          style: t.titleMedium),
                      const SizedBox(height: 3),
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

/// A card that has been dealt with today: 48 high, one quiet line.
class DealtRow extends StatelessWidget {
  final Item item;
  final VoidCallback onTap;
  const DealtRow({super.key, required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final i = item;
    final (icon, word) = i.isArchived
        ? (Icons.archive_outlined, 'Archived')
        : i.restingUntil != null
            ? (Icons.schedule, 'Back ${longDate(i.restingUntil!, DateTime.now())}')
            : (Icons.check, 'Done');
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            SizedBox(
                width: 54,
                child: ExcludeSemantics(
                    child: Icon(icon, size: 22, color: c.primary))),
            const SizedBox(width: 14),
            Expanded(
              child: Text(i.displayTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyMedium
                      ?.copyWith(color: c.onSurfaceVariant)),
            ),
            const SizedBox(width: 12),
            Text(word,
                style: context.text.labelMedium
                    ?.copyWith(color: c.onSurfaceVariant)),
          ]),
        ),
      ),
    );
  }
}

/// The yellow row: something needs the person.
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
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        color: c.tertiaryContainer,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
            child: Row(children: [
              ExcludeSemantics(
                  child: Icon(Icons.warning_amber_rounded,
                      size: 24, color: c.onTertiaryContainer)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: context.text.titleMedium
                              ?.copyWith(color: c.onTertiaryContainer)),
                      Text(line,
                          style: context.text.bodySmall
                              ?.copyWith(color: c.onTertiaryContainer)),
                    ]),
              ),
              Icon(Icons.chevron_right, size: 20, color: c.onTertiaryContainer),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The yellow row's words for what is waiting.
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
      child: Material(
        color: background ?? Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: width, minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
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

/// The one card on Today that has buttons.
class NextCard extends StatelessWidget {
  final Item item;
  final VoidCallback onRead;
  final VoidCallback onDone;
  final VoidCallback onLater;
  final VoidCallback onArchive;
  const NextCard({
    super.key,
    required this.item,
    required this.onRead,
    required this.onDone,
    required this.onLater,
    required this.onArchive,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final i = item;
    final size = largeText(context) || i.thumbnailAssetId == null
        ? null
        : pictureSize(i.sourceType);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Semantics(
        label: 'Next card',
        container: true,
        child: Material(
          color: context.sfl.card,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: c.outlineVariant)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onRead,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(11, 14, 11, 10),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              KindLine(i.sourceType, kindText(i, date: 'today')),
                              if (i.card?.lowConfidence == true) ...[
                                const SizedBox(height: 6),
                                const YellowTag('May be incomplete'),
                              ],
                              const SizedBox(height: 6),
                              Text(i.displayTitle,
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.titleLarge),
                            ]),
                      ),
                      if (size != null) ...[
                        const SizedBox(width: 14),
                        Pic(
                            assetId: i.thumbnailAssetId,
                            w: 320,
                            width: size.width,
                            height: size.height,
                            corner: 14,
                            kind: i.sourceType),
                      ],
                    ]),
                    if ((i.card?.gist ?? '').isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(i.card!.gist,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyLarge),
                    ],
                    const SizedBox(height: 10),
                    Builder(builder: (context) {
                      final read = FilledButton.icon(
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 52)),
                        onPressed: onRead,
                        icon: const Icon(Icons.menu_book_outlined, size: 20),
                        label: const Text('Read'),
                      );
                      final three = [
                        IconOver(
                            icon: Icons.archive_outlined,
                            label: 'Archive',
                            width: 64,
                            onTap: onArchive),
                        IconOver(
                            icon: Icons.schedule,
                            label: 'Later',
                            onTap: onLater),
                        IconOver(
                            icon: Icons.check, label: 'Done', onTap: onDone),
                      ];
                      // At large text the three get a row of their own.
                      if (largeText(context)) {
                        return Column(children: [
                          Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceEvenly,
                              children: three),
                          const SizedBox(height: 8),
                          SizedBox(width: double.infinity, child: read),
                        ]);
                      }
                      return Row(children: [
                        three[0],
                        const SizedBox(width: 2),
                        three[1],
                        const SizedBox(width: 2),
                        three[2],
                        const SizedBox(width: 10),
                        Expanded(child: read),
                      ]);
                    }),
                  ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A quiet or yellow box with an icon, a title, a line and text actions.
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
    this.corner = 16,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final on = yellow ? c.onTertiaryContainer : c.onSurface;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
          color: yellow ? c.tertiaryContainer : c.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(corner)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (leading != null || icon != null) ...[
          ExcludeSemantics(
              child: leading ??
                  Icon(icon,
                      size: 22,
                      color: yellow ? c.onTertiaryContainer : c.onSurfaceVariant)),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (title != null)
              Text(title!, style: context.text.titleSmall?.copyWith(color: on)),
            if (title != null && body != null) const SizedBox(height: 3),
            if (body != null)
              Text(body!, style: context.text.bodyMedium?.copyWith(color: on)),
            if (actions.isNotEmpty)
              Wrap(spacing: 20, children: [
                for (final (label, tap) in actions)
                  InkWell(
                    onTap: tap,
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(minHeight: 48, minWidth: 48),
                      child: Align(
                        widthFactor: 1,
                        alignment: Alignment.centerLeft,
                        child: Text(label,
                            style: context.text.labelLarge?.copyWith(
                                color: on,
                                decoration: TextDecoration.underline)),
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
    Widget line(IconData icon, String text) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(children: [
            ExcludeSemantics(child: Icon(icon, color: c.primary)),
            const SizedBox(width: 14),
            Expanded(child: Text(text, style: context.text.bodyLarge)),
          ]),
        );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: context.sfl.card,
          border: Border.all(color: c.outlineVariant),
          borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: context.text.titleMedium),
        const SizedBox(height: 6),
        line(Icons.share_outlined, 'In any app, tap Share.'),
        line(Icons.add, 'Choose Save for Later.'),
        line(Icons.check, 'You’re back where you were.'),
      ]),
    );
  }
}

/// Rounded bars where text will be. Shown only after 300 ms.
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
    final c = context.colors.surfaceContainerHighest;
    return ExcludeSemantics(
      child: Column(children: [
        for (var r = 0; r < widget.rows; r++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
            child: Row(children: [
              Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                      color: c, borderRadius: BorderRadius.circular(12))),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                          height: 16,
                          decoration: BoxDecoration(
                              color: c, borderRadius: BorderRadius.circular(8))),
                      const SizedBox(height: 8),
                      Container(
                          height: 12,
                          width: 140,
                          decoration: BoxDecoration(
                              color: c, borderRadius: BorderRadius.circular(6))),
                    ]),
              ),
            ]),
          ),
      ]),
    );
  }
}

/// "Earlier today", "Yesterday", "Topics": a small heading in a list.
class ListHeading extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const ListHeading(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
        child: Row(children: [
          Expanded(
            child: Semantics(
                header: true,
                child: Text(text, style: context.text.titleSmall)),
          ),
          ?trailing,
        ]),
      );
}

/// A centred message for a page with nothing else on it.
class Centered extends StatelessWidget {
  final String title;
  final String? body;
  final List<Widget> actions;
  const Centered({super.key, required this.title, this.body, this.actions = const []});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(title,
              textAlign: TextAlign.center, style: context.text.titleLarge),
          if (body != null) ...[
            const SizedBox(height: 8),
            Text(body!,
                textAlign: TextAlign.center,
                style: context.text.bodyLarge
                    ?.copyWith(color: context.colors.onSurfaceVariant)),
          ],
          if (actions.isNotEmpty) const SizedBox(height: 16),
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
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      padding: const EdgeInsets.fromLTRB(14, 2, 4, 2),
      decoration: BoxDecoration(
          color: c.surfaceContainerHigh, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        ExcludeSemantics(
            child: Icon(Icons.cloud_off_outlined,
                size: 20, color: c.onSurfaceVariant)),
        const SizedBox(width: 10),
        Expanded(
            child: Text('Reading from this phone.$more',
                style: context.text.bodyMedium)),
        TextButton(onPressed: onRetry, child: const Text('Retry')),
      ]),
    );
  }
}
