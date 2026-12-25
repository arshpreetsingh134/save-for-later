import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'cache.dart';
import 'ink.dart';
import 'models.dart';
import 'motion.dart';

/// A number from a string that is the same on every phone and every run
/// (FNV-1a). `String.hashCode` promises neither.
int stableHash(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return h;
}

/// Where a kind sits on the colour wheel when a card has no topic.
double _kindHue(String kind) => switch (kind) {
      'youtube' => 6,
      'video' => 346,
      'instagram_post' => 282,
      'instagram_reel' => 318,
      'tweet' => 204,
      'pdf' => 18,
      'image' => 164,
      'note' => 46,
      _ => 28,
    };

/// A card's face when it has no picture of its own: soft washes of one hue,
/// a few contour lines, paper grain and the kind's glyph. Made from the
/// card's id, so a card looks the same every time and nothing like its
/// neighbours; the hue comes from its topic, so a topic hangs together.
class CoverPainter extends CustomPainter {
  final int seed;
  final double hue;
  final bool dark;
  final String kind;
  final bool glyph;
  const CoverPainter({
    required this.seed,
    required this.hue,
    required this.dark,
    required this.kind,
    this.glyph = true,
  });

  Color _c(double h, double s, double l, [double a = 1]) =>
      HSLColor.fromAHSL(a, h % 360, s, l).toColor();

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(seed);
    final rect = Offset.zero & size;
    final short = size.shortestSide;
    final long = size.longestSide;
    canvas.save();
    canvas.clipRect(rect);

    // Paper.
    canvas.drawRect(
        rect,
        Paint()
          ..color = dark ? _c(hue, 0.20, 0.16) : _c(hue, 0.42, 0.915));

    // Three washes of neighbouring hues, each a circle that fades to
    // nothing at its edge.
    final washes = dark
        ? [
            _c(hue + 16, 0.40, 0.30),
            _c(hue - 22, 0.34, 0.25),
            _c(hue + 34, 0.28, 0.22),
          ]
        : [
            _c(hue + 16, 0.62, 0.80),
            _c(hue - 22, 0.56, 0.845),
            _c(hue + 34, 0.48, 0.87),
          ];
    for (final (i, color) in washes.indexed) {
      final centre = Offset(
          size.width * (0.1 + 0.8 * r.nextDouble()),
          size.height * (i == 0 ? 0.15 + 0.3 * r.nextDouble() : 0.3 + 0.7 * r.nextDouble()));
      final radius = long * (0.45 + 0.35 * r.nextDouble());
      canvas.drawCircle(
          centre,
          radius,
          Paint()
            ..shader = ui.Gradient.radial(centre, radius,
                [color, color.withValues(alpha: 0)], const [0.15, 1]));
    }

    // A few ink lines, in one of three hands: rings around a point (like
    // rings in wood), slow waves, or a run of tally-like strokes.
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1, short / 120)
      ..color = dark ? const Color(0x1FFFFFFF) : const Color(0x161C1917);
    final small = short < 80;
    switch (seed % 3) {
      case 0:
        final focus = Offset(size.width * (0.15 + 0.7 * r.nextDouble()),
            size.height * (0.2 + 0.7 * r.nextDouble()));
        final rings = small ? 2 : 5;
        final gap = long / (rings + 2.5);
        final turn = r.nextDouble() * math.pi * 2;
        for (var i = 1; i <= rings; i++) {
          final sweep = math.pi * (0.9 + 0.8 * r.nextDouble());
          canvas.drawArc(Rect.fromCircle(center: focus, radius: gap * i * 0.9),
              turn + i * 0.5, sweep, false, line);
        }
      case 1:
        final rows = small ? 2 : 5;
        final top = size.height * (0.12 + 0.3 * r.nextDouble());
        final gap = size.height * (small ? 0.3 : 0.11);
        final swell = short * (0.05 + 0.05 * r.nextDouble());
        final phase = r.nextDouble() * math.pi * 2;
        final span = size.width / (1.2 + r.nextDouble());
        for (var i = 0; i < rows; i++) {
          final wave = Path();
          for (var x = -4.0; x <= size.width + 4; x += 6) {
            final y = top +
                gap * i +
                math.sin(x / span * math.pi * 2 + phase + i * 0.5) * swell;
            x < 0 ? wave.moveTo(x, y) : wave.lineTo(x, y);
          }
          canvas.drawPath(wave, line);
        }
      default:
        final count = small ? 3 : 7;
        final lean = 0.18 + 0.2 * r.nextDouble();
        final left = size.width * (0.08 + 0.25 * r.nextDouble());
        final step = size.width * (small ? 0.2 : 0.085);
        final base = size.height * (0.3 + 0.35 * r.nextDouble());
        for (var i = 0; i < count; i++) {
          final len = size.height * (0.18 + 0.22 * r.nextDouble());
          final x = left + step * i;
          canvas.drawLine(Offset(x + len * lean, base - len / 2),
              Offset(x - len * lean, base + len / 2), line);
        }
    }

    // Grain.
    canvas.drawRect(
        rect,
        Paint()
          ..shader = ui.ImageShader(grainTile(), TileMode.repeated,
              TileMode.repeated, Matrix4.identity().storage));

    // The kind, quietly: centred on a small tile, tucked into the lower
    // right corner of a large one.
    if (glyph) {
      final tile = short < 100;
      final g = tile ? short * 0.44 : math.min(short * 0.34, 84.0);
      final at = tile
          ? Offset((size.width - g) / 2, (size.height - g) / 2)
          : Offset(size.width - g - short * 0.09, size.height - g - short * 0.09);
      canvas.translate(at.dx, at.dy);
      canvas.scale(g / 24);
      canvas.drawPath(
          kindPath(kind),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = tile ? 1.7 : 1.3
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = dark
                ? _c(hue, 0.35, 0.86, tile ? 0.9 : 0.7)
                : _c(hue, 0.45, 0.26, tile ? 0.8 : 0.55));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(CoverPainter old) =>
      old.seed != seed ||
      old.hue != hue ||
      old.dark != dark ||
      old.kind != kind ||
      old.glyph != glyph;
}

