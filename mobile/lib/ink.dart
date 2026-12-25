import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:path_parsing/path_parsing.dart';

import 'motion.dart';
import 'theme.dart';

// Everything the app draws by hand: the kind glyphs, the illustrations and
// the small ink animations. One style throughout: round-capped strokes in
// stone ink, a second stroke in the indigo accent, and a slight wobble so no
// line is quite straight. Shapes are written as SVG path data and drawn along
// their length, so they can appear the way a pen would draw them.

class _Proxy extends PathProxy {
  final Path path = Path();
  @override
  void close() => path.close();
  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) =>
      path.cubicTo(x1, y1, x2, y2, x3, y3);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}

final _parsed = <String, Path>{};

/// A [Path] from SVG path data ("M4 6h16…"), parsed once and kept.
Path svgPath(String d) => _parsed[d] ??= () {
      final p = _Proxy();
      writeSvgPathDataToPath(d, p);
      return p.path;
    }();

/// The same line as if drawn by a steady hand rather than a ruler: sampled
/// along its length and nudged sideways by smooth noise.
Path handDrawn(Path path, {int seed = 0, double amount = 0.9, double step = 5}) {
  final out = Path();
  var n = seed * 7.3;
  double noise(double x) {
    // Smooth value noise from two sines; cheap and repeatable.
    return math.sin(x * 1.7 + n) * 0.6 + math.sin(x * 0.63 + n * 1.9) * 0.4;
  }

  for (final m in path.computeMetrics()) {
    final len = m.length;
    if (len < step * 2) {
      out.addPath(m.extractPath(0, len), Offset.zero);
      continue;
    }
    final count = (len / step).ceil();
    final pts = <Offset>[];
    for (var i = 0; i <= count; i++) {
      final t = m.getTangentForOffset(len * i / count);
      if (t == null) continue;
      // The ends stay where they are, so joined strokes still meet.
      final edge = math.min(i, count - i) / 2;
      final k = amount * (edge > 1 ? 1 : edge);
      final normal = Offset(-t.vector.dy, t.vector.dx);
      pts.add(t.position + normal * (noise(i * 0.55) * k));
    }
    if (pts.length < 3) continue;
    out.moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length - 1; i++) {
      final mid = (pts[i] + pts[i + 1]) / 2;
      out.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    out.lineTo(pts.last.dx, pts.last.dy);
    if (m.isClosed) out.close();
    n += 11;
  }
  return out;
}

/// The first [part] (0 to 1) of [path], measured along every contour in turn.
Path drawnPart(Path path, double part) {
  if (part >= 1) return path;
  final out = Path();
  if (part <= 0) return out;
  final metrics = path.computeMetrics().toList();
  final total = metrics.fold(0.0, (n, m) => n + m.length);
  var left = total * part;
  for (final m in metrics) {
    if (left <= 0) break;
    out.addPath(m.extractPath(0, math.min(left, m.length)), Offset.zero);
    left -= m.length;
  }
  return out;
}

// Kind glyphs ---------------------------------------------------------------

