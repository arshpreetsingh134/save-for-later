import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../actions.dart';
import '../api.dart';
import '../background.dart';
import '../brand.dart';
import '../cache.dart';
import '../hub.dart';
import '../ink.dart';
import '../models.dart';
import '../parts.dart';
import '../queue.dart';
import '../settings.dart';
import '../theme.dart';
import '../widgets.dart';
import '../words.dart';
import 'setup_screens.dart';

/// H1. Changes apply as they're made; there is no Save button to forget.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Health? _health;
  Object? _problem;
  bool _allowed = true;
  int _saves = 0;
  int _bytes = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _saves = await ShareQueue.pendingCount();
    try {
      _allowed = await Notifier.allowed();
    } catch (_) {
      // Not knowable here; say nothing about it.
    }
    _bytes = await Cache.bytes();
    if (mounted) setState(() {});
    try {
      final h = await Api().health();
      await Api().listItems(limit: 1);
      if (mounted) {
        setState(() {
          _health = h;
          _problem = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _problem = e);
    }
  }

  Future<void> _pickTime() async {
    var hour = Settings.digestHour, minute = Settings.digestMinute;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('When should today’s five arrive?',
                      style: c.text.titleLarge),
                  const SizedBox(height: 14),
                  MomentPicker(
                      hour: hour,
                      minute: minute,
                      onPick: (h, m) async {
                        set(() {
                          hour = h;
                          minute = m;
                        });
                        await Settings.setDigestTime(h, m);
                        await Notifier.replan();
                        if (mounted) setState(() {});
                      }),
                ]),
          ),
        ),
      ),
    );
  }

  Future<void> _export() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) {
        var packing = false;
        return StatefulBuilder(builder: (c, set) {
          Future<void> run(bool full) async {
            set(() => packing = true);
            try {
              final dir = await getTemporaryDirectory();
              final file = File('${dir.path}/save-for-later-cards.zip');
              if (file.existsSync()) file.deleteSync();
              await Api().download('/export.zip', file.path,
                  query: {'full_text': full});
              if (c.mounted) Navigator.pop(c);
              await SharePlus.instance.share(ShareParams(
                  files: [XFile(file.path, mimeType: 'application/zip')]));
            } catch (e) {
              if (c.mounted) Navigator.pop(c);
              say(netError(e));
            }
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 0, 0, 8),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Export all cards', style: c.text.titleLarge),
                            const SizedBox(height: 2),
                            Text(
                                'A zip with one Markdown file per card, archived ones too.',
                                style: c.text.bodyMedium?.copyWith(
                                    color: c.colors.onSurfaceVariant)),
                          ]),
                    ),
                    if (packing)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(24, 14, 24, 22),
                        child: Row(children: [
                          Ring(),
                          SizedBox(width: 14),
                          Text('Packing your cards'),
                        ]),
                      )
                    else ...[
                      ListTile(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 24),
                          minTileHeight: 56,
                          title: const Text('Cards only'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => run(false)),
                      ListTile(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 24),
                          minTileHeight: 56,
                          title: const Text('Cards and the full text'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => run(true)),
                    ],
                  ]),
            ),
          );
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final h = _health;
    final time = clockOf(context, Settings.digestHour, Settings.digestMinute);
    final connected = _problem != null
        ? (isWrongToken(_problem!) ? 'Wrong token' : 'Can’t reach your server')
        : h?.aiOk == false
            ? 'Connected, but its AI isn’t answering'
            : 'Connected';
    final paused = h?.instagramPausedUntil;
    final ig = h == null
        ? null
        : h.igSignedIn == false
            ? 'Your server isn’t signed in, so posts need screenshots'
            : paused != null && paused.isAfter(DateTime.now())
                ? 'Paused until ${clock(paused, h24: h24(context))}'
                : h.igDailyCap != null
                    ? '${h.instagramFetchesToday} of ${h.igDailyCap} used today'
                    : '${h.instagramFetchesToday} used today';

    // A group: a quiet title, then its rows on one card. Space between
    // groups does the work that rules used to.
    Widget group(String title, List<Widget> rows) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
              child: Semantics(
                  header: true,
                  child: Text(title,
                      style: t.titleSmall?.copyWith(color: c.onSurfaceVariant))),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                  color: context.sfl.card,
                  borderRadius: BorderRadius.circular(Corners.card),
                  boxShadow: context.sfl.lift),
              child: Material(
                type: MaterialType.transparency,
                borderRadius: BorderRadius.circular(Corners.card),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: rows),
                ),
              ),
            ),
          ]),
        );
    Widget row(IconData icon, String title,
            {String? line, Widget? trailing, VoidCallback? onTap}) =>
        InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: line == null ? 56 : 68),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(children: [
                ExcludeSemantics(
                    child: Icon(icon, size: 22, color: c.onSurfaceVariant)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title, style: t.titleMedium),
                        if (line != null) ...[
                          const SizedBox(height: 2),
                          Text(line,
                              style: t.bodyMedium?.tnum
                                  .copyWith(color: c.onSurfaceVariant)),
                        ],
                      ]),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing],
                if (trailing == null && onTap != null)
                  Icon(Icons.chevron_right_rounded,
                      size: 20, color: c.outline),
              ]),
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text('Settings', style: t.titleLarge)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
            group('Today’s five', [
              row(Icons.schedule_rounded, 'Arrives at $time',
                  line: momentName(Settings.digestHour, Settings.digestMinute),
                  onTap: _pickTime),
              row(Icons.notifications_none_rounded, 'Daily notification',
                  line: Settings.notify && !_allowed
                      ? 'Notifications are off for this app'
                      : 'One a day, nothing else',
                  trailing: Switch(
                    value: Settings.notify,
                    onChanged: (v) async {
                      if (v) await Notifier.requestPermission();
                      await Settings.setNotify(v);
                      await Notifier.replan();
                      _load();
                    },
                  )),
              if (Settings.notify && !_allowed)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 42),
                    child: TextButton(
                        onPressed: () => launchUrl(Uri.parse(
                                'package:dev.saveforlater.save_for_later'))
                            .catchError((_) => false),
                        child: const Text('Open Android’s settings for this app')),
                  ),
                ),
            ]),
            group('Your server', [
              row(Icons.dns_outlined, connected,
                  line: h != null
                      ? '${h.name ?? Settings.serverUrl.replaceFirst(RegExp(r'^https?://'), '')}, checked just now'
                      : Settings.serverUrl.replaceFirst(RegExp(r'^https?://'), ''),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const ServerScreen()));
                    _load();
                    Hub.i.refresh();
                  }),
              row(
                  Icons.outbox_outlined,
                  _saves == 0
                      ? 'Nothing waiting to send'
                      : '$_saves ${_saves == 1 ? 'save' : 'saves'} waiting to send',
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const WaitingToSendScreen()));
                    _load();
                  }),
              if (ig != null)
                row(
                    Icons.photo_library_outlined,
                    h!.igSignedIn == false ||
                            (paused != null && paused.isAfter(DateTime.now()))
                        ? 'Instagram downloads'
                        : 'Instagram downloads on',
                    line: ig),
              row(Icons.download_rounded, 'Export all cards',
                  line: 'A zip of Markdown files', onTap: _export),
            ]),
            group('This phone', [
              row(Icons.smartphone_rounded, 'Keep recent cards offline',
                  line:
                      'Today’s five and the last 100, ${(_bytes / 1048576).toStringAsFixed(_bytes > 10485760 ? 0 : 1)} MB',
                  trailing: Switch(
                    value: Settings.keepOffline,
                    onChanged: (v) async {
                      await Settings.setKeepOffline(v);
                      if (!v) await Cache.dropCards();
                      _load();
                    },
                  )),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Row(children: [
                  ExcludeSemantics(
                      child: Icon(Icons.contrast_rounded,
                          size: 22, color: c.onSurfaceVariant)),
                  const SizedBox(width: 16),
                  Text('Theme', style: t.titleMedium),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                // On a card, the dark track needs to be a step lighter than
                // the card it sits on.
                child: Theme(
                  data: Theme.of(context).copyWith(extensions: [
                    context.sfl.copyWith(
                        track: Theme.of(context).brightness == Brightness.dark
                            ? Stone.s800
                            : null),
                  ]),
                  child: Segmented(
                    label: 'Theme',
                    options: const ['Same as phone', 'Light', 'Dark'],
                    selected: const ['system', 'light', 'dark']
                        .indexOf(Settings.themeMode.value),
                    onSelected: (i) async {
                      await Settings.setTheme(
                          const ['system', 'light', 'dark'][i]);
                      if (mounted) setState(() {});
                    },
                  ),
                ),
              ),
            ]),
            group('About', [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Wordmark(height: 30),
                      const SizedBox(height: 12),
                      Text(
                          'Five saved cards a day, made and kept on your own server.',
                          style: t.bodyMedium
                              ?.copyWith(color: c.onSurfaceVariant)),
                    ]),
              ),
              row(Icons.description_outlined, 'Licences',
                  line: 'Fonts and open-source packages',
                  onTap: () => showLicensePage(
                      context: context,
                      applicationName: 'Save for Later',
                      applicationIcon: const Padding(
                          padding: EdgeInsets.only(top: 12, bottom: 8),
                          child: AppMark(size: 64)))),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// H2. The two fields, with Test and save. Nothing is stored until it works.
