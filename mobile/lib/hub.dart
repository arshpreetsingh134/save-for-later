import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'background.dart';
import 'cache.dart';
import 'events.dart';
import 'models.dart';
import 'queue.dart';
import 'settings.dart';

/// What every screen shares: today's five, what needs the person, and
/// whether the server is answering. Screens show the stored copy first and
/// update in place when the server answers.
class Hub extends ChangeNotifier {
  Hub._();
  static final Hub i = Hub._();

  TodayBatch? batch;

  /// True once the stored copy or the server has been read.
  bool loaded = false;

  /// True only after a request has failed, never while one is running.
  bool offline = false;
  bool wrongToken = false;

  /// Items that aren't cards yet and could use help, newest first.
  List<Item> waiting = [];

  /// Items being made right now, for the first day.
  List<Item> making = [];

  /// Whether anything at all has been saved. Null until known.
  bool? libraryEmpty;

  int saves = 0;
  int changes = 0;

  /// Goes up whenever a card changes, so lists know to repaint.
  int version = 0;

  Map<String, Map<String, dynamic>> _patches = {};
  final Map<String, Item> _latest = {};

  /// Cards asked for with "One more" after today's batch was finished. They
  /// sit after the batch and are never counted on the tally.
  List<Item> extras = [];

  /// Whether there is another unread card to offer. Null until looked for.
  bool? moreToRead;

  List<Item> get today => batch?.items ?? const [];

  /// Today's batch and then the extras: everything Today can show.
  List<Item> get todayAll => [...today, ...extras];
  int get needsYou => waiting.where((w) => w.needsYou).length;

  /// The newest known copy of [item], with changes that are still waiting
  /// to be sent laid over it.
  Item overlay(Item item) {
    final newer = _latest[item.id];
    var out = newer != null && !identical(newer, item)
        ? (item.hasDetails && !newer.hasDetails
            ? newer.withDetailsFrom(item)
            : newer)
        : item;
    final p = _patches[item.id];
    if (p != null) out = out.withPatch(p);
    return out;
  }

  Future<void> start() async {
    batch ??= await Cache.today();
    waiting = await Cache.waiting();
    final today = dayString(DateTime.now());
    if (batch != null && batch!.date != today) batch = null;
    extras = batch == null ? [] : await Cache.extras(today);
    _patches = await ShareQueue.patches();
    if (batch != null) {
      loaded = true;
      _applyPatches();
    }
    notifyListeners();
    await refresh();
  }

  void _applyPatches() {
    final b = batch;
    if (b == null) return;
    batch = TodayBatch(b.date, [for (final i in b.items) overlay(i)],
        b.nextReturn, b.nextReturnCount);
    extras = [for (final i in extras) overlay(i)];
  }

  /// Unread cards that aren't on Today yet, newest first.
  Future<List<Item>> _others() async {
    final have = todayAll.map((i) => i.id).toSet();
    bool fits(Item i) =>
        i.isReady && i.card != null && !i.isDealtWith && !have.contains(i.id);
    try {
      return (await Api().listItems(state: 'unread', limit: 20))
          .items
          .where(fits)
          .toList();
    } catch (_) {
      return (await Cache.cards()).map(overlay).where(fits).toList();
    }
  }

  /// Look whether "One more" has anything to give.
  Future<void> lookForMore() async {
    final more = (await _others()).isNotEmpty;
    if (more != moreToRead) {
      moreToRead = more;
      notifyListeners();
    }
  }

  /// Put one more unread card on Today. False when there is none.
  Future<bool> oneMore() async {
    final others = await _others();
    if (others.isEmpty) {
      moreToRead = false;
      notifyListeners();
      return false;
    }
    var item = others.first;
    try {
      item = item.withDetailsFrom(await Api().getItem(item.id));
    } catch (_) {}
    item = Item.fromJson({...item.raw, 'why': 'more'});
    extras = [...extras, item];
    moreToRead = others.length > 1;
    version++;
    notifyListeners();
    final date = batch?.date ?? dayString(DateTime.now());
    unawaited(Cache.setExtras(date, extras));
    unawaited(Cache.warm([item]));
    return true;
  }

  bool _refreshing = false;

