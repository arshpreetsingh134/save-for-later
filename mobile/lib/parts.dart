import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'tally.dart';
import 'theme.dart';

/// The message at the bottom: names the card, offers one action, goes after
/// six seconds. A SnackBar with an action stays for ever unless `persist` is
/// false, and with TalkBack on that is exactly what's wanted.
void showMessage(BuildContext context, String text,
    {String? action, VoidCallback? onAction}) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
      content: Text(text),
      duration: const Duration(seconds: 6),
      persist: MediaQuery.accessibleNavigationOf(context),
      action: action == null
          ? null
          : SnackBarAction(label: action, onPressed: onAction ?? () {}),
    ));
}

/// Two or three choices in one pill-shaped track: Recent and Topics, Theme.
/// The chosen pill slides to its new place.
class Segmented extends StatelessWidget {
  final String label;
  final List<String> options;
  final int selected;
  final ValueChanged<int> onSelected;
  const Segmented({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = options.length;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: DecoratedBox(
        decoration: BoxDecoration(
            color: context.sfl.track, borderRadius: BorderRadius.circular(24)),
        child: Stack(children: [
          Positioned.fill(
            child: AnimatedAlign(
              alignment: Alignment(n == 1 ? 0 : -1 + 2 * selected / (n - 1), 0),
              duration: Motion.of(context, Motion.base),
              curve: Motion.enter,
              child: FractionallySizedBox(
                widthFactor: 1 / n,
                heightFactor: 1,
                child: Container(
                  margin: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                      color: context.sfl.trackChosen,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: context.sfl.lift),
                ),
              ),
            ),
          ),
          Row(children: [
            for (final (i, o) in options.indexed)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == selected,
                  inMutuallyExclusiveGroup: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () {
                      if (i != selected) HapticFeedback.selectionClick();
                      onSelected(i);
                    },
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.all(8),
                      alignment: Alignment.center,
                      child: AnimatedDefaultTextStyle(
                        duration: Motion.of(context, Motion.base),
                        style: context.text.labelLarge!.copyWith(
                            color: i == selected
                                ? c.onSurface
                                : c.onSurfaceVariant),
                        child: Text(o, textAlign: TextAlign.center),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}

/// Where a point came from: "4:40", "p. 14", "Shot 2", or a quote mark, as a
/// small pill. The pill is 28 high; the area that takes the tap is at least
/// 48 by 48.
class SourceTag extends StatelessWidget {
  final String? text;
  final IconData? icon;

  /// What TalkBack says: "Play from 4 minutes 40", "Show page 14".
  final String semanticLabel;
  final VoidCallback onTap;
  final Alignment alignment;
  const SourceTag({
    super.key,
    this.text,
    this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.alignment = Alignment.centerRight,
  }) : assert(text != null || icon != null);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true, // its own stop for TalkBack, apart from the point's text
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Align(
            alignment: alignment,
            widthFactor: 1,
            heightFactor: 1,
            child: Container(
              constraints: const BoxConstraints(minHeight: 28),
              padding: EdgeInsets.fromLTRB(
                  icon != null && text != null ? 7 : 10, 0, 10, 0),
              decoration: BoxDecoration(
                  color: c.primaryContainer,
                  borderRadius: BorderRadius.circular(99)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null)
                  Icon(icon, size: text == null ? 16 : 14, color: c.onPrimaryContainer),
                if (icon != null && text != null) const SizedBox(width: 3),
                if (text != null)
                  Text(text!,
                      style: context.text.labelMedium!.tnum
                          .copyWith(color: c.onPrimaryContainer)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// From about 150% text size, pictures leave the title area, tags drop below
/// their point, and the action bar becomes two rows of two.
bool largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) >= 24;

/// A key point as a numbered block: the number in the margin, the words,
/// and under them the pill that says where they came from.
class PointRow extends StatelessWidget {
  final String text;
  final int number;

  /// Builds the tag, or null when nothing backs the point up.
  final SourceTag Function(Alignment alignment)? tag;
  final bool first;
  const PointRow(
      {super.key,
      required this.text,
      required this.number,
      this.tag,
      this.first = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(top: first ? 8 : 14, bottom: tag == null ? 6 : 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 34,
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Text('$number',
                  style: context.text.titleLarge?.tnum
                      .copyWith(color: c.primary)),
            ),
          ),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: context.text.bodyLarge),
            if (tag != null)
              Transform.translate(
                  offset: const Offset(0, -2), child: tag!(Alignment.centerLeft)),
          ]),
        ),
      ]),
    );
  }
}

/// The dot on the Library tab, around its icon. TalkBack then reads "1 item
/// needs you, Library, Tab 2 of 3". A tooltip on the tab wouldn't be read.
class NeedsDot extends StatelessWidget {
  final int count;
  final Widget child;
  const NeedsDot({super.key, required this.count, required this.child});

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        Semantics(
          label: switch (count) {
            0 => null,
            1 => '1 item needs you',
            _ => '$count items need you',
          },
          child: child,
        ),
        if (count > 0)
          Positioned(
            left: 18,
            top: -3,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: context.sfl.needsDot,
                shape: BoxShape.circle,
                border: Border.all(
                    color: context.colors.surface, width: 2),
              ),
            ),
          ),
      ]);
}

/// The waiting sign beside "Making your card": the tally drawing itself.
/// (Named for the ring it replaced.)
class Ring extends StatelessWidget {
  final double size;
  const Ring({super.key, this.size = 24});

  @override
  Widget build(BuildContext context) => InkLoader(size: size * 0.8);
}
