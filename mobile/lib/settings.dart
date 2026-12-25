import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Server address, token and choices, kept in SharedPreferences. The share
/// screen and the background task run apart from the app, so each calls
/// [load] before reading.
class Settings {
  static late SharedPreferences _p;

  /// Follows the theme choice, so the app repaints when it changes.
  static final themeMode = ValueNotifier<String>('system');

  static Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    await _p.reload();
    themeMode.value = _p.getString('theme') ?? 'system';
  }

  static String get serverUrl => _p.getString('server_url') ?? '';
  static String get token => _p.getString('token') ?? '';
  static int get digestHour => _p.getInt('digest_hour') ?? 8;
  static int get digestMinute => _p.getInt('digest_minute') ?? 30;
  static bool get notify => _p.getBool('notify') ?? true;
  static bool get keepOffline => _p.getBool('keep_offline') ?? true;
  static bool get setupDone => _p.getBool('setup_done') ?? false;
  static String? get serverName => _p.getString('server_name');

  static bool get isConfigured => serverUrl.isNotEmpty && token.isNotEmpty;

  /// Store the address and token. Call only after both have been checked.
  static Future<void> saveServer(String url, String token, {String? name}) async {
    await _p.setString('server_url', normalizeUrl(url));
    await _p.setString('token', token.trim());
    if (name != null) await _p.setString('server_name', name);
  }

  static Future<void> setDigestTime(int hour, int minute) async {
    await _p.setInt('digest_hour', hour);
    await _p.setInt('digest_minute', minute);
  }

  static Future<void> setNotify(bool on) => _p.setBool('notify', on);
  static Future<void> setKeepOffline(bool on) => _p.setBool('keep_offline', on);
  static Future<void> setSetupDone() => _p.setBool('setup_done', true);
  static Future<void> setTheme(String mode) async {
    await _p.setString('theme', mode);
    themeMode.value = mode;
  }

  /// "100.64.0.1:8000" → "http://100.64.0.1:8000", no trailing slash.
  static String normalizeUrl(String raw) {
    var u = raw.trim();
    if (u.isEmpty) return u;
    if (!u.startsWith('http://') && !u.startsWith('https://')) u = 'http://$u';
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  /// A small named value: the day a notification was last set, whether a
  /// hint has been used, and so on.
  static String? note(String key) => _p.getString('note_$key');
  static Future<void> setNote(String key, String? value) => value == null
      ? _p.remove('note_$key')
      : _p.setString('note_$key', value);

  static List<String> get recentSearches =>
      _p.getStringList('recent_searches') ?? const [];
  static Future<void> addRecentSearch(String q) {
    final list = [q, ...recentSearches.where((s) => s != q)].take(5).toList();
    return _p.setStringList('recent_searches', list);
  }

  static Future<void> clearRecentSearches() => _p.remove('recent_searches');
}