/// A card's picture, or its generated cover when it has none. The cover is
/// also what shows while a real picture loads, so nothing ever pops in from
/// grey. Fills the box it is given.
class Cover extends StatelessWidget {
  /// What the cover is made from: the item's id.
  final String id;
  final String kind;
  final String? topic;

  /// A stored picture, which wins over the generated cover.
  final String? assetId;

  /// The stored picture's width: 160, 320 or 1080.
  final int w;
  final double radius;
  final bool glyph;
  final BoxFit fit;
  final Alignment alignment;

  /// For large covers: the stored picture is shown whole, as a framed print
  /// on the generated cover, instead of being stretched to fill it. Stored
  /// pictures are small, and come in every shape.
  final bool framed;

  /// Room around a framed picture: more at the top when the cover runs up
  /// under the status bar.
  final EdgeInsets framePadding;
  const Cover({
    super.key,
    required this.id,
    required this.kind,
    this.topic,
    this.assetId,
    this.w = 160,
    this.radius = 14,
    this.glyph = true,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.topCenter,
    this.framed = false,
    this.framePadding = const EdgeInsets.all(16),
  });

  Cover.of(Item item,
      {super.key,
      this.w = 160,
      this.radius = 14,
      this.glyph = true,
      this.fit = BoxFit.cover,
      this.alignment = Alignment.topCenter,
      this.framed = false,
      this.framePadding = const EdgeInsets.all(16)})
      : id = item.id,
        kind = item.sourceType,
        topic = item.topic,
        assetId = item.thumbnailAssetId;

  static double hueOf(String id, String kind, String? topic) {
    final seed = stableHash(id);
    final base = topic == null || topic.isEmpty
        ? _kindHue(kind)
        : (stableHash(topic) % 360).toDouble();
    // Some spread inside a topic, so its cards are kin but not twins.
    return (base + (seed % 57) - 28) % 360;
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final art = RepaintBoundary(
      child: CustomPaint(
        painter: CoverPainter(
          seed: stableHash(id),
          hue: hueOf(id, kind, topic),
          dark: dark,
          kind: kind,
          glyph: glyph && !(framed && assetId != null),
        ),
        child: const SizedBox.expand(),
      ),
    );
    Widget image(File f, {bool fade = true}) {
      final picture = Image.file(
        f,
        fit: framed ? BoxFit.contain : fit,
        alignment: framed ? Alignment.center : alignment,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
        frameBuilder: (context, child, frame, sync) {
          final shown = !framed
              ? child
              : DecoratedBox(
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x331C1917),
                            blurRadius: 18,
                            offset: Offset(0, 8)),
                      ]),
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(12), child: child));
          return sync || !fade || Motion.reduced(context)
              ? shown
              : AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: Motion.base,
                  curve: Motion.enter,
                  child: shown);
        },
      );
      return framed
          ? Padding(padding: framePadding, child: Center(child: picture))
          : picture;
    }
    final asset = assetId;
    final stored = asset == null ? null : Cache.pictureIfStored(asset, w);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(fit: StackFit.expand, children: [
          art,
          if (stored != null)
            image(stored, fade: false)
          else if (asset != null)
            FutureBuilder<File?>(
              future: Cache.picture(asset, w),
              builder: (_, s) =>
                  s.data == null ? const SizedBox.shrink() : image(s.data!),
            ),
        ]),
      ),
    );
  }
}
