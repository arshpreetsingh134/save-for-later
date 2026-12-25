import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../actions.dart';
import '../api.dart';
import '../models.dart';
import '../motion.dart';
import '../theme.dart';
import '../widgets.dart';

String cleanupTitle(int n) => n >= 100
    ? '100 cards or more have waited over 60 days'
    : n == 1
        ? '1 card has waited over 60 days'
        : '$n cards have waited over 60 days';

/// D6: the weekly clean-up. Everything is ticked at the start, because
/// letting go is the hard part.
class CleanupScreen extends StatefulWidget {
  final List<Item> items;
  const CleanupScreen({super.key, required this.items});

  @override
  State<CleanupScreen> createState() => _CleanupScreenState();
}

class _CleanupScreenState extends State<CleanupScreen> {
  late final Set<String> _ticked = {for (final i in widget.items) i.id};
  bool _answered = false;

  /// Only the rows there when the page opens come in one after another.
  bool _arriving = true;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 700), () => _arriving = false);
  }

  Future<void> _answer(List<String> ids) async {
    if (_answered) return;
    _answered = true;
    final api = Api();
    try {
      await api.answerCleanup(ids);
      if (ids.isNotEmpty) {
        say('${ids.length} ${ids.length == 1 ? 'card' : 'cards'} archived',
            action: 'Undo', onAction: () async {
          for (final id in ids) {
            try {
              await api.patchItem(id, {'archived': false});
            } catch (_) {}
          }
        });
      }
    } catch (e) {
      say(netError(e));
    }
  }

  void _toggle(Item i, [bool? on]) {
    HapticFeedback.selectionClick();
    setState(() => on ?? !_ticked.contains(i.id)
        ? _ticked.add(i.id)
        : _ticked.remove(i.id));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = _ticked.length;
    return PopScope(
      onPopInvokedWithResult: (_, _) => _answer(const []),
      child: Scaffold(
        appBar: AppBar(
            leading: IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context))),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                          header: true,
                          child: Text(cleanupTitle(widget.items.length),
                              style: context.text.headlineMedium)),
                      const SizedBox(height: 8),
                      Text(
                          'Archived cards stay searchable. They just stop coming up in Today.',
                          style: context.text.bodyLarge
                              ?.copyWith(color: c.onSurfaceVariant)),
                    ]),
              ),
              for (final (k, i) in widget.items.indexed)
                _Arrive(
                  key: ValueKey(i.id),
                  animate: _arriving,
                  index: k,
                  child: CardRow(
                    item: i,
                    date: 'saved',
                    onTap: () => _toggle(i),
                    trailing: Checkbox(
                      value: _ticked.contains(i.id),
                      onChanged: (v) => _toggle(i, v == true),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        // The bar floats on the page with a soft shadow, not a rule.
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(color: context.sfl.card, boxShadow: [
            BoxShadow(
                offset: const Offset(0, -6),
                blurRadius: 20,
                color: Color.fromRGBO(
                    28, 25, 23,
                    Theme.of(context).brightness == Brightness.dark ? 0.5 : 0.06)),
          ]),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
              child: Row(children: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Not now')),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                    onPressed: () async {
                      final nav = Navigator.of(context);
                      await _answer(_ticked.toList());
                      nav.pop();
                    },
                    child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (n > 0) ...[
                            const Icon(Icons.archive_outlined, size: 20),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: AnimatedSwitcher(
                              duration: Motion.of(context, Motion.fast),
                              child: Text(
                                  n == 0 ? 'Keep them all' : 'Archive $n',
                                  key: ValueKey(n),
                                  style: const TextStyle(fontFeatures: [
                                    FontFeature.tabularFigures()
                                  ])),
                            ),
                          ),
                        ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Wraps a row in [Appear] if the list was still arriving when the row was
/// first built. Decided once, so rows that scroll in later simply appear.
class _Arrive extends StatefulWidget {
  final bool animate;
  final int index;
  final Widget child;
  const _Arrive(
      {super.key, required this.animate, required this.index, required this.child});

  @override
  State<_Arrive> createState() => _ArriveState();
}

class _ArriveState extends State<_Arrive> {
  late final bool _animate = widget.animate;
  late final int _index = widget.index;

  @override
  Widget build(BuildContext context) =>
      Appear(enabled: _animate, index: _index, child: widget.child);
}