/// What a saved thing is, as a small line drawing on a 24 grid.
const _glyphs = <String, String>{
  'article': 'M4.5 5.5h15M4.5 10h15M4.5 14.5h15M4.5 19h9',
  'pdf':
      'M7 3.5h7l4.5 4.5v12a.5.5 0 0 1-.5.5H7a.5.5 0 0 1-.5-.5V4a.5.5 0 0 1 .5-.5zM14 3.5V8h4.5M9.5 13h5M9.5 16.5h5',
  'note':
      'M4.5 19.5l1-4.2L16.2 4.6a1.6 1.6 0 0 1 2.3 0l.9.9a1.6 1.6 0 0 1 0 2.3L8.7 18.5zM14.4 6.4l3.2 3.2',
  'tweet':
      'M5 5h14a1.5 1.5 0 0 1 1.5 1.5v8A1.5 1.5 0 0 1 19 16h-7l-4.5 3.8V16H5a1.5 1.5 0 0 1-1.5-1.5v-8A1.5 1.5 0 0 1 5 5zM8 9h8M8 12.2h5',
  'youtube':
      'M4.5 6h15A1.5 1.5 0 0 1 21 7.5v9a1.5 1.5 0 0 1-1.5 1.5h-15A1.5 1.5 0 0 1 3 16.5v-9A1.5 1.5 0 0 1 4.5 6zM10.2 9.2v5.6l4.8-2.8z',
  'video':
      'M4.5 7h9A1.5 1.5 0 0 1 15 8.5v7a1.5 1.5 0 0 1-1.5 1.5h-9A1.5 1.5 0 0 1 3 15.5v-7A1.5 1.5 0 0 1 4.5 7zM15 10.6l5.5-3.1v9L15 13.4',
  'instagram_reel':
      'M8.5 3h7a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2h-7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM10.4 9.4v5.2l4.2-2.6z',
  'instagram_post':
      'M5 7.5h10A1.5 1.5 0 0 1 16.5 9v10a1.5 1.5 0 0 1-1.5 1.5H5A1.5 1.5 0 0 1 3.5 19V9A1.5 1.5 0 0 1 5 7.5zM7.5 4H18a2.5 2.5 0 0 1 2.5 2.5V17M5.5 17.5l3.3-4 2.4 2.6 1.4-1.4 2.2 2.8',
  'image':
      'M4 9V6a2 2 0 0 1 2-2h3M15 4h3a2 2 0 0 1 2 2v3M20 15v3a2 2 0 0 1-2 2h-3M9 20H6a2 2 0 0 1-2-2v-3M9 9.5h6v5H9z',
};

Path kindPath(String type) => svgPath(_glyphs[type] ?? _glyphs['article']!);

