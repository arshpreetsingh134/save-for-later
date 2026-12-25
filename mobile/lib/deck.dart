import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'actions.dart';
import 'cover.dart';
import 'models.dart';
import 'motion.dart';
import 'theme.dart';
import 'widgets.dart';
import 'words.dart';

/// Today's cards as a small stack. The top one can be read (tap, or a quick
/// swipe up), put off (drag left) or marked done (drag right); the next ones
/// wait behind it and come forward on a spring. Every gesture has a button
/// below the deck that does the same thing through [DeckState.send].
class Deck extends StatefulWidget {
  /// The cards still to deal with, the next one first.
  final List<Item> items;

  /// Open the card. [from] is the place on screen it should grow out of.
  final void Function(Item item, BuildContext from) onRead;
  final void Function(Item item, Deal what) onDeal;

  /// "2 of 5", for TalkBack.
  final String place;
  const Deck({
    super.key,
    required this.items,
    required this.onRead,
    required this.onDeal,
    required this.place,
  });

  @override
  State<Deck> createState() => DeckState();
}

class DeckState extends State<Deck> with TickerProviderStateMixin {
  /// How far the top card has been dragged sideways, in pixels.
  late final _drag = AnimationController.unbounded(vsync: this);

  /// Added to every card's depth. Set when the cards change, so each starts
  /// where it was, and then sprung back to nothing.
  late final _shift = AnimationController.unbounded(vsync: this);

  /// The top card leaving without a direction (Archive): 0 to 1.
  late final _away = AnimationController(vsync: this, duration: Motion.base);

  final _slot = GlobalKey();
  double _width = 360;
  bool _busy = false;
  bool _armed = false;
  Offset? _down;
  DateTime? _downAt;

  bool get _still => Motion.reduced(context);
  double get _threshold => _width * 0.28;

  @override
  void didUpdateWidget(Deck oldWidget) {
    super.didUpdateWidget(oldWidget);
    final was = oldWidget.items.map((i) => i.id).toList();
    final now = widget.items.map((i) => i.id).toList();
    if (now.isEmpty || (was.isNotEmpty && was.first == now.first)) return;
    // Where the new top card was a moment ago: behind (and how far the old
    // one had already left), or nowhere, in which case it drops in from above.
    final k = was.indexOf(now.first);
    final gone = math.max(
        (_drag.value.abs() / (_width * 0.8)).clamp(0.0, 1.0), _away.value);
    final from = k < 0 ? -1.0 : k - gone;
    _drag.stop();
    _drag.value = 0;
    _away.value = 0;
    _busy = false;
    _armed = false;
    if (_still || from == 0) {
      _shift.value = 0;
    } else {
      _shift.value = from;
      _shift.animateWith(SpringSimulation(Motion.soft, from, 0, 0));
    }
  }

  @override
  void dispose() {
    _drag.dispose();
    _shift.dispose();
    _away.dispose();
    super.dispose();
  }

