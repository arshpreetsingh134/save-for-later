import 'package:animations/animations.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../background.dart';
import '../brand.dart';
import '../ink.dart';
import '../models.dart';
import '../motion.dart';
import '../parts.dart';
import '../settings.dart';
import '../theme.dart';

/// What checking an address and token found.
class ServerCheck {
  final Health? health;
  final int ms;
  final String? addressProblem;
  final String? tokenProblem;
  ServerCheck({this.health, this.ms = 0, this.addressProblem, this.tokenProblem});
  bool get ok => addressProblem == null && tokenProblem == null;
}

/// `GET /health`, timed, then one request that needs the token.
Future<ServerCheck> checkServer(String address, String token) async {
  final url = Settings.normalizeUrl(address);
  if (url.isEmpty) {
    return ServerCheck(addressProblem: 'Add your server’s address.');
  }
  final api = Api(
      baseUrl: url, token: token.trim(), timeout: const Duration(seconds: 8));
  final clock = Stopwatch()..start();
  Health health;
  try {
    health = await api.health();
    if (!health.ok) throw const FormatException();
  } on DioException catch (e) {
    return ServerCheck(
        addressProblem: e.response == null
            ? 'Nothing answered at this address. Check that Tailscale is on, and that your server is awake.'
            : 'Something answered, but it isn’t your Save for Later server.');
  } catch (_) {
    return ServerCheck(
        addressProblem:
            'Something answered, but it isn’t your Save for Later server.');
  }
  final ms = clock.elapsedMilliseconds;
  try {
    await api.listItems(limit: 1);
  } catch (e) {
    return ServerCheck(
        health: health,
        ms: ms,
        tokenProblem: isWrongToken(e)
            ? 'The server doesn’t recognise this token. Copy API_TOKEN from its .env file again.'
            : 'Your server answered, but couldn’t list your cards.');
  }
  return ServerCheck(health: health, ms: ms);
}

/// The address and token fields, with Paste and the eye. Used at first run
/// and in Settings.
class ServerFields extends StatefulWidget {
  final TextEditingController address;
  final TextEditingController token;
  final String? addressProblem;
  final String? tokenProblem;
  const ServerFields({
    super.key,
    required this.address,
    required this.token,
    this.addressProblem,
    this.tokenProblem,
  });

  @override
  State<ServerFields> createState() => _ServerFieldsState();
}

class _ServerFieldsState extends State<ServerFields> {
  bool _show = false;

  /// A pasted text with both an address and a token fills both fields.
  Future<void> _paste(TextEditingController into) async {
    final text = (await Clipboard.getData('text/plain'))?.text?.trim() ?? '';
    if (text.isEmpty) return;
    final url = RegExp(r'https?://[^\s]+').firstMatch(text)?[0];
    final rest = url == null ? text : text.replaceFirst(url, ' ');
    final runs = RegExp(r'[^\s=:"]{16,}')
        .allMatches(rest)
        .map((m) => m[0]!)
        .toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    if (url != null && runs.isNotEmpty) {
      widget.address.text = url;
      widget.token.text = runs.first;
    } else {
      into.text = text;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    Widget paste(TextEditingController c) => TextButton(
        onPressed: () => _paste(c), child: const Text('Paste'));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Server address', style: t.labelLarge),
      const SizedBox(height: 6),
      TextField(
        controller: widget.address,
        keyboardType: TextInputType.url,
        autocorrect: false,
        decoration: InputDecoration(
          hintText: 'http://100.64.0.1:8000',
          helperText: 'The Tailscale or home Wi-Fi address, with the port',
          helperMaxLines: 2,
          errorText: widget.addressProblem,
          errorMaxLines: 3,
          suffixIcon: paste(widget.address),
        ),
      ),
      const SizedBox(height: 18),
      Text('Token', style: t.labelLarge),
      const SizedBox(height: 6),
      TextField(
        controller: widget.token,
        obscureText: !_show,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(
          helperText: 'API_TOKEN from the .env file on your server',
          helperMaxLines: 2,
          errorText: widget.tokenProblem,
          errorMaxLines: 3,
          suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              tooltip: _show ? 'Hide token' : 'Show token',
              icon: Icon(_show
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined),
              onPressed: () => setState(() => _show = !_show),
            ),
            paste(widget.token),
          ]),
        ),
      ),
    ]);
  }
}

/// One line of a check's result: an icon, a title, a line. A tick is drawn
/// by hand.
class CheckLine extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String line;
  const CheckLine(this.icon, this.color, this.title, this.line, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ExcludeSemantics(
            child: icon == Icons.check
                ? InkCheck(size: 24, color: color)
                : Icon(icon, color: color),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: context.text.titleMedium),
              const SizedBox(height: 2),
              Text(line,
                  style: context.text.bodyMedium
                      ?.copyWith(color: context.colors.onSurfaceVariant)),
            ]),
          ),
        ]),
      );
}