/// The kind's own-drawn glyph, sized and coloured like an [Icon].
class KindGlyph extends StatelessWidget {
  final String type;
  final double? size;
  final Color? color;
  const KindGlyph(this.type, {super.key, this.size, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(s),
        painter: _GlyphPainter(
            kindPath(type), color ?? theme.color ?? context.colors.onSurface),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  final Path path;
  final Color color;
  const _GlyphPainter(this.path, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color);
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.color != color || old.path != path;
}

// Illustrations -------------------------------------------------------------

enum Art {
  /// A cup of tea, for the end of the day's batch.
  allDone,

  /// A stack of cards with nothing on the top one yet.
  emptyLibrary,

  /// A magnifying glass over lines that don't match.
  nothingFound,

  /// A cloud with a line through it.
  offline,

  /// A phone between four crop marks.
  needsScreenshots,

  /// A server and a phone, finding each other.
  connect,

  /// An alarm clock: pick your moment.
  moment,

  /// An arrow dropping into a tray: save one thing.
  share,

  /// A card with a pen writing its third line.
  making,

  /// A small plant: nothing to do today.
  upToDate,

  /// A tray with a tick in it: nothing is waiting.
  allSent,
}

/// One pen stroke of an illustration, on a 200 by 160 sheet.
class _Stroke {
  final String d;
  final bool accent;
  const _Stroke(this.d, [this.accent = false]);
}

const _art = <Art, List<_Stroke>>{
  Art.allDone: [
    _Stroke('M58 136H146'),
    _Stroke('M72 74h56v30a22 22 0 0 1-22 22h-12a22 22 0 0 1-22-22z'),
    _Stroke('M128 82h7a11 11 0 0 1 0 22h-8'),
    _Stroke('M86 60c-7-9 7-13 0-22', true),
    _Stroke('M100 56c-7-9 7-15 0-25', true),
    _Stroke('M114 60c-7-9 7-13 0-22', true),
    _Stroke('M158 44v12M152 50h12', true),
    _Stroke('M44 70v8M40 74h8', true),
  ],
  Art.emptyLibrary: [
    _Stroke('M72 40h56'),
    _Stroke('M58 56h84'),
    _Stroke('M50 72h100a8 8 0 0 1 8 8v44a8 8 0 0 1-8 8H50a8 8 0 0 1-8-8V80a8 8 0 0 1 8-8z'),
    _Stroke('M100 90v24M88 102h24', true),
  ],
  Art.nothingFound: [
    _Stroke('M36 46h50M36 62h30'),
    _Stroke('M132 84a32 32 0 1 1-64 0a32 32 0 1 1 64 0z'),
    _Stroke('M123 107l25 25'),
    _Stroke('M84 86q6-9 12 0t12 0', true),
    _Stroke('M160 48v10M155 53h10', true),
  ],
  Art.offline: [
    _Stroke('M64 112a21 21 0 0 1 2-42a30 30 0 0 1 57-9a25 25 0 0 1 13 49'),
    _Stroke('M64 112h52'),
    _Stroke('M56 132L146 38', true),
  ],
  Art.needsScreenshots: [
    _Stroke('M76 28h48a10 10 0 0 1 10 10v84a10 10 0 0 1-10 10H76a10 10 0 0 1-10-10V38a10 10 0 0 1 10-10z'),
    _Stroke('M92 40h16'),
    _Stroke('M80 64h40M80 78h40M80 92h24'),
    _Stroke('M46 50V34h16', true),
    _Stroke('M154 50V34h-16', true),
    _Stroke('M46 110v16h16', true),
    _Stroke('M154 110v16h-16', true),
  ],
  Art.connect: [
    _Stroke('M34 78h60a6 6 0 0 1 6 6v40a6 6 0 0 1-6 6H34a6 6 0 0 1-6-6V84a6 6 0 0 1 6-6z'),
    _Stroke('M28 104h72M40 91h8M40 117h8'),
    _Stroke('M138 62h26a6 6 0 0 1 6 6v56a6 6 0 0 1-6 6h-26a6 6 0 0 1-6-6V68a6 6 0 0 1 6-6z'),
    _Stroke('M146 120h10'),
    _Stroke('M52 62q12-13 24 0', true),
    _Stroke('M42 50q22-24 44 0', true),
    _Stroke('M100 46q28-22 44 8', true),
    _Stroke('M146 42l-1 13l-12-4', true),
  ],
  Art.moment: [
    _Stroke('M56 136h88'),
    _Stroke('M134 84a34 34 0 1 1-68 0a34 34 0 1 1 68 0z'),
    _Stroke('M78 112l-8 18M122 112l8 18'),
    _Stroke('M66 52a14 14 0 0 1 20-12M134 52a14 14 0 0 0-20-12'),
    _Stroke('M100 64v20l14 9', true),
    _Stroke('M160 70v10M155 75h10', true),
  ],
  Art.share: [
    _Stroke('M48 92v28a8 8 0 0 0 8 8h88a8 8 0 0 0 8-8V92'),
    _Stroke('M70 106h60'),
    _Stroke('M100 30v60', true),
    _Stroke('M80 70l20 20l20-20', true),
    _Stroke('M150 46v10M145 51h10', true),
    _Stroke('M52 52v8M48 56h8', true),
  ],
  Art.making: [
    _Stroke('M40 48h104a8 8 0 0 1 8 8v64a8 8 0 0 1-8 8H40a8 8 0 0 1-8-8V56a8 8 0 0 1 8-8z'),
    _Stroke('M48 70h56M48 86h72'),
    _Stroke('M48 102h40', true),
    _Stroke('M96 104l5-13l52-52a6 6 0 0 1 9 9l-52 52z'),
    _Stroke('M146 46l9 9'),
  ],
  Art.upToDate: [
    _Stroke('M52 136h96'),
    _Stroke('M78 104h44l-6 32H84z'),
    _Stroke('M100 104V62'),
    _Stroke('M100 88c-20-1-28-14-28-26c15 0 26 8 28 26z', true),
    _Stroke('M100 72c2-18 12-26 26-28c0 14-8 24-26 28z', true),
  ],
  Art.allSent: [
    _Stroke('M48 92v28a8 8 0 0 0 8 8h88a8 8 0 0 0 8-8V92'),
    _Stroke('M70 106h60'),
    _Stroke('M76 58l16 16l34-36', true),
  ],
};

final _drawn = <Art, List<(Path, bool, double)>>{};

List<(Path, bool, double)> _strokesOf(Art art) => _drawn[art] ??= [
      for (final (i, s) in _art[art]!.indexed)
        () {
          final p = handDrawn(svgPath(s.d), seed: art.index * 13 + i);
          final len = p.computeMetrics().fold(0.0, (n, m) => n + m.length);
          return (p, s.accent, len);
        }(),
    ];

/// An illustration, drawn stroke by stroke the first time it is shown. Stays
/// still, fully drawn, when motion is reduced.
class InkArt extends StatefulWidget {
  final Art art;

  /// Height; the width is 5/4 of it.
  final double height;
  final bool animate;
  final Duration delay;
  const InkArt(this.art,
      {super.key,
      this.height = 144,
      this.animate = true,
      this.delay = const Duration(milliseconds: 120)});

  @override
  State<InkArt> createState() => _InkArtState();
}

class _InkArtState extends State<InkArt> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!widget.animate || Motion.reduced(context)) {
      _c.value = 1;
    } else {
      Future.delayed(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void didUpdateWidget(InkArt old) {
    super.didUpdateWidget(old);
    if (old.art != widget.art && widget.animate && !Motion.reduced(context)) {
      _c.forward(from: 0);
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
            size: Size(widget.height * 1.25, widget.height),
            painter: _ArtPainter(
                widget.art, _c, context.sfl.ink, context.colors.primary),
          ),
        ),
      );
}

class _ArtPainter extends CustomPainter {
  final Art art;
  final Animation<double> progress;
  final Color ink;
  final Color accent;
  _ArtPainter(this.art, this.progress, this.ink, this.accent)
      : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / 160);
    final strokes = _strokesOf(art);
    final total = strokes.fold(0.0, (n, s) => n + s.$3);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Each stroke takes a share of the time by its length, and starts a
    // little before the one before it has finished.
    final v = progress.value;
    var start = 0.0;
    for (final (path, isAccent, len) in strokes) {
      final share = len / total;
      final from = start * 0.82;
      final to = math.min(1.0, from + share * 0.82 + 0.18);
      start += share;
      final t = v >= 1 ? 1.0 : ((v - from) / (to - from)).clamp(0.0, 1.0);
      if (t <= 0) continue;
      pen.color = isAccent ? accent : ink;
      canvas.drawPath(
          drawnPart(path, Curves.easeInOutCubic.transform(t)), pen);
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) =>
      old.art != art || old.ink != ink || old.accent != accent;
}

