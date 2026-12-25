import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'tally.dart';
import 'theme.dart';

// The app's own face: the mark (five tally strokes on indigo), the wordmark
// beside it, and the first frame that takes over from Android's splash
// screen. The drawings live in assets/brand/ as SVG files.

/// The app mark: a rounded indigo square with the tally on it.
class AppMark extends StatelessWidget {
  final double size;
  const AppMark({super.key, this.size = 48});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SvgPicture.asset('assets/brand/mark.svg',
            width: size,
            height: size,
            // Before the file is read: the same shape, without the strokes.
            placeholderBuilder: (_) => Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                    color: Indigo.i600,
                    borderRadius: BorderRadius.circular(size * 0.23)))),
      );
}

/// The tally on its own, in one colour (the text colour unless given).
class BrandTally extends StatelessWidget {
  final double height;
  final Color? color;
  const BrandTally({super.key, this.height = 24, this.color});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SvgPicture.asset('assets/brand/tally.svg',
            height: height,
            width: height * 82 / 64,
            colorFilter: ColorFilter.mode(
                color ?? context.colors.onSurface, BlendMode.srcIn)),
      );
}

/// The mark with "Save for Later" beside it. [height] is the mark's.
class Wordmark extends StatelessWidget {
  final double height;
  final Color? color;
  const Wordmark({super.key, this.height = 28, this.color});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Save for Later',
        image: true,
        excludeSemantics: true,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          AppMark(size: height),
          SizedBox(width: height * 0.36),
          Flexible(
            child: Text('Save for Later',
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                // The name is part of the picture: it keeps its size.
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                    fontFamily: 'Schibsted Grotesk',
                    fontSize: height * 0.64,
                    height: 1.1,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -height * 0.02,
                    color: color ?? context.colors.onSurface)),
          ),
        ]),
      );
}

/// The first thing Flutter draws: the page colour with the tally in the
/// middle, exactly where Android's splash screen and window background had
/// it (res/drawable/splash_tally.xml, launch_mark.xml). It then fades away
/// over [child]. With motion reduced it is simply gone after one frame.
///
/// Put it in `MaterialApp.builder`, so it covers every page.
class SplashHandoff extends StatefulWidget {
  final Widget child;
  const SplashHandoff({super.key, required this.child});

  /// Android shows the splash icon's 108-unit canvas at 288 dp, and the
  /// tally's own 82 by 64 box is drawn at 0.7 of a unit per unit.
  static const _scale = 0.7 * 288 / 108;
  static const markSize =
      Size(82 * _scale, TallyPainter.boxHeight * _scale);

  @override
  State<SplashHandoff> createState() => _SplashHandoffState();
}

class _SplashHandoffState extends State<SplashHandoff> {
  // Up for the first frame, then fading, then out of the tree.
  bool _up = true;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (Motion.reduced(context)) {
        setState(() => _gone = true);
      } else {
        setState(() => _up = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_gone) return widget.child;
    // Android's splash follows the phone's theme, not the app's own setting.
    final dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return Stack(fit: StackFit.expand, children: [
      widget.child,
      IgnorePointer(
        child: ExcludeSemantics(
          child: AnimatedOpacity(
            opacity: _up ? 1 : 0,
            duration: Motion.base,
            curve: Motion.exit,
            onEnd: () {
              if (mounted) setState(() => _gone = true);
            },
            child: ColoredBox(
              color: dark ? Stone.s950 : Stone.s50,
              child: Center(
                child: CustomPaint(
                  size: SplashHandoff.markSize,
                  painter: TallyPainter(
                    total: 5,
                    done: 5,
                    ink: dark ? Indigo.i400 : Indigo.i600,
                    idle: dark ? Stone.s700 : Stone.s300,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