List<Widget> checkLines(BuildContext context, ServerCheck r, String address) {
  final c = context.colors;
  final h = r.health!;
  return [
    CheckLine(Icons.check, c.primary, 'Server found',
        '${h.name ?? Settings.normalizeUrl(address)} answered in ${r.ms} ms'),
    if (r.tokenProblem == null)
      CheckLine(Icons.check, c.primary, 'Token accepted',
          'This phone can save and read')
    else
      CheckLine(Icons.close_rounded, c.error, 'Token not accepted',
          'Cards on this phone still open. New ones can’t load until this is fixed.'),
    if (h.igSignedIn == false)
      CheckLine(Icons.error_outline_rounded, c.tertiary,
          'Instagram posts will need screenshots',
          'Your server isn’t signed in to Instagram. Reels may still work. You can sign it in later.'),
    if (h.aiOk == false)
      CheckLine(Icons.error_outline_rounded, c.tertiary,
          'New cards will have to wait',
          'The AI on your server isn’t running. Saves are kept until it is.'),
  ];
}

const moments = [
  ('With morning tea', 8, 30),
  ('On the way to work', 9, 45),
  ('After lunch', 13, 30),
  ('Before bed', 22, 0),
];

/// "With morning tea" for 8:30, or null for a time of the person's own.
String? momentName(int hour, int minute) {
  for (final (name, h, m) in moments) {
    if (h == hour && m == minute) return name;
  }
  return null;
}

String clockOf(BuildContext context, int hour, int minute) =>
    TimeOfDay(hour: hour, minute: minute).format(context).toLowerCase();

/// The five options of "Pick your moment". Used at first run and in Settings.
class MomentPicker extends StatelessWidget {
  final int hour;
  final int minute;
  final void Function(int hour, int minute) onPick;
  const MomentPicker(
      {super.key, required this.hour, required this.minute, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final other = momentName(hour, minute) == null;
    Widget option(String label, String time, bool on, VoidCallback tap) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Semantics(
            selected: on,
            button: true,
            child: AnimatedContainer(
              duration: Motion.of(context, Motion.base),
              curve: Motion.enter,
              decoration: BoxDecoration(
                  color: on ? c.primaryContainer : c.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(Corners.small),
                  border: Border.all(
                      color: on ? c.primary : Colors.transparent, width: 1.5)),
              child: Material(
                type: MaterialType.transparency,
                borderRadius: BorderRadius.circular(Corners.small),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    if (!on) HapticFeedback.selectionClick();
                    tap();
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 60),
                    child: Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      child: Row(children: [
                        Expanded(
                            child: Text(label,
                                style: context.text.titleMedium?.copyWith(
                                    color: on ? c.onPrimaryContainer : null))),
                        const SizedBox(width: 12),
                        Text(time,
                            style: context.text.bodyLarge?.tnum.copyWith(
                                color: on
                                    ? c.onPrimaryContainer
                                    : c.onSurfaceVariant)),
                        if (on) ...[
                          const SizedBox(width: 10),
                          InkCheck(
                              key: ValueKey('$hour:$minute'),
                              size: 20,
                              color: c.primary),
                        ],
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
    return Column(children: [
      for (final (name, h, m) in moments)
        option(name, clockOf(context, h, m), h == hour && m == minute,
            () => onPick(h, m)),
      option('Another time', other ? clockOf(context, hour, minute) : '', other,
          () async {
        final t = await showTimePicker(
            context: context, initialTime: TimeOfDay(hour: hour, minute: minute));
        if (t != null) onPick(t.hour, t.minute);
      }),
    ]);
  }
}

/// Where first run has got to: three short pen strokes, inked up to here.
class _Steps extends StatelessWidget {
  final int at;
  const _Steps(this.at);

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Step ${at + 1} of 3',
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < 3; i++)
            Transform.rotate(
              angle: const [0.05, -0.03, 0.04][i],
              child: AnimatedContainer(
                duration: Motion.of(context, Motion.base),
                curve: Motion.enter,
                width: 5,
                height: 20,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                    color: i <= at
                        ? context.colors.primary
                        : context.sfl.tallyIdle,
                    borderRadius: BorderRadius.circular(3)),
              ),
            ),
        ]),
      );
}

/// G1 to G4: connect, pick a moment, save one thing.
class SetupFlow extends StatefulWidget {
  final VoidCallback onDone;
  const SetupFlow({super.key, required this.onDone});

  @override
  State<SetupFlow> createState() => _SetupFlowState();
}

class _SetupFlowState extends State<SetupFlow> {
  final _address = TextEditingController(text: Settings.serverUrl);
  final _token = TextEditingController(text: Settings.token);
  int _step = Settings.isConfigured ? 2 : 0;
  bool _back = false;
  bool _checking = false;
  ServerCheck? _result;
  int _hour = 8, _minute = 30;

  void _go(int step) => setState(() {
        _back = step < _step;
        _step = step;
      });