/// A tick that draws itself: on Done, on Saved.
class InkCheck extends StatefulWidget {
  final double size;
  final Color? color;
  final double stroke;

  /// Draw when first shown. Otherwise shown already drawn.
  final bool animate;
  final Duration delay;
  const InkCheck(
      {super.key,
      this.size = 24,
      this.color,
      this.stroke = 2.4,
      this.animate = true,
      this.delay = Duration.zero});

  @override
  State<InkCheck> createState() => _InkCheckState();
}

class _InkCheckState extends State<InkCheck> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Motion.slow);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!widget.animate || Motion.reduced(context)) {
      _c.value = 1;
    } else {
      Future.delayed(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _CheckPainter(
              CurvedAnimation(parent: _c, curve: Motion.enter),
              widget.color ?? IconTheme.of(context).color ?? context.colors.primary,
              widget.stroke),
        ),
      );
}

class _CheckPainter extends CustomPainter {
  final Animation<double> progress;
  final Color color;
  final double stroke;
  _CheckPainter(this.progress, this.color, this.stroke) : super(repaint: progress);

  static final _path = svgPath('M5 12.6l4.6 4.6L19 7.4');

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
        drawnPart(_path, progress.value),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color);
  }

  @override
  bool shouldRepaint(_CheckPainter old) =>
      old.color != color || old.stroke != stroke;
}

/// Paper grain: a small tile of faint specks, made once and repeated.
ui.Image? _grainTile;
ui.Image grainTile() => _grainTile ??= () {
      const n = 96;
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      final r = math.Random(7);
      final dark = Paint()..color = const Color(0x12000000);
      final light = Paint()..color = const Color(0x16FFFFFF);
      for (var i = 0; i < 900; i++) {
        canvas.drawRect(
            Rect.fromLTWH(r.nextDouble() * n, r.nextDouble() * n, 1, 1),
            i.isEven ? dark : light);
      }
      return rec.endRecording().toImageSync(n, n);
    }();
