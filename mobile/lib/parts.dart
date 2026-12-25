import 'package:material_ui/material_ui.dart';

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
/// Material's SegmentedButton can't be themed into this shape.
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
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: DecoratedBox(
        decoration: BoxDecoration(
            color: context.sfl.track, borderRadius: BorderRadius.circular(24)),
        child: Row(children: [
          for (final (i, o) in options.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                inMutuallyExclusiveGroup: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => onSelected(i),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    margin: const EdgeInsets.all(4),
                    padding: const EdgeInsets.all(4),
                    alignment: Alignment.center,
                    decoration: i != selected
                        ? null
                        : BoxDecoration(
                            color: context.sfl.trackChosen,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: const [
                              BoxShadow(
                                  offset: Offset(0, 1),
                                  blurRadius: 3,
                                  color: Color(0x29141A32)),
                            ],
                          ),
                    child: Text(o,
                        textAlign: TextAlign.center,
                        style: context.text.labelLarge!.copyWith(
                            color: i == selected
                                ? c.onSurface
                                : c.onSurfaceVariant)),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Where a point came from: "4:40", "p. 14", "Shot 2", or a quote mark. The
/// tag is 28 high; the area that takes the tap is at least 48 by 48, and it
/// overlaps the row's own padding, so the row doesn't grow.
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
              padding: EdgeInsets.fromLTRB(icon != null && text != null ? 6 : 8, 0, 8, 0),
              decoration: BoxDecoration(
                  color: c.primaryContainer,
                  borderRadius: BorderRadius.circular(8)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null)
                  Icon(icon, size: text == null ? 16 : 14, color: c.onPrimaryContainer),
                if (icon != null && text != null) const SizedBox(width: 3),
                if (text != null)
                  Text(text!,
                      style: context.text.labelMedium!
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

/// A key point with its tag. 13 above and below the text, and the tag's 48 px
/// target reaches into that space.
class PointRow extends StatelessWidget {
  final String text;

  /// Builds the tag for the side it ends up on, or null when nothing backs
  /// the point up.
  final SourceTag Function(Alignment alignment)? tag;
  final bool first;
  const PointRow({super.key, required this.text, this.tag, this.first = false});

  @override
  Widget build(BuildContext context) {
    final below = tag != null && largeText(context);
    final words = Padding(
      padding: EdgeInsets.only(top: 13, bottom: below ? 0 : 13),
      child: Text(text, style: context.text.bodyLarge),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: first
            ? null
            : Border(top: BorderSide(color: context.colors.outlineVariant)),
      ),
      child: below
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: double.infinity, child: words),
              tag!(Alignment.centerLeft),
            ])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: words),
              if (tag != null) ...[
                const SizedBox(width: 12),
                tag!(Alignment.centerRight),
              ],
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
                    color: context.colors.surfaceContainer, width: 2),
              ),
            ),
          ),
      ]);
}

/// The turning ring beside "Making your card": a quarter circle on a track,
/// 1.4 seconds a turn. Still when animations are off.
class Ring extends StatefulWidget {
  final double size;
  const Ring({super.key, this.size = 24});

  @override
  State<Ring> createState() => _RingState();
}

class _RingState extends State<Ring> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RotationTransition(
          turns: _c,
          child: SizedBox.square(
            dimension: widget.size,
            child: const CircularProgressIndicator(value: .25),
          ),
        ),
      );
}
