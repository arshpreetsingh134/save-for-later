import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'events.dart';
import 'hub.dart';
import 'models.dart';
import 'theme.dart';
import 'words.dart';

/// Messages are shown by the app's one messenger, so they survive moving
/// from a card back to a list.
final messengerKey = GlobalKey<ScaffoldMessengerState>();

void say(String text,
        {String? action,
        VoidCallback? onAction,
        String? more,
        VoidCallback? onMore}) =>
    _say(text, action: action, onAction: onAction, more: more, onMore: onMore);

void _say(String text,
    {String? action, VoidCallback? onAction, String? more, VoidCallback? onMore}) {
  final messenger = messengerKey.currentState;
  final ctx = messengerKey.currentContext;
  if (messenger == null || ctx == null) return;
  final persist = MediaQuery.accessibleNavigationOf(ctx);
  messenger.clearSnackBars();
  if (more == null) {
    // The same message as showMessage in parts.dart, on the app's messenger.
    messenger.showSnackBar(SnackBar(
      content: Text(text),
      duration: const Duration(seconds: 6),
      persist: persist,
      action: action == null
          ? null
          : SnackBarAction(label: action, onPressed: onAction ?? () {}),
    ));
    return;
  }
  // Two ways on from here, which the bar's own single action cannot hold.
  final style = TextButton.styleFrom(
      foregroundColor: Theme.of(ctx).snackBarTheme.actionTextColor,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 10));
  Widget button(String label, VoidCallback? onTap) => TextButton(
      style: style,
      onPressed: () {
        messenger.hideCurrentSnackBar();
        onTap?.call();
      },
      child: Text(label));
  messenger.showSnackBar(SnackBar(
    duration: const Duration(seconds: 6),
    persist: persist,
    padding: const EdgeInsetsDirectional.only(start: 16, end: 6),
    content: Row(children: [
      Expanded(child: Text(text)),
      if (action != null) button(action, onAction),
      button(more, onMore),
    ]),
  ));
}

enum Deal { done, later, archive, unread, unarchive, bringBack }

/// Somewhere to say what just happened, with one way back and, for Later,
/// a second way on. [say] is one.
typedef Tell = void Function(String text,
    {String? action, VoidCallback? onAction, String? more, VoidCallback? onMore});

/// What puts a card back exactly as it was.
Map<String, dynamic> _restore(Item was) => {
      'read': was.isRead,
      'archived': was.isArchived,
      if (was.restingUntil != null)
        'snooze_until': dayString(was.restingUntil!)
      else
        'snooze_days': 0,
    };

/// Done, Later, Archive and their opposites. Changes the screen at once,
/// names the card in a message, and offers Undo (and Change, for Later).
///
/// [tell] takes the message when a screen has a place of its own for it;
/// otherwise it goes to the message at the bottom.
Future<void> deal(Item item, Deal what,
    {DateTime? until, String origin = 'card', Tell? tell}) async {
  final say = tell ?? _say;
  final now = DateTime.now();
  final title = item.short;
  final undo = _restore(item);
  final why = {'why': ?item.why};
  void takeBack() {
    Hub.i.change(Hub.i.overlay(item), undo);
    Events.log('undo', itemId: item.id, origin: origin, extra: why);
  }

  void offerUndo(String text) => say(text, action: 'Undo', onAction: takeBack);
  final action = switch (what) {
    Deal.done => 'done',
    Deal.later => 'later',
    Deal.archive => 'archive',
    _ => null,
  };
  if (action != null) {
    final days = what == Deal.later
        ? daysBetween(now, until ?? DateTime(now.year, now.month, now.day + 7))
        : null;
    Events.log(action,
        itemId: item.id, origin: origin, extra: {...why, 'days': ?days});
  }

  switch (what) {
    case Deal.done:
      HapticFeedback.lightImpact();
      await Hub.i.change(item, {'read': true});
      offerUndo('$title: done');
    case Deal.archive:
      await Hub.i.change(item, {'archived': true});
      offerUndo('$title: archived');
    case Deal.unread:
      await Hub.i.change(item, {'read': false});
      offerUndo('$title: unread again');
    case Deal.unarchive:
      await Hub.i.change(item, {'archived': false});
      offerUndo('$title: back in Library');
    case Deal.bringBack:
      await Hub.i.change(item, {'snooze_days': 0});
      offerUndo('$title: back in Library');
    case Deal.later:
      final day = until ?? DateTime(now.year, now.month, now.day + 7);
      await Hub.i.change(item, {'snooze_until': dayString(day)});
      // The date first: with two buttons beside it, the end of the line is cut.
      say('Back ${dayAndDate(day, now)} · $title',
          action: 'Undo', onAction: takeBack, more: 'Change', onMore: () {
        final ctx = messengerKey.currentContext;
        if (ctx != null) showLaterSheet(ctx, item, chosen: day, restore: undo);
      });
  }
}

/// "When should it come back?" Always in date order, always with real dates.
Future<void> showLaterSheet(BuildContext context, Item item,
    {required DateTime chosen, Map<String, dynamic>? restore}) async {
  final now = DateTime.now();
  final options = laterOptions(now);
  final nav = navigatorKey.currentContext ?? context;
  await showModalBottomSheet<void>(
    context: nav,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) {
      final t = c.text;
      final cs = c.colors;
      Widget row(String label, String? date, VoidCallback onTap,
              {bool on = false, IconData? icon}) =>
          Material(
            color: on ? cs.primaryContainer : Colors.transparent,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(children: [
                    if (icon != null) ...[
                      Icon(icon, size: 22, color: cs.onSurfaceVariant),
                      const SizedBox(width: 14),
                    ],
                    Expanded(
                        child: Text(label,
                            style: t.bodyLarge?.copyWith(
                                color: on ? cs.onPrimaryContainer : null,
                                fontWeight: on ? FontWeight.w600 : null))),
                    if (date != null)
                      Text(date,
                          style: t.bodyMedium?.copyWith(
                              color: on
                                  ? cs.onPrimaryContainer
                                  : cs.onSurfaceVariant)),
                    if (on) ...[
                      const SizedBox(width: 10),
                      Icon(Icons.check, size: 20, color: cs.onPrimaryContainer),
                    ],
                  ]),
                ),
              ),
            ),
          );
      void pick(DateTime d) {
        Navigator.pop(c);
        deal(Hub.i.overlay(item), Deal.later, until: d);
      }

      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 2),
                  child: Semantics(
                      header: true,
                      child: Text('When should it come back?', style: t.titleLarge)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
                  child: Text(item.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                ),
                for (final o in options)
                  row(o.label, shortDate(o.date), () => pick(o.date),
                      on: dayOf(o.date) == dayOf(chosen)),
                row('Pick a date', null, () async {
                  final d = await showDatePicker(
                    context: c,
                    initialDate: chosen,
                    firstDate: DateTime(now.year, now.month, now.day + 1),
                    lastDate: DateTime(now.year + 1, now.month, now.day),
                  );
                  if (d != null) pick(d);
                }),
                const Divider(),
                if (restore != null)
                  row('Keep it in today’s five', null, () {
                    Navigator.pop(c);
                    Hub.i.change(Hub.i.overlay(item), restore);
                  }, icon: Icons.undo),
                const SizedBox(height: 8),
              ]),
        ),
      );
    },
  );
}

/// The app's one navigator, for opening pages from outside a screen.
final navigatorKey = GlobalKey<NavigatorState>();