  /// Send what is waiting, then ask the server for today's five and for
  /// what needs the person.
  Future<void> refresh() async {
    if (_refreshing || !Settings.isConfigured) return;
    _refreshing = true;
    try {
      try {
        await ShareQueue.flush();
      } catch (_) {}
      unawaited(Events.send());
      await _counts();
      final api = Api();
      try {
        var b = await api.today();
        b = TodayBatch(b.date, _inTurns(b.items), b.nextReturn, b.nextReturnCount);
        // The list sends no text. Fetch each card in full, so today's five
        // open with everything even when the server is asleep.
        final full = <Item>[];
        for (final i in b.items) {
          final had = batch?.items.where((x) => x.id == i.id && x.hasDetails);
          if (had != null && had.isNotEmpty) {
            full.add(i.withDetailsFrom(had.first));
          } else {
            try {
              full.add(i.withDetailsFrom(await api.getItem(i.id)));
            } catch (_) {
              full.add(i);
            }
          }
        }
        _latest.removeWhere((id, _) => full.any((f) => f.id == id));
        if (batch != null && batch!.date != b.date) extras = [];
        batch = TodayBatch(b.date, full, b.nextReturn, b.nextReturnCount);
        // The extras, as the server has them now.
        final fresh = <Item>[];
        for (final e in extras) {
          if (full.any((f) => f.id == e.id)) continue;
          try {
            final now = await api.getItem(e.id);
            _latest.remove(e.id);
            fresh.add(Item.fromJson({...now.raw, 'why': 'more'}));
          } catch (err) {
            if (statusOf(err) != 404) fresh.add(e);
          }
        }
        extras = fresh;
        _applyPatches();
        offline = false;
        wrongToken = false;
        loaded = true;
        await Cache.setToday(batch!);
        unawaited(Cache.warm(batch!.items));
        await _waiting(api);
        if (batch!.items.isEmpty) {
          final page = await api.listItems(state: 'any', limit: 10);
          libraryEmpty = page.items.isEmpty;
          making = page.items.where((i) => i.isPending).toList();
        } else {
          libraryEmpty = false;
          making = [];
        }
        unawaited(Notifier.plan(batch!));
      } catch (e) {
        wrongToken = isWrongToken(e);
        offline = true;
        loaded = loaded || batch != null;
      }
    } finally {
      _refreshing = false;
      notifyListeners();
    }
  }

  /// With a server that doesn't order the batch: new and old take turns.
  List<Item> _inTurns(List<Item> items) {
    if (items.any((i) => i.why != null)) return items;
    final cut = DateTime.now().subtract(const Duration(days: 14));
    final fresh = items.where((i) => i.savedAt == null || i.savedAt!.isAfter(cut)).toList()
      ..sort((a, b) => (b.savedAt ?? DateTime(0)).compareTo(a.savedAt ?? DateTime(0)));
    final old = items.where((i) => !fresh.contains(i)).toList();
    final out = <Item>[];
    while (fresh.isNotEmpty || old.isNotEmpty) {
      if (fresh.isNotEmpty) out.add(fresh.removeAt(0));
      if (old.isNotEmpty) out.add(old.removeAt(0));
    }
    return out;
  }

  Future<void> _waiting(Api api) async {
    List<Item> list;
    try {
      list = (await api.listItems(state: 'needs_you', limit: 50)).items;
      // An older server ignores `state` and sends everything.
      if (list.any((i) => i.isReady)) throw StateError('older server');
    } catch (_) {
      final capture =
          (await api.listItems(state: 'needs_capture', limit: 50)).items;
      final failed = (await api.listItems(state: 'all', limit: 30))
          .items
          .where((i) => i.isFailed);
      list = [...capture, ...failed];
    }
    list = list.where((i) => i.needsCapture || i.isFailed).toList()
      ..sort((a, b) => (b.savedAt ?? DateTime(0)).compareTo(a.savedAt ?? DateTime(0)));
    waiting = list;
    await Cache.setWaiting(list);
  }

  Future<void> _counts() async {
    saves = await ShareQueue.pendingCount();
    _patches = await ShareQueue.patches();
    changes = _patches.length;
  }

  /// Change a card: written to the queue, shown at once, then sent.
  Future<void> change(Item item, Map<String, dynamic> body) async {
    await ShareQueue.enqueuePatch(item.id, body);
    _patches = await ShareQueue.patches();
    changes = _patches.length;
    // Remember it as it now is, so a later repaint can't bring the old
    // state back once the change has been sent.
    _latest[item.id] = item.withPatch(body);
    _applyPatches();
    version++;
    notifyListeners();
    if (batch != null) {
      unawaited(Cache.setToday(batch!));
      unawaited(Notifier.plan(batch!));
      if (extras.isNotEmpty) unawaited(Cache.setExtras(batch!.date, extras));
    }
    unawaited(_sendSoon());
  }

  Future<void> _sendSoon() async {
    try {
      await ShareQueue.flush();
    } catch (_) {}
    final before = changes;
    await _counts();
    if (changes > 0) offline = true;
    if (changes != before) notifyListeners();
  }

  /// A newer copy of a card arrived (after a fetch, a topic edit, and so on).
  void learn(Item item) {
    _latest[item.id] = item;
    final b = batch;
    if (b != null && b.items.any((i) => i.id == item.id)) {
      batch = TodayBatch(
          b.date,
          [
            for (final i in b.items)
              i.id == item.id
                  ? (item.hasDetails ? item : item.withDetailsFrom(i))
                  : i
          ],
          b.nextReturn,
          b.nextReturnCount);
      _applyPatches();
    }
    if (extras.any((i) => i.id == item.id)) {
      extras = [
        for (final i in extras)
          i.id == item.id
              ? Item.fromJson({
                  ...(item.hasDetails ? item : item.withDetailsFrom(i)).raw,
                  'why': 'more'
                })
              : i
      ];
      _applyPatches();
    }
    version++;
    notifyListeners();
  }

  void forget(String id) {
    _latest.remove(id);
    extras = extras.where((i) => i.id != id).toList();
    waiting = waiting.where((w) => w.id != id).toList();
    version++;
    notifyListeners();
  }
}
