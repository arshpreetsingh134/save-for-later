import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';

import 'cache.dart';
import 'events.dart';
import 'hub.dart';
import 'models.dart';
import 'queue.dart';
import 'settings.dart';
import 'words.dart';

const _periodicTask = 'sfl.periodic';
const _flushTask = 'sfl.flush';

/// Entry point for WorkManager. Runs in its own isolate with no UI.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    await Settings.load();
    if (!Settings.isConfigured) return true;
    try {
      await ShareQueue.flush();
    } catch (_) {}
    try {
      await _fetchAhead();
    } catch (_) {}
    // A flush task that leaves saves behind is retried with backoff.
    if (task == _flushTask) return await ShareQueue.pendingCount() == 0;
    return true;
  });
}

/// From 5 am (or just after midnight for an early reminder), fetch today's
/// five with their text and pictures, then put the notification on the
/// phone's own clock. If the server doesn't answer, the next run tries again.
Future<void> _fetchAhead() async {
  final now = DateTime.now();
  final early = Settings.digestHour * 60 + Settings.digestMinute < 330;
  if (!early && now.hour < 5) return;
  final today = dayString(now);
  final stored = await Cache.today();
  if (stored != null && stored.date == today && Settings.note('digest_planned') == today) {
    return;
  }
  await Notifier.init();
  await Hub.i.start(); // fetches, stores, warms pictures and plans
}

class Background {
  static Future<void> register() async {
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerPeriodicTask(
      _periodicTask,
      _periodicTask,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  }

  /// Send the queue once there is a network, even if the app is closed.
  /// The share screen delays it by 3 seconds, so that Undo gets there first.
  static Future<void> scheduleFlush({Duration? delay}) async {
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerOneOffTask(
      _flushTask,
      _flushTask,
      initialDelay: delay,
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingWorkPolicy.replace,
      backoffPolicy: BackoffPolicy.exponential,
      backoffPolicyDelay: const Duration(minutes: 1),
    );
  }
}

/// "Show tonight": runs without the app open.
@pragma('vm:entry-point')
Future<void> notificationBackground(NotificationResponse r) async {
  if (r.actionId != 'tonight') return;
  WidgetsFlutterBinding.ensureInitialized();
  await Settings.load();
  await Settings.setNote('digest_tonight', dayString(DateTime.now()));
  await Settings.setNote('digest_planned', null);
  await Notifier.init();
  final batch = await Cache.today();
  if (batch != null) await Notifier.plan(batch);
}

/// The one notification a day.
class Notifier {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static void Function(String? payload)? _onTap;

  static Future<void> init({void Function(String? payload)? onTap}) async {
    _onTap = onTap ?? _onTap;
    if (_ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_tally'),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.actionId == 'tonight') {
          notificationBackground(r);
        } else {
          _onTap?.call(r.payload);
        }
      },
      onDidReceiveBackgroundNotificationResponse: notificationBackground,
    );
    _ready = true;
  }

  /// The payload of the notification that started the app, if one did.
  static Future<String?> launchPayload() async {
    final d = await _plugin.getNotificationAppLaunchDetails();
    return d?.didNotificationLaunchApp == true
        ? d?.notificationResponse?.payload
        : null;
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  /// Ask once, at "Pick your moment". True if allowed.
  static Future<bool> requestPermission() async =>
      await _android?.requestNotificationsPermission() ?? false;

  static Future<bool> allowed() async =>
      await _android?.areNotificationsEnabled() ?? false;

  static Future<void> cancel() async {
    if (!_ready) await init();
    await _plugin.cancel(id: 1);
  }

  /// Set, move or remove today's notification to match what is left.
  /// Called after every fetch and whenever a card is dealt with.
  static Future<void> plan(TodayBatch batch) async {
    if (!_ready) await init();
    final now = DateTime.now();
    final today = dayString(now);
    final left = batch.items.where((i) => !i.isDealtWith && i.isReady).toList();
    if (!Settings.notify || batch.date != today || left.isEmpty) {
      // Nothing left: cancel it, and take it away if it is already showing.
      await _plugin.cancel(id: 1);
      return;
    }
    final tonight = Settings.note('digest_tonight') == today;
    final at = tonight
        ? DateTime(now.year, now.month, now.day, 21)
        : DateTime(now.year, now.month, now.day, Settings.digestHour,
            Settings.digestMinute);
    final note = digestNote(left: [
      for (final i in left)
        (title: i.short, gist: i.card?.gist ?? '', seconds: i.card?.readTimeS ?? 60)
    ], total: batch.items.length);
    final offerTonight = !tonight && Settings.digestHour < 18;
    if (now.isBefore(at)) {
      await _schedule(note, left.first.id, at, offerTonight: offerTonight);
      if (Settings.note('digest_planned') != today) {
        Events.log('notified',
            itemId: left.first.id, origin: 'notification');
      }
      await Settings.setNote('digest_planned', today);
    } else if (Settings.note('digest_planned') != today && now.hour < 21) {
      // The first fetch came after the chosen time: show it straight away.
      await _plugin.show(
          id: 1,
          title: note.title,
          body: note.body,
          payload: 'card:${left.first.id}',
          notificationDetails: _details(note, offerTonight));
      await Settings.setNote('digest_planned', today);
    }
  }

  static NotificationDetails _details(DigestNote note, bool offerTonight) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          'digest',
          'Today’s five',
          channelDescription: 'One notification a day, at the time you chose',
          icon: 'ic_stat_tally',
          category: AndroidNotificationCategory.reminder,
          styleInformation:
              BigTextStyleInformation(note.big, contentTitle: note.title),
          actions: [
            if (offerTonight)
              const AndroidNotificationAction('tonight', 'Show tonight'),
          ],
        ),
      );

  /// Puts the notification on the phone's own clock, so it arrives on the
  /// minute even if the server is asleep by then.
  static Future<void> _schedule(DigestNote note, String cardId, DateTime at,
      {required bool offerTonight}) async {
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    await _plugin.zonedSchedule(
      id: 1,
      title: note.title,
      body: note.body,
      payload: 'card:$cardId',
      scheduledDate: tz.TZDateTime.from(at, tz.UTC),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      notificationDetails: _details(note, offerTonight),
    );
  }

  /// After the time or the switch changes: plan again from what is stored.
  static Future<void> replan() async {
    await Settings.setNote('digest_planned', null);
    final batch = Hub.i.batch ?? await Cache.today();
    if (batch != null) {
      await plan(batch);
    } else {
      await cancel();
    }
  }
}
