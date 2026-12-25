import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'tally.dart';
import 'theme.dart';

/// Pull to refresh, with the tally as its sign: the strokes ink in as the
/// list is pulled, the fifth crosses them at the point where letting go will
/// refresh, and they keep drawing themselves until the answer is in.
///
/// Wrap any vertical scrollable. When and whether to refresh is decided by
/// Material's own [RefreshIndicator]; only what is shown is different.
class TallyRefresh extends StatefulWidget {
  final Future<void> Function() onRefresh;
  final Widget child;
  const TallyRefresh({super.key, required this.onRefresh, required this.child});

  @override
  State<TallyRefresh> createState() => _TallyRefreshState();
}

class _TallyRefreshState extends State<TallyRefresh> {
  /// How far the pull has come towards the point of no return, 0 to 1.
  final _pull = ValueNotifier<double>(0);
  final _status = ValueNotifier<RefreshIndicatorStatus?>(null);
  bool _tracking = false;
  double _dragged = 0;

  @override
  void dispose() {
    _pull.dispose();
    _status.dispose();
    super.dispose();
  }

  void _statusChanged(RefreshIndicatorStatus? s) {
    if (s == RefreshIndicatorStatus.armed &&
        _status.value == RefreshIndicatorStatus.drag) {
      HapticFeedback.lightImpact();
    }
    _status.value = s;
  }

  /// The same sums as RefreshIndicator does: a pull is armed once it has
  /// come a sixth of the list's height.
  bool _scrolled(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) {
      _tracking = n.dragDetails != null && n.metrics.extentBefore == 0;
      _dragged = 0;
      if (_tracking) _pull.value = 0;
    } else if (_tracking && n is ScrollUpdateNotification) {
      _dragged -= n.scrollDelta ?? 0;
    } else if (_tracking && n is OverscrollNotification) {
      _dragged -= n.overscroll;
    } else if (n is ScrollEndNotification) {
      _tracking = false;
      return false;
    } else {
      return false;
    }
    if (_tracking && n.metrics.viewportDimension > 0) {
      _pull.value = (_dragged / (n.metrics.viewportDimension / 6)).clamp(0.0, 1.0);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      RefreshIndicator.noSpinner(
        onRefresh: widget.onRefresh,
        onStatusChange: _statusChanged,
        child: NotificationListener<ScrollNotification>(
            onNotification: _scrolled, child: widget.child),
      ),
      Positioned(
        top: MediaQuery.paddingOf(context).top + 8,
        left: 0,
        right: 0,
        child: IgnorePointer(
          child: Center(
            child: ListenableBuilder(
              listenable: Listenable.merge([_pull, _status]),
              builder: (context, _) => _Pill(pull: _pull.value, status: _status.value),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _Pill extends StatelessWidget {
  final double pull;
  final RefreshIndicatorStatus? status;
  const _Pill({required this.pull, required this.status});

  @override
  Widget build(BuildContext context) {
    final still = Motion.reduced(context);
    final busy = status == RefreshIndicatorStatus.snap ||
        status == RefreshIndicatorStatus.refresh;
    final pulling = status == RefreshIndicatorStatus.drag ||
        status == RefreshIndicatorStatus.armed;
    final armed = status == RefreshIndicatorStatus.armed;
    // The answer is in: the whole tally, inked, while the pill fades.
    final over = status == RefreshIndicatorStatus.done;

    // How much of the pill shows. With motion reduced it is simply there
    // once letting go would refresh, and gone when the refresh is over.
    final shown = busy
        ? 1.0
        : !pulling
            ? 0.0
            : still
                ? (armed ? 1.0 : 0.0)
                : (pull * 2.5).clamp(0.0, 1.0);
    // Five strokes over the length of the pull; the fifth is the cross.
    final strokes = armed || over || still ? 5.0 : pull * 5;
    final done = strokes.ceil().clamp(1, 5);

    const height = 20.0;
    final mark = busy
        ? const InkLoader(size: height)
        : SizedBox(
            height: height,
            width: height * TallyPainter.boxWidth(5) / TallyPainter.boxHeight,
            child: CustomPaint(
              painter: TallyPainter(
                total: 5,
                done: done,
                progress: (strokes - (done - 1)).clamp(0.0, 1.0),
                ink: context.colors.primary,
                idle: context.sfl.tallyIdle,
              ),
            ),
          );

    return AnimatedOpacity(
      opacity: shown,
      // Follows the finger while pulling; fades by itself afterwards.
      duration: pulling && !still ? Duration.zero : Motion.of(context, Motion.base),
      curve: Motion.exit,
      child: Transform.translate(
        offset: Offset(0, still ? 0 : -16 * (1 - shown)),
        child: Semantics(
          label: busy ? 'Refreshing' : 'Refresh',
          liveRegion: busy,
          container: true,
          excludeSemantics: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: context.sfl.card,
              borderRadius: BorderRadius.circular(99),
              boxShadow: context.sfl.lift,
            ),
            child: mark,
          ),
        ),
      ),
    );
  }
}
