import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import 'settings.dart';

/// The small private log for the four-week check: what was opened, done,
/// put off or archived, and from where. It is written to a file first and
/// sent to the person's own server in batches. It never goes anywhere else.
class Events {
  static final _rnd = Random.secure();
  static bool _sending = false;

  static Future<File> _file() async {
    final base = await getApplicationSupportDirectory();
    return File('${base.path}/events.jsonl');
  }

  /// A random version-4 UUID. The phone makes it, so sending the same batch
  /// twice is harmless.
  static String _uuid() {
    final b = List<int>.generate(16, (_) => _rnd.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  /// [action]: open, done, later, archive, undo, original, evidence,
  /// full_text, save, today_opened, notified. [origin]: notification, today,
  /// card, library, search, share.
  static Future<void> log(String action,
      {String? itemId, String? origin, Map<String, dynamic>? extra}) async {
    try {
      final now = DateTime.now();
      final off = now.timeZoneOffset;
      final sign = off.isNegative ? '-' : '+';
      final hh = off.inHours.abs().toString().padLeft(2, '0');
      final mm = (off.inMinutes.abs() % 60).toString().padLeft(2, '0');
      final line = jsonEncode({
        'id': _uuid(),
        'at': '${now.toIso8601String().split('.').first}$sign$hh:$mm',
        'item_id': ?itemId,
        'action': action,
        'origin': ?origin,
        'extra': extra ?? const {},
      });
      await (await _file())
          .writeAsString('$line\n', mode: FileMode.append, flush: true);
    } catch (_) {
      // The log must never get in the way of the thing being logged.
    }
  }

  /// Send what has been collected. Called whenever the queue is flushed.
  static Future<void> send() async {
    if (_sending || !Settings.isConfigured) return;
    _sending = true;
    try {
      final f = await _file();
      if (!f.existsSync()) return;
      final sending = File('${f.path}.sending');
      // Entries from a batch that failed earlier go first.
      final lines = [
        if (sending.existsSync()) ...sending.readAsLinesSync(),
        ...f.readAsLinesSync(),
      ].where((l) => l.trim().isNotEmpty).toList();
      if (lines.isEmpty) return;
      sending.writeAsStringSync('${lines.join('\n')}\n');
      f.deleteSync();
      final dio = Dio(BaseOptions(
        baseUrl: Settings.serverUrl,
        connectTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 20),
        headers: {'Authorization': 'Bearer ${Settings.token}'},
      ));
      for (var i = 0; i < lines.length; i += 200) {
        await dio.post('/events', data: {
          'events': [
            for (final l in lines.skip(i).take(200)) jsonDecode(l)
          ]
        });
      }
      sending.deleteSync();
    } on DioException catch (e) {
      // A server without the log: don't keep the entries for ever.
      if (e.response?.statusCode == 404) {
        final s = File('${(await _file()).path}.sending');
        if (s.existsSync()) s.deleteSync();
      }
    } catch (_) {
    } finally {
      _sending = false;
    }
  }
}
