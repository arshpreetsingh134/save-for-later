import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import 'api.dart';
import 'settings.dart';

/// One save waiting on this phone, for the "Waiting to send" page.
class QueuedSave {
  final String id;
  final String kind; // text or files
  final String? text;
  final List<String> paths;
  final String? attachTo;
  final DateTime at;
  QueuedSave(this.id, this.kind, this.text, this.paths, this.attachTo, this.at);

  int get bytes => paths.fold(
      0, (n, p) => n + (File(p).existsSync() ? File(p).lengthSync() : 0));
}

/// Everything that still has to reach the server: saves (text, files) and
/// changes to cards (Done, Later, Archive, Undo). Each is written to disk
/// first, one JSON file per entry, and sent when the server is reachable.
/// The app, the share screen and the background task all flush it; an entry
/// is claimed by renaming it to `.sending`, so it is never sent twice.
class ShareQueue {
  static bool _flushing = false;

  static Future<Directory> _dir() async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/queue');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  static String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  static Future<String> enqueueText(String text) async {
    final d = await _dir();
    final id = _newId();
    await _write(d, id, {'kind': 'text', 'text': text, 'at': _now()});
    return id;
  }

  /// Copies the files into the queue, in the order given, since the
  /// originals live in a cache the system may clear.
  static Future<String?> enqueueFiles(List<String> paths,
      {String? attachTo}) async {
    final d = await _dir();
    final id = _newId();
    final copied = <String>[];
    for (var i = 0; i < paths.length; i++) {
      final src = File(paths[i]);
      if (!src.existsSync()) continue;
      final name = src.uri.pathSegments.last;
      final dot = name.lastIndexOf('.');
      final ext = dot > 0 ? name.substring(dot) : '';
      // Zero-padded, so the server receives them in this order.
      final dest = '${d.path}/${id}_${i.toString().padLeft(3, '0')}$ext';
      await src.copy(dest);
      copied.add(dest);
    }
    if (copied.isEmpty) return null;
    await _write(d, id, {
      'kind': 'files',
      'paths': copied,
      'names': [for (final p in paths) p.split('/').last],
      'item_id': ?attachTo,
      'at': _now(),
    });
    return id;
  }

  /// A change to a card. One entry per card: a newer change is merged into
  /// the one that is still waiting.
  static Future<void> enqueuePatch(
      String itemId, Map<String, dynamic> body) async {
    final d = await _dir();
    final name = 'p_$itemId';
    final f = File('${d.path}/$name.json');
    var merged = body;
    if (f.existsSync()) {
      try {
        final old = jsonDecode(f.readAsStringSync())['body'] as Map<String, dynamic>;
        merged = {...old, ...body};
        if (body['snooze_days'] == 0) merged.remove('snooze_until');
        if (body.containsKey('snooze_until')) merged.remove('snooze_days');
      } catch (_) {}
    }
    await _write(d, name,
        {'kind': 'patch', 'item_id': itemId, 'body': merged, 'at': _now()});
  }

  static String _now() => DateTime.now().toIso8601String();

  static Future<void> _write(
      Directory d, String id, Map<String, dynamic> entry) async {
    final tmp = File('${d.path}/$id.tmp');
    await tmp.writeAsString(jsonEncode(entry));
    await tmp.rename('${d.path}/$id.json');
  }

  static List<File> _entries(Directory d, {bool sending = true}) => d
      .listSync()
      .whereType<File>()
      .where((f) =>
          f.path.endsWith('.json') || (sending && f.path.endsWith('.sending')))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  static String _idOf(File f) =>
      f.uri.pathSegments.last.replaceFirst(RegExp(r'\.(json|sending)$'), '');

  /// Saves waiting to be sent, oldest first.
  static Future<List<QueuedSave>> saves() async {
    final d = await _dir();
    final out = <QueuedSave>[];
    for (final f in _entries(d)) {
      try {
        final e = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
        if (e['kind'] == 'patch') continue;
        out.add(QueuedSave(
          _idOf(f),
          '${e['kind']}',
          e['text'] as String?,
          ((e['paths'] as List?) ?? []).cast<String>(),
          e['item_id'] as String?,
          DateTime.tryParse('${e['at']}') ?? f.lastModifiedSync(),
        ));
      } catch (_) {}
    }
    return out;
  }

  static Future<int> pendingCount() async => (await saves()).length;

  /// Changes that haven't reached the server, by card. Screens lay these
  /// over what the server sends, so a refresh can't bring a card back.
  static Future<Map<String, Map<String, dynamic>>> patches() async {
    final d = await _dir();
    final out = <String, Map<String, dynamic>>{};
    for (final f in _entries(d)) {
      if (!_idOf(f).startsWith('p_')) continue;
      try {
        final e = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
        out['${e['item_id']}'] = (e['body'] as Map).cast<String, dynamic>();
      } catch (_) {}
    }
    return out;
  }

  /// Take a save back. If it is being sent right now, a marker is left so
  /// that whoever finishes the send deletes the card again.
  static Future<void> remove(String id) async {
    final d = await _dir();
    final waiting = File('${d.path}/$id.json');
    if (waiting.existsSync()) {
      _delete(waiting);
    } else if (File('${d.path}/$id.sending').existsSync()) {
      File('${d.path}/$id.undo').writeAsStringSync('');
    }
  }

  static void _delete(File entry) {
    try {
      final e = jsonDecode(entry.readAsStringSync()) as Map<String, dynamic>;
      for (final p in ((e['paths'] as List?) ?? []).cast<String>()) {
        final f = File(p);
        if (f.existsSync()) f.deleteSync();
      }
    } catch (_) {}
    if (entry.existsSync()) entry.deleteSync();
  }

  /// Send one save now, with a short limit. Used by the share screen for
  /// links and text. Returns the server's answer, or null if it didn't work
  /// (the entry then stays in the queue).
  static Future<Map<String, dynamic>?> sendNow(String id,
      {Duration limit = const Duration(milliseconds: 1200)}) async {
    if (!Settings.isConfigured) return null;
    final d = await _dir();
    final f = File('${d.path}/$id.json');
    if (!f.existsSync()) return null;
    File claimed;
    try {
      claimed = f.renameSync('${d.path}/$id.sending');
    } on FileSystemException {
      return null;
    }
    try {
      final e = jsonDecode(claimed.readAsStringSync()) as Map<String, dynamic>;
      final answer = await Api(timeout: limit).saveText(e['text'] as String);
      await _afterSave(d, id, claimed, answer);
      return answer;
    } catch (_) {
      if (claimed.existsSync()) claimed.renameSync(f.path);
      return null;
    }
  }

  /// A save went through: drop the entry, and honour an Undo that came while
  /// it was on its way. A card that was there before is never deleted.
  static Future<void> _afterSave(Directory d, String id, File claimed,
      Map<String, dynamic>? answer) async {
    _delete(claimed);
    final undo = File('${d.path}/$id.undo');
    if (undo.existsSync()) {
      undo.deleteSync();
      if (answer != null && answer['duplicate'] != true && answer['id'] != null) {
        try {
          await Api().deleteItem('${answer['id']}');
        } catch (_) {}
      }
    }
  }

  /// Sends everything waiting: changes first, then saves, oldest first.
  /// Returns how many went through. Stops at the first entry that can't
  /// reach the server.
  static Future<int> flush() async {
    if (_flushing || !Settings.isConfigured) return 0;
    _flushing = true;
    var sent = 0;
    String? problem;
    try {
      final d = await _dir();
      final api = Api();
      // An entry left in `.sending` for 10 minutes was abandoned mid-send.
      for (final f in d.listSync().whereType<File>()) {
        if (f.path.endsWith('.sending') &&
            DateTime.now().difference(f.lastModifiedSync()).inMinutes >= 10) {
          f.renameSync(f.path.replaceFirst(RegExp(r'\.sending$'), '.json'));
        }
      }
      final all = _entries(d, sending: false);
      final entries = [
        ...all.where((f) => _idOf(f).startsWith('p_')),
        ...all.where((f) => !_idOf(f).startsWith('p_')),
      ];

      for (final f in entries) {
        final id = _idOf(f);
        File claimed;
        try {
          claimed = f.renameSync('${d.path}/$id.sending');
          claimed.setLastModifiedSync(DateTime.now());
        } on FileSystemException {
          continue; // someone else took it
        }
        final entry =
            jsonDecode(claimed.readAsStringSync()) as Map<String, dynamic>;
        try {
          if (entry['kind'] == 'patch') {
            await api.patchItem('${entry['item_id']}',
                (entry['body'] as Map).cast<String, dynamic>());
            // A newer change may have been written while this one was sent.
            claimed.deleteSync();
          } else {
            final answer = await _send(api, entry);
            await _afterSave(d, id, claimed, answer);
          }
          sent++;
        } on DioException catch (e) {
          final code = e.response?.statusCode;
          if (code != null &&
              code >= 400 &&
              code < 500 &&
              code != 401 &&
              code != 403 &&
              code != 408 &&
              code != 429) {
            // The server will never accept this entry (a deleted card, a
            // file it can't use). Drop it so it doesn't block the rest.
            _delete(claimed);
            continue;
          }
          problem = isWrongToken(e) ? 'token' : 'offline';
          if (!File(f.path).existsSync()) claimed.renameSync(f.path);
          break;
        } catch (_) {
          problem = 'offline';
          if (!File(f.path).existsSync()) claimed.renameSync(f.path);
          break;
        }
      }
      await Settings.setNote('queue_tried', _now());
      await Settings.setNote('queue_problem', problem);
    } finally {
      _flushing = false;
    }
    return sent;
  }

  static Future<Map<String, dynamic>?> _send(
      Api api, Map<String, dynamic> entry) async {
    if (entry['kind'] == 'text') {
      return api.saveText(entry['text'] as String);
    }
    final paths = ((entry['paths'] as List?) ?? []).cast<String>();
    final existing = paths.where((p) => File(p).existsSync()).toList();
    if (existing.isEmpty) return null;
    final itemId = entry['item_id'] as String?;
    try {
      return await api.upload(existing, itemId: itemId);
    } on DioException catch (e) {
      // The pending item was deleted or already completed: save as new.
      final code = e.response?.statusCode;
      if (itemId != null && (code == 404 || code == 409)) {
        return api.upload(existing);
      }
      rethrow;
    }
  }
}
