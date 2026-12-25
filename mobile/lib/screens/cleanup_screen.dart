import 'package:material_ui/material_ui.dart';

import '../actions.dart';
import '../api.dart';
import '../models.dart';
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
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context))),
        body: ListView(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                      header: true,
                      child: Text(cleanupTitle(widget.items.length),
                          style: context.text.headlineMedium)),
                  const SizedBox(height: 6),
                  Text(
                      'Archived cards stay searchable. They just stop coming up in Today.',
                      style: context.text.bodyLarge
                          ?.copyWith(color: c.onSurfaceVariant)),
                ]),
          ),
          for (final i in widget.items)
            CardRow(
              key: ValueKey(i.id),
              item: i,
              date: 'saved',
              onTap: () => setState(() =>
                  _ticked.contains(i.id) ? _ticked.remove(i.id) : _ticked.add(i.id)),
              trailing: Checkbox(
                value: _ticked.contains(i.id),
                onChanged: (v) => setState(() =>
                    v == true ? _ticked.add(i.id) : _ticked.remove(i.id)),
              ),
            ),
        ]),
        bottomNavigationBar: Material(
          color: c.surfaceContainer,
          shape: Border(top: BorderSide(color: c.outlineVariant)),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
              child: Row(children: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Not now')),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                    onPressed: () async {
                      final nav = Navigator.of(context);
                      await _answer(_ticked.toList());
                      nav.pop();
                    },
                    icon: n == 0
                        ? const SizedBox.shrink()
                        : const Icon(Icons.archive_outlined, size: 20),
                    label: Text(n == 0 ? 'Keep them all' : 'Archive $n'),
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
