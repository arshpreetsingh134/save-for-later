import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Today's progress as a hand tally: one stroke per card, and the fifth
/// closes it. Draws the newest stroke along its length when [done] goes up.
class Tally extends StatefulWidget {
  /// Cards in today's batch, 1 to 5.
  final int total;

  /// How many of them have been dealt with: Done, Later or Archive.
  final int done;

  /// 56 on Today, 26 in a card's top bar, 160 on the end screen, 64 in first run.
  final double height;

  /// Spoken instead of "2 of 5 done", for example "All five done".
  final String? label;

  /// Draw the newest stroke when first shown, as if it had just been earned:
  /// for the end screen, which is built after the last card has gone.
  final bool drawLast;

  const Tally({
    super.key,
    required this.total,
    required this.done,
    this.height = 56,
    this.label,
    this.drawLast = false,
  });

  @override
  State<Tally> createState() => _TallyState();
}

class _TallyState extends State<Tally> with SingleTickerProviderStateMixin {
  // The stroke waits 80 ms, so the next card is already moving in.
  static const _wait = Duration(milliseconds: 80);
  late final _c = AnimationController(vsync: this, value: 1);
  late Animation<double> _progress = _c;
  bool _entered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entered) return;
    _entered = true;
    if (widget.drawLast && widget.done > 0) {
      _c.value = MediaQuery.disableAnimationsOf(context) ? 1 : 0;
      _draw(wait: const Duration(milliseconds: 260));
    }
  }

  @override
  void didUpdateWidget(Tally old) {
    super.didUpdateWidget(old);
    if (widget.done <= old.done || widget.total != old.total) {
      _c.value = 1; // Undo, or a new day: no animation
      return;
    }
    _draw();
  }

  void _draw({Duration wait = _wait}) {
    final closes = widget.total == 5 && widget.done == 5;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
      if (closes) HapticFeedback.mediumImpact();
      return;
    }
    final draw = closes ? Durations.long4 : Durations.long1;
    final whole = wait + draw;
    _progress = CurvedAnimation(
      parent: _c,
      curve: Interval(wait.inMilliseconds / whole.inMilliseconds, 1,
          curve: Curves.easeOutCubic),
    );
    _c.duration = whole;
    _c.forward(from: 0).whenComplete(() {
      if (closes && mounted) HapticFeedback.mediumImpact();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.total.clamp(1, 5);
    return Semantics(
      image: true,
      label: widget.label ?? '${widget.done} of ${widget.total} done',
      child: SizedBox(
        height: widget.height,
        width: widget.height * TallyPainter.boxWidth(total) / TallyPainter.boxHeight,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            painter: TallyPainter(
              total: total,
              done: widget.done.clamp(0, total),
              progress: _progress.value,
              ink: context.colors.primary,
              idle: context.sfl.tallyIdle,
            ),
          ),
        ),
      ),
    );
  }
}

/// The strokes, in a box 64 high and 82 wide (narrower below five cards).
/// Everything is scaled together, so the stroke keeps its proportion.
class TallyPainter extends CustomPainter {
  final int total;
  final int done;

  /// How much of the newest stroke is drawn, 0 to 1.
  final double progress;
  final Color ink;
  final Color idle;

  const TallyPainter({
    required this.total,
    required this.done,
    this.progress = 1,
    required this.ink,
    required this.idle,
  });

  static const boxHeight = 64.0;
  static const strokeWidth = 7.0;

  static double boxWidth(int total) => total >= 5 ? 82 : 24 + 19.0 * (total - 1);

  /// Top and bottom of each upright.
  static const uprights = [
    (Offset(13.5, 8), Offset(10.5, 56)),
    (Offset(31.5, 6), Offset(30.5, 58)),
    (Offset(49.5, 8), Offset(50.5, 56)),
    (Offset(69.5, 6), Offset(70, 58)),
  ];