  Future<void> _connect() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _checking = true;
      _result = null;
    });
    final r = await checkServer(_address.text, _token.text);
    if (!mounted) return;
    if (r.ok) {
      // Stored only now that both the address and the token work.
      await Settings.saveServer(_address.text, _token.text, name: r.health?.name);
      final worthKnowing =
          r.health?.igSignedIn == false || r.health?.aiOk == false;
      setState(() {
        _result = r;
        _checking = false;
        _back = false;
        _step = worthKnowing ? 1 : 2;
      });
    } else {
      setState(() {
        _result = r;
        _checking = false;
      });
    }
  }

  Future<void> _remind(bool on) async {
    await Settings.setDigestTime(_hour, _minute);
    if (on) {
      // Asked here, once the reason is clear. If the answer is no, go on.
      final ok = await Notifier.requestPermission();
      await Settings.setNotify(ok);
    } else {
      await Settings.setNotify(false);
    }
    if (mounted) _go(3);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    final c = context.colors;
    Widget art(Art a) => Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 20),
          child: Align(
              alignment: Alignment.centerLeft,
              child: InkArt(a, height: 112, delay: Motion.base)),
        );
    Widget head(String title, String line) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text(title, style: t.displaySmall)),
              const SizedBox(height: 10),
              Text(line, style: t.bodyLarge?.copyWith(color: c.onSurfaceVariant)),
              const SizedBox(height: 24),
            ]);
    FilledButton main(String label, VoidCallback? tap) => FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
        onPressed: tap,
        child: Text(label, textAlign: TextAlign.center));

    final List<Widget> body;
    final List<Widget> bottom;
    switch (_step) {
      case 0:
        body = [
          art(Art.connect),
          head('Connect your server',
              'Your cards are made and kept on your own machine. This phone needs its address and token.'),
          ServerFields(
              address: _address,
              token: _token,
              addressProblem: _result?.addressProblem,
              tokenProblem: _result?.tokenProblem),
        ];
        bottom = [
          _checking
              ? ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Semantics(
                    liveRegion: true,
                    child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Ring(),
                          SizedBox(width: 12),
                          Text('Checking'),
                        ]),
                  ))
              : main('Connect', _connect),
        ];
      case 1:
        body = [
          const SizedBox(height: 24),
          Semantics(
              header: true, child: Text('You’re connected', style: t.displaySmall)),
          const SizedBox(height: 14),
          ...checkLines(context, _result!, _address.text),
        ];
        bottom = [
          main('Next', () => _go(2)),
          TextButton(
              onPressed: () => _go(0),
              child: const Text('Change address or token')),
        ];
      case 2:
        body = [
          art(Art.moment),
          head('When do you have five quiet minutes?',
              'Pick something you already do every day. Your five cards arrive then, in one notification. The app sends no others.'),
          MomentPicker(
              hour: _hour,
              minute: _minute,
              onPick: (h, m) => setState(() {
                    _hour = h;
                    _minute = m;
                  })),
        ];
        bottom = [
          main('Remind me at ${clockOf(context, _hour, _minute)}',
              () => _remind(true)),
          TextButton(
              onPressed: () => _remind(false),
              child: const Text('No reminder, I’ll open it myself',
                  textAlign: TextAlign.center)),
        ];
      default:
        Widget line(int n, String title, String text) => Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ExcludeSemantics(
                  child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          color: c.primaryContainer, shape: BoxShape.circle),
                      child: Text('$n',
                          textScaler: TextScaler.noScaling,
                          style: t.labelLarge
                              ?.copyWith(color: c.onPrimaryContainer))),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(title, style: t.titleMedium)),
                        const SizedBox(height: 2),
                        Text(text,
                            style: t.bodyMedium
                                ?.copyWith(color: c.onSurfaceVariant)),
                      ]),
                ),
              ]),
            );
        body = [
          art(Art.share),
          head('Now save one thing',
              'Any post or video you want to come back to.'),
          line(1, 'Tap Share in any app',
              'Instagram, YouTube, a browser, your gallery'),
          line(2, 'Choose Save for Later',
              'Tap More if you don’t see it in the first row'),
          line(3, 'Pin it, so it’s always there',
              'Touch and hold Save for Later in the share list, then tap Pin'),
        ];
        bottom = [
          main('Got it', () async {
            await Settings.setSetupDone();
            widget.onDone();
          }),
        ];
    }
    final still = Motion.reduced(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 8),
                child: Row(children: [
                  const Expanded(
                      child: Align(
                          alignment: Alignment.centerLeft,
                          child: Wordmark(height: 28))),
                  _Steps(_step <= 1 ? 0 : _step - 1),
                ]),
              ),
              Expanded(
                child: PageTransitionSwitcher(
                  duration: still ? Motion.fast : Motion.slow,
                  reverse: _back,
                  transitionBuilder: (child, a, b) => still
                      ? FadeTransition(opacity: a, child: child)
                      : SharedAxisTransition(
                          animation: a,
                          secondaryAnimation: b,
                          transitionType: SharedAxisTransitionType.horizontal,
                          fillColor: Colors.transparent,
                          child: child),
                  child: ListView(
                      key: ValueKey(_step),
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      children: body),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: bottom),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
