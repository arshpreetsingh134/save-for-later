import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'actions.dart';
import 'background.dart';
import 'brand.dart';
import 'cache.dart';
import 'hub.dart';
import 'motion.dart';
import 'parts.dart';
import 'screens/card_screen.dart';
import 'screens/digest_screen.dart';
import 'screens/feed_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/setup_screens.dart';
import 'settings.dart';
import 'share.dart';
import 'tally.dart';
import 'theme.dart';

final _shellKey = GlobalKey<_ShellState>();

/// Something outside the app asked for a page: the notification
/// (`card:<id>`) or the Saved confirmation (`sfl://card/<id>`, `sfl://connect`).
String? _pending;

void _ask(String? link) {
  if (link == null || link.isEmpty) return;
  _pending = link;
  _shellKey.currentState?.openPending();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Settings.load();
  await Cache.dir();
  LicenseRegistry.addLicense(() async* {
    for (final f in ['SchibstedGrotesk', 'AtkinsonHyperlegibleNext']) {
      yield LicenseEntryWithLineBreaks(
          [f], await rootBundle.loadString('assets/fonts/$f-OFL.txt'));
    }
  });
  // Nothing here may keep the app from opening.
  try {
    await Notifier.init(onTap: _ask);
    _pending = await Notifier.launchPayload();
  } catch (_) {}
  const links = MethodChannel('saveforlater/link');
  links.setMethodCallHandler((call) async {
    if (call.method == 'link') _ask(call.arguments as String?);
  });
  try {
    _pending = await links.invokeMethod<String>('initial') ?? _pending;
  } catch (_) {}
  // Background work is a convenience; it is set up once the app is showing.
  unawaited(Background.register().catchError((_) {}));
  runApp(const App());
}

/// Entry point of the see-through share activity (see ShareActivity.kt).
@pragma('vm:entry-point')
void shareMain() => runShare();

class App extends StatefulWidget {
  const App({super.key});

  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: Settings.themeMode,
      builder: (_, mode, _) => MaterialApp(
        title: 'Save for Later',
        debugShowCheckedModeBanner: false,
        // The first frame carries on from Android's splash, then lets go.
        builder: (context, child) => SplashHandoff(child: child!),
        navigatorKey: navigatorKey,
        scaffoldMessengerKey: messengerKey,
        theme: appTheme(Brightness.light),
        darkTheme: appTheme(Brightness.dark),
        themeMode: switch (mode) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        },
        home: Shell(key: _shellKey),
      ),
    );
  }
}

/// First run, or the three tabs: Today (home), Library, Search.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  final _feedKey = GlobalKey<FeedScreenState>();
  final _digestKey = GlobalKey<DigestScreenState>();
  final _searchKey = GlobalKey<SearchScreenState>();
  int _tab = 0;
  bool _setup = !Settings.isConfigured || !Settings.setupDone;
  StreamSubscription? _netSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Hub.i.addListener(_changed);
    if (!_setup) Hub.i.start();
    _netSub = Connectivity().onConnectivityChanged.listen((result) {
      if (!result.contains(ConnectivityResult.none)) Hub.i.refresh();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => openPending());
    Cache.sweep().catchError((_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Hub.i.removeListener(_changed);
    _netSub?.cancel();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The share screen may have queued saves, or changed nothing at all.
    if (state == AppLifecycleState.resumed && !_setup) {
      Settings.load().then((_) => Hub.i.refresh());
    }
  }

  /// Open what the notification or the Saved confirmation asked for.
  void openPending() {
    final link = _pending;
    if (link == null || !mounted) return;
    _pending = null;
    if (link.contains('connect')) {
      if (!_setup) _openSettings();
      return;
    }
    if (_setup) return;
    final id = RegExp(r'card[:/]([0-9a-fA-F-]{8,})').firstMatch(link)?[1];
    navigatorKey.currentState?.popUntil((r) => r.isFirst);
    setState(() => _tab = 0);
    if (id != null) {
      // That card, with Today behind it.
      navigatorKey.currentState?.push(MaterialPageRoute(
          builder: (_) => CardScreen(
              itemId: id,
              item: Hub.i.today.where((i) => i.id == id).firstOrNull,
              fromToday: true,
              origin: 'notification')));
    }
  }

  Future<void> _openSettings() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
    Hub.i.refresh();
    _feedKey.currentState?.refresh();
  }

  @override
  Widget build(BuildContext context) {
    if (_setup) {
      return SetupFlow(onDone: () {
        setState(() => _setup = false);
        Hub.i.start();
      });
    }
    void go(int i) {
      if (i == _tab) {
        // Tapping the current tab scrolls to the top.
        if (i == 0) _digestKey.currentState?.scrollToTop();
        if (i == 1) _feedKey.currentState?.scrollToTop();
        if (i == 2) _searchKey.currentState?.scrollToTop();
        return;
      }
      HapticFeedback.selectionClick();
      setState(() => _tab = i);
      if (i == 0) Hub.i.refresh();
      if (i == 1) _feedKey.currentState?.refresh();
    }

    return Scaffold(
      body: _Tabs(index: _tab, children: [
        DigestScreen(
            key: _digestKey,
            onOpenSettings: _openSettings,
            onOpenLibrary: () => go(1)),
        FeedScreen(key: _feedKey, onOpenSettings: _openSettings),
        SearchScreen(
            key: _searchKey,
            onOpenSettings: _openSettings,
            onAllTopics: () => go(1)),
      ]),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
            border: Border(
                top: BorderSide(color: context.colors.outlineVariant))),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: go,
          destinations: [
            const NavigationDestination(icon: TallyIcon(), label: 'Today'),
            NavigationDestination(
                icon: NeedsDot(count: Hub.i.needsYou, child: const LibraryIcon()),
                label: 'Library'),
            const NavigationDestination(
                icon: Icon(Icons.search_rounded), label: 'Search'),
          ],
        ),
      ),
    );
  }
}

/// The three tabs, all kept alive. Only the one showing is painted and has
/// its animations running; it fades up into place when it is chosen.
class _Tabs extends StatefulWidget {
  final int index;
  final List<Widget> children;
  const _Tabs({required this.index, required this.children});

  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> with SingleTickerProviderStateMixin {
  late final _c =
      AnimationController(vsync: this, duration: Motion.base, value: 1);

  @override
  void didUpdateWidget(_Tabs old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      Motion.reduced(context) ? _c.value = 1 : _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(parent: _c, curve: Motion.enter);
    return Stack(fit: StackFit.expand, children: [
      for (final (i, child) in widget.children.indexed)
        Offstage(
          offstage: i != widget.index,
          child: TickerMode(
            enabled: i == widget.index,
            // The same wrapping for all three, so a screen keeps its state
            // when it stops being the one that animates.
            child: FadeTransition(
              opacity: i == widget.index ? a : kAlwaysCompleteAnimation,
              child: SlideTransition(
                  position: Tween(
                          begin: const Offset(0, 0.012), end: Offset.zero)
                      .animate(i == widget.index ? a : kAlwaysCompleteAnimation),
                  child: child),
            ),
          ),
        ),
    ]);
  }
}