  /// The fifth stroke, from lower left to upper right.
  static const cross = (Offset(4, 47), Offset(78, 17));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / boxHeight);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    void line((Offset, Offset) s, Color color, [double part = 1]) {
      if (part <= 0) return;
      canvas.drawLine(s.$1, Offset.lerp(s.$1, s.$2, part)!, pen..color = color);
    }

    // An undrawn fifth stroke lies under the uprights, a drawn one on top.
    if (total == 5 && (done < 5 || progress < 1)) line(cross, idle);
    for (var i = 0; i < total && i < 4; i++) {
      final newest = i == done - 1;
      if (i >= done || (newest && progress < 1)) line(uprights[i], idle);
      if (i < done) line(uprights[i], ink, newest ? progress : 1);
    }
    if (total == 5 && done == 5) line(cross, ink, progress);
  }

  @override
  bool shouldRepaint(TallyPainter old) =>
      old.total != total ||
      old.done != done ||
      old.progress != progress ||
      old.ink != ink ||
      old.idle != idle;
}

/// The Today tab's icon: the same five strokes on a 24 grid. Takes its colour
/// and size from IconTheme, like any Icon.
class TallyIcon extends StatelessWidget {
  final double? size;
  const TallyIcon({super.key, this.size});

  @override
  Widget build(BuildContext context) => _GridIcon(size, const [
        (Offset(5.5, 4.5), Offset(5, 19.5)),
        (Offset(10, 4), Offset(10, 20)),
        (Offset(14.5, 4.5), Offset(14.5, 19.5)),
        (Offset(19, 4), Offset(19, 20)),
        (Offset(2, 16.5), Offset(22, 7.5)),
      ]);
}

/// The Library tab's icon: a card with two more behind it.
class LibraryIcon extends StatelessWidget {
  final double? size;
  const LibraryIcon({super.key, this.size});

  @override
  Widget build(BuildContext context) => _GridIcon(size, const [
        (Offset(7, 3), Offset(17, 3)),
        (Offset(5, 7), Offset(19, 7)),
      ], box: RRect.fromLTRBR(3, 11, 21, 22, const Radius.circular(2.5)));
}

class _GridIcon extends StatelessWidget {
  final double? size;
  final List<(Offset, Offset)> lines;
  final RRect? box;
  const _GridIcon(this.size, this.lines, {this.box});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(size ?? theme.size ?? 24),
      painter: _GridIconPainter(lines, box, theme.color ?? context.colors.onSurface),
    );
  }
}

class _GridIconPainter extends CustomPainter {
  final List<(Offset, Offset)> lines;
  final RRect? box;
  final Color color;
  const _GridIconPainter(this.lines, this.box, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..color = color;
    for (final (a, b) in lines) {
      canvas.drawLine(a, b, pen);
    }
    if (box != null) canvas.drawRRect(box!, pen);
  }

  @override
  bool shouldRepaint(_GridIconPainter old) => old.color != color;
}

/// The app's waiting sign: the five strokes of the tally drawing themselves
/// one after another, then lifting off the page. Used wherever a spinner
/// would be. Fully drawn and still when motion is reduced.
class InkLoader extends StatefulWidget {
  final double size;
  final Color? color;
  const InkLoader({super.key, this.size = 24, this.color});

  @override
  State<InkLoader> createState() => _InkLoaderState();
}

class _InkLoaderState extends State<InkLoader>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _c.value = 0.8;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(widget.size * 82 / 64, widget.size),
            painter: _LoaderPainter(
                _c, widget.color ?? context.colors.primary, context.sfl.tallyIdle),
          ),
        ),
      );
}

class _LoaderPainter extends CustomPainter {
  final Animation<double> t;
  final Color ink;
  final Color idle;
  _LoaderPainter(this.t, this.ink, this.idle) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / TallyPainter.boxHeight);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = TallyPainter.strokeWidth
      ..strokeCap = StrokeCap.round;
    final strokes = [...TallyPainter.uprights, TallyPainter.cross];
    // Drawn over the first 70% of the turn, one stroke after another; then
    // all five fade together.
    final v = t.value;
    final fade = v < 0.8 ? 1.0 : 1 - (v - 0.8) / 0.2;
    for (final (i, s) in strokes.indexed) {
      canvas.drawLine(s.$1, s.$2, pen..color = idle);
      final part = ((v - i * 0.13) / 0.2).clamp(0.0, 1.0);
      if (part <= 0) continue;
      canvas.drawLine(
          s.$1,
          Offset.lerp(s.$1, s.$2, Curves.easeOutCubic.transform(part))!,
          pen..color = ink.withValues(alpha: fade));
    }
  }

  @override
  bool shouldRepaint(_LoaderPainter old) => old.ink != ink || old.idle != idle;
}