  /// Done, Later or Archive for the top card, with the same motion a drag
  /// would have given it. This is what the buttons call.
  Future<void> send(Deal what) async {
    if (_busy || widget.items.isEmpty) return;
    final item = widget.items.first;
    _busy = true;
    if (!_still) {
      if (what == Deal.archive) {
        await _away.animateTo(1, curve: Motion.exit);
      } else {
        await _drag.animateTo((what == Deal.done ? 1 : -1) * _width * 1.3,
            duration: const Duration(milliseconds: 260), curve: Motion.exit);
      }
    }
    if (!mounted) return;
    widget.onDeal(item, what);
    // If nothing came of it, don't leave the deck without its top card.
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted && _busy) {
        _busy = false;
        _away.value = 0;
        _settle(0);
      }
    });
  }

  void _settle(double velocity) => _still
      ? _drag.value = 0
      : _drag.animateWith(
          SpringSimulation(Motion.settle, _drag.value, 0, velocity));

  void _dragUpdate(DragUpdateDetails d) {
    if (_busy) return;
    _drag.value += d.delta.dx;
    final armed = _drag.value.abs() > _threshold;
    if (armed != _armed) {
      _armed = armed;
      HapticFeedback.selectionClick();
    }
  }

  void _dragEnd(DragEndDetails d) {
    if (_busy) return;
    final v = d.primaryVelocity ?? 0;
    final x = _drag.value;
    final go = x.abs() > _threshold || (v.abs() > 900 && v.sign == x.sign);
    if (go) {
      send(x > 0 ? Deal.done : Deal.later);
    } else {
      _armed = false;
      _settle(v);
    }
  }

  void _read() {
    if (_busy || widget.items.isEmpty) return;
    widget.onRead(widget.items.first, _slot.currentContext ?? context);
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items.take(4).toList();
    final c = context.colors;
    final now = DateTime.now();
    final back =
        'Back ${dayAndDate(DateTime(now.year, now.month, now.day + 7), now)}';
    final faces = [
      for (final i in items)
        RepaintBoundary(
          key: ValueKey(i.id),
          child: DecoratedBox(
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Corners.card),
                boxShadow: context.sfl.shadow),
            child: ClipRRect(
                borderRadius: BorderRadius.circular(Corners.card),
                child: ColoredBox(
                    color: context.sfl.card, child: CardFace(item: i))),
          ),
        ),
    ];

    return LayoutBuilder(builder: (context, box) {
      _width = box.maxWidth;
      const peek = 22.0;
      final h = math.max(0.0, box.maxHeight - peek);
      return AnimatedBuilder(
        animation: Listenable.merge([_drag, _shift, _away]),
        builder: (context, _) {
          final dx = _drag.value;
          final gone =
              math.max((dx.abs() / (_width * 0.8)).clamp(0.0, 1.0), _away.value);
          final pull = (dx.abs() / _threshold).clamp(0.0, 1.0);
          final stack = <Widget>[
            Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: h,
                child: SizedBox(key: _slot)),
          ];
          for (var i = items.length - 1; i >= 0; i--) {
            final top = i == 0;
            final d = i + _shift.value - (top ? 0 : gone);
            if (d > 2.6) continue;
            final behind = math.max(0.0, d);
            Widget card = faces[i];
            if (top) card = _top(card, items[i], dx, pull, back, c);
            final m = Matrix4.identity();
            var opacity = 1.0;
            if (d < 0) {
              m.translateByDouble(0, d * 56, 0, 1);
              opacity = (1 + d).clamp(0.0, 1.0);
            } else {
              m.translateByDouble(0, behind * 11, 0, 1);
              opacity = (2.6 - d).clamp(0.0, 1.0);
            }
            if (top) {
              m.translateByDouble(dx, dx.abs() * 0.04 + _away.value * 28, 0, 1);
              opacity *= 1 - _away.value;
            }
            final scale =
                (1 - 0.05 * behind) * (top ? 1 - 0.06 * _away.value : 1);
            stack.add(Positioned(
              key: ValueKey('pos${items[i].id}'),
              left: 0,
              right: 0,
              top: 0,
              height: h,
              child: Opacity(
                opacity: opacity,
                child: Transform(
                  transform: m,
                  child: Transform.rotate(
                    angle: top ? dx / _width * 0.14 : 0,
                    child: Transform.scale(
                      scale: scale,
                      alignment: Alignment.bottomCenter,
                      child: top
                          ? card
                          : ExcludeSemantics(child: IgnorePointer(child: card)),
                    ),
                  ),
                ),
              ),
            ));
          }
          return Stack(clipBehavior: Clip.none, children: stack);
        },
      );
    });
  }

  /// The top card: what takes the gestures, and the stamp that says what
  /// letting go will do.
  Widget _top(Widget card, Item item, double dx, double pull, String back,
      ColorScheme c) {
    final done = dx > 0;
    final stamp = pull <= 0
        ? null
        : Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(Corners.card),
                    color: (done ? c.primary : c.onSurface)
                        .withValues(alpha: 0.10 * pull)),
                child: Align(
                  alignment: done ? Alignment.topLeft : Alignment.topRight,
                  child: Opacity(
                    opacity: pull,
                    child: Container(
                      margin: const EdgeInsets.all(16),
                      padding: const EdgeInsets.fromLTRB(12, 8, 14, 8),
                      decoration: BoxDecoration(
                          color: done ? c.primary : c.inverseSurface,
                          borderRadius: BorderRadius.circular(99)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(done ? Icons.check_rounded : Icons.schedule_rounded,
                            size: 18,
                            color: done ? c.onPrimary : c.onInverseSurface),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(done ? 'Done' : 'Later · $back',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.labelLarge?.tnum.copyWith(
                                  color:
                                      done ? c.onPrimary : c.onInverseSurface)),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          );
    return Semantics(
      container: true,
      button: true,
      label: 'Card ${widget.place}',
      hint: 'Opens the card',
      onTap: _read,
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Done'): () => send(Deal.done),
        const CustomSemanticsAction(label: 'Later'): () => send(Deal.later),
        const CustomSemanticsAction(label: 'Archive'): () => send(Deal.archive),
      },
      child: Listener(
        onPointerDown: (e) {
          _down = e.position;
          _downAt = DateTime.now();
        },
        onPointerUp: (e) {
          // A quick flick upwards opens the card, like lifting it off the pile.
          final from = _down, at = _downAt;
          _down = null;
          if (from == null || at == null || _drag.value.abs() > 8) return;
          final move = e.position - from;
          final quick = DateTime.now().difference(at).inMilliseconds < 450;
          if (quick && move.dy < -64 && move.dy.abs() > move.dx.abs() * 1.6) {
            _read();
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _read,
          onHorizontalDragStart: (_) {
            if (!_busy) _drag.stop();
          },
          onHorizontalDragUpdate: _dragUpdate,
          onHorizontalDragEnd: _dragEnd,
          onHorizontalDragCancel: () {
            if (!_busy) _settle(0);
          },
          child: Stack(fit: StackFit.expand, children: [card, ?stamp]),
        ),
      ),
    );
  }
}

/// What a card shows on Today: its cover, what it is and how long it takes,
/// its title, and as much of the gist as there is room for.
class CardFace extends StatelessWidget {
  final Item item;
  const CardFace({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    final c = context.colors;
    final i = item;
    final scaler = MediaQuery.textScalerOf(context);
    final gist = i.card?.gist ?? '';
    final incomplete = i.card?.lowConfidence == true;
    final titleStyle = t.headlineSmall!;
    final gistStyle = t.bodyLarge!.copyWith(color: c.onSurfaceVariant);

    return LayoutBuilder(builder: (context, box) {
      const side = 22.0;
      final title = TextPainter(
        text: TextSpan(text: i.displayTitle, style: titleStyle),
        maxLines: 3,
        textScaler: scaler,
        textDirection: Directionality.of(context),
      )..layout(maxWidth: math.max(0, box.maxWidth - side * 2));
      final titleH = title.height;
      title.dispose();
      final line = scaler.scale(16) * 25 / 16;
      final kindH = math.max(18.0, scaler.scale(13) * 18 / 13) +
          (incomplete ? 30 : 0);
      // Above the kind line, between the three, and under the gist.
      final fixed = 18 + 8 + (gist.isEmpty ? 0 : 8) + 22 + kindH + titleH;
      final room = box.maxHeight - fixed;

      // The cover takes what the words leave: most of the card when the
      // gist is short, and none of it when the text is large and the card
      // is small.
      double gistHeight(int lines) {
        if (gist.isEmpty || lines <= 0) return 0;
        final p = TextPainter(
          text: TextSpan(text: gist, style: gistStyle),
          maxLines: lines,
          textScaler: scaler,
          textDirection: Directionality.of(context),
        )..layout(maxWidth: math.max(0, box.maxWidth - side * 2));
        final h = p.height;
        p.dispose();
        return h;
      }

      var lines = gist.isEmpty ? 0 : 5;
      var cover = room - gistHeight(lines);
      while (cover < 112 && lines > 3) {
        lines--;
        cover = room - gistHeight(lines);
      }
      if (cover < 112) {
        cover = 0;
        if (gist.isNotEmpty) lines = (room / line).floor().clamp(0, 9);
      } else {
        cover = math.min(cover, box.maxHeight * 0.72);
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (cover > 0)
          SizedBox(
              height: cover,
              child: Cover.of(i, w: 320, radius: 0, framed: true)),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(side, 18, side, 0),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KindLine(i.sourceType, kindText(i, date: 'today')),
                  if (incomplete) ...[
                    const SizedBox(height: 6),
                    const YellowTag('May be incomplete'),
                  ],
                  const SizedBox(height: 8),
                  Text(i.displayTitle,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle),
                  if (gist.isNotEmpty && lines > 0) ...[
                    const SizedBox(height: 8),
                    Text(gist,
                        maxLines: lines,
                        overflow: TextOverflow.ellipsis,
                        style: gistStyle),
                  ],
                ]),
          ),
        ),
      ]);
    });
  }
}