class ServerScreen extends StatefulWidget {
  const ServerScreen({super.key});

  @override
  State<ServerScreen> createState() => _ServerScreenState();
}

class _ServerScreenState extends State<ServerScreen> {
  final _address = TextEditingController(text: Settings.serverUrl);
  final _token = TextEditingController(text: Settings.token);
  bool _checking = false;
  ServerCheck? _result;
  int _saves = 0;

  @override
  void initState() {
    super.initState();
    ShareQueue.pendingCount().then((n) {
      if (mounted) setState(() => _saves = n);
    });
  }

  Future<void> _test() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _checking = true;
      _result = null;
    });
    final r = await checkServer(_address.text, _token.text);
    if (r.ok) {
      await Settings.saveServer(_address.text, _token.text, name: r.health?.name);
      ShareQueue.flush().catchError((_) => 0);
    }
    if (mounted) {
      setState(() {
        _result = r;
        _checking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return Scaffold(
      appBar: AppBar(title: Text('Your server', style: context.text.titleLarge)),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
        ServerFields(
            address: _address,
            token: _token,
            addressProblem: r?.addressProblem,
            tokenProblem: r?.health == null ? r?.tokenProblem : null),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _checking ? null : _test,
            child: _checking
                ? const Row(mainAxisSize: MainAxisSize.min, children: [
                    Ring(),
                    SizedBox(width: 12),
                    Text('Checking'),
                  ])
                : const Text('Test and save'),
          ),
        ),
        const SizedBox(height: 12),
        if (r?.health != null) ...checkLines(context, r!, _address.text),
        if (r != null && r.ok)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Semantics(
              liveRegion: true,
              child: Text('Saved.',
                  style: context.text.bodyMedium
                      ?.copyWith(color: context.colors.onSurfaceVariant)),
            ),
          ),
        if (_saves > 0)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Notice(
                icon: Icons.outbox_outlined,
                title:
                    '$_saves ${_saves == 1 ? 'save is' : 'saves are'} waiting on this phone',
                body: 'They send as soon as the token works.'),
          ),
      ]),
    );
  }
}

/// I2. What is still on this phone, and a way to try now.
class WaitingToSendScreen extends StatefulWidget {
  const WaitingToSendScreen({super.key});

  @override
  State<WaitingToSendScreen> createState() => _WaitingToSendScreenState();
}

class _WaitingToSendScreenState extends State<WaitingToSendScreen> {
  List<QueuedSave>? _saves;
  int _changes = 0;
  bool _trying = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await ShareQueue.saves();
    final p = await ShareQueue.patches();
    if (mounted) {
      setState(() {
        _saves = s;
        _changes = p.length;
      });
    }
  }

  String _name(QueuedSave s) {
    if (s.kind == 'text') {
      final text = s.text ?? '';
      final url = RegExp(r'https?://\S+').firstMatch(text)?[0];
      if (url == null) return text.length > 40 ? 'Note: ${text.substring(0, 40)}…' : 'Note: $text';
      final u = Uri.parse(url);
      if (u.host.contains('instagram.com')) {
        return u.path.contains('/reel') ? 'Instagram reel' : 'Instagram post';
      }
      if (u.host.contains('youtu')) return 'YouTube video';
      final path = u.path.length > 1 ? u.path : '';
      return '${u.host.replaceFirst('www.', '')}$path';
    }
    final n = s.paths.length;
    final first = s.paths.first.toLowerCase();
    if (first.endsWith('.pdf')) return n == 1 ? 'PDF' : '$n PDFs';
    if (RegExp(r'\.(mp4|mov|webm|mkv|3gp)$').hasMatch(first)) return 'Recording';
    return n == 1 ? '1 screenshot' : '$n screenshots';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final saves = _saves ?? [];
    final now = DateTime.now();
    final tried = DateTime.tryParse(Settings.note('queue_tried') ?? '');
    final token = Settings.note('queue_problem') == 'token';
    return Scaffold(
      appBar: AppBar(title: Text('Waiting to send', style: t.titleLarge)),
      body: _saves != null && saves.isEmpty && _changes == 0
          ? const Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 80),
                child: Centered(
                    art: Art.allSent,
                    title: 'Nothing is waiting',
                    body: 'Everything you saved has reached your server.'),
              ))
          : ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text(
                    'These are safe on this phone. They send on their own when your server is reachable.',
                    style: t.bodyLarge?.copyWith(color: c.onSurfaceVariant)),
              ),
              for (final s in saves)
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 68),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 8, 6),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_name(s),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.titleMedium),
                              const SizedBox(height: 2),
                              Text(
                                  '${savedAt(s.at, now, h24: h24(context)).replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase())}${s.kind == 'files' ? ' · ${(s.bytes / 1048576).toStringAsFixed(1)} MB' : ''}',
                                  style: t.bodySmall?.tnum
                                      .copyWith(color: c.onSurfaceVariant)),
                            ]),
                      ),
                      IconButton(
                        tooltip: 'Remove ${_name(s)}',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () async {
                          await ShareQueue.remove(s.id);
                          await _load();
                          Hub.i.refresh();
                          say('${_name(s)}: removed');
                        },
                      ),
                    ]),
                  ),
                ),
              if (_changes > 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                  child: Text(
                      '$_changes ${_changes == 1 ? 'change' : 'changes'} to cards will be sent too.',
                      style: t.bodyMedium),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Notice(
                  yellow: token,
                  icon: token
                      ? Icons.error_outline_rounded
                      : Icons.info_outline_rounded,
                  title: tried == null
                      ? null
                      : 'Last tried ${_ago(now.difference(tried))}',
                  body: token
                      ? 'Your server doesn’t recognise this phone’s token.'
                      : 'Check that Tailscale is on, and that your server is awake.',
                  actions: [
                    if (token)
                      ('Fix it', () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const ServerScreen()))),
                  ],
                ),
              ),
            ]),
      bottomNavigationBar: saves.isEmpty && _changes == 0
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                  onPressed: _trying
                      ? null
                      : () async {
                          setState(() => _trying = true);
                          await ShareQueue.flush();
                          await Hub.i.refresh();
                          await _load();
                          if (mounted) setState(() => _trying = false);
                        },
                  child: Text(_trying ? 'Trying' : 'Try now'),
                ),
              ),
            ),
    );
  }

  String _ago(Duration d) => d.inMinutes < 1
      ? 'just now'
      : d.inMinutes < 60
          ? '${d.inMinutes} ${d.inMinutes == 1 ? 'minute' : 'minutes'} ago'
          : '${d.inHours} ${d.inHours == 1 ? 'hour' : 'hours'} ago';
}
