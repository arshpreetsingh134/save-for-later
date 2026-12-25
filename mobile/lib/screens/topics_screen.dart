import 'package:material_ui/material_ui.dart';

import '../actions.dart';
import '../api.dart';
import '../cache.dart';
import '../hub.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import '../words.dart';
import 'card_screen.dart';
import 'search_screen.dart';

/// D2: the list of topics, shown inside Library when Topics is chosen.
class TopicsList extends StatefulWidget {
  const TopicsList({super.key});

  @override
  State<TopicsList> createState() => _TopicsListState();
}

class _TopicsListState extends State<TopicsList> {
  List<Topic>? _topics;
  List<CollectionRef> _collections = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final stored = await Cache.topics();
    if (mounted && stored.isNotEmpty) setState(() => _topics = stored);
    try {
      final api = Api();
      final topics = await api.topics();
      final cols = await api.collections();
      await Cache.setTopics(topics);
      if (mounted) {
        setState(() {
          _topics = topics;
          _collections = cols;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _topics ??= []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final topics = _topics;
    final now = DateTime.now();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
        child: Text(
            'Your server files each card under one topic. Nothing for you to sort.',
            style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
      ),
      if (_collections.isNotEmpty)
        _row(
          tile: Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                  color: c.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.folder_outlined, color: c.onSurfaceVariant)),
          title: 'Collections',
          line:
              '${_collections.length} ${_collections.length == 1 ? 'collection' : 'collections'}',
          onTap: () async {
            await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const CollectionsScreen()));
            _load();
          },
        ),
      if (topics == null)
        const Bars(rows: 4)
      else if (topics.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 30, 20, 0),
          child: Text('No topics yet. They appear as cards are made.',
              style: t.bodyLarge?.copyWith(color: c.onSurfaceVariant)),
        ),
      for (final topic in topics ?? <Topic>[])
        _row(
          title: topicName(topic.name),
          line:
              '${topic.count} ${topic.count == 1 ? 'card' : 'cards'}${topic.lastSavedAt == null ? '' : ', last saved ${when(topic.lastSavedAt!, now)}'}',
          thumbs: topic.thumbs,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => TopicScreen(topic: topic.name))),
        ),
    ]);
  }

  Widget _row(
      {Widget? tile,
      required String title,
      required String line,
      List<String> thumbs = const [],
      required VoidCallback onTap}) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
          child: Row(children: [
            if (tile != null) ...[tile, const SizedBox(width: 14)],
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title,
                        style: context.text.titleMedium?.copyWith(fontSize: 18)),
                    const SizedBox(height: 2),
                    Text(line,
                        style: context.text.bodySmall
                            ?.copyWith(color: c.onSurfaceVariant)),
                  ]),
            ),
            if (thumbs.isNotEmpty)
              SizedBox(
                width: 38.0 + 24 * (thumbs.length - 1),
                height: 42,
                child: Stack(children: [
                  for (final (k, id) in thumbs.indexed)
                    Positioned(
                      left: 24.0 * k,
                      child: Container(
                        decoration: BoxDecoration(
                            border: Border.all(color: c.surface, width: 2),
                            borderRadius: BorderRadius.circular(11)),
                        child: Pic(assetId: id, width: 38, height: 38, corner: 9),
                      ),
                    ),
                ]),
              )
            else
              Icon(Icons.chevron_right, size: 20, color: c.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}

/// D3, and one collection: a name, a count, and its cards, newest first.
class TopicScreen extends StatefulWidget {
  final String? topic;
  final CollectionRef? collection;
  const TopicScreen({super.key, this.topic, this.collection})
      : assert(topic != null || collection != null);

  @override
  State<TopicScreen> createState() => _TopicScreenState();
}

class _TopicScreenState extends State<TopicScreen> {
  final _api = Api();
  List<Item>? _items;
  String? _error;
  bool _canSearchHere = false;
  late String _name = widget.collection?.name ?? topicName(widget.topic!);

  @override
  void initState() {
    super.initState();
    Hub.i.addListener(_changed);
    _load();
  }

  @override
  void dispose() {
    Hub.i.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    try {
      List<Item> items;
      final col = widget.collection;
      if (col != null) {
        // Archived cards are listed too: they were put here by hand.
        final any = await _api.listItems(collection: col.id, state: 'any', limit: 100);
        final archived =
            await _api.listItems(collection: col.id, state: 'archived', limit: 100);
        final seen = <String>{};
        items = [...any.items, ...archived.items].where((i) => seen.add(i.id)).toList()
          ..sort((a, b) =>
              (b.savedAt ?? DateTime(0)).compareTo(a.savedAt ?? DateTime(0)));
      } else {
        final byTopic = await _api.hasTopics();
        _canSearchHere = byTopic;
        items = (await _api.listItems(
                topic: byTopic ? widget.topic : null,
                tag: byTopic ? null : widget.topic,
                limit: 100))
            .items;
      }
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = netError(e));
    }
  }

  Future<void> _rename() async {
    final field = TextEditingController(text: _name);
    String? problem;
    final name = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Rename collection'),
          content: TextField(
            controller: field,
            autofocus: true,
            decoration: InputDecoration(errorText: problem),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
            TextButton(
                onPressed: () async {
                  final n = field.text.trim();
                  try {
                    await _api.renameCollection(widget.collection!.id, n);
                    if (c.mounted) Navigator.pop(c, n);
                  } catch (e) {
                    set(() => problem = statusOf(e) == 409
                        ? 'You already have a collection with that name.'
                        : netError(e));
                  }
                },
                child: const Text('Rename')),
          ],
        ),
      ),
    );
    if (name != null && mounted) setState(() => _name = name);
  }

  Future<void> _deleteCollection() async {
    final n = _items?.length ?? 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this collection?'),
        content: Text(n == 1
            ? 'The card in it stays in your library.'
            : 'The $n cards in it stay in your library.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep it')),
          TextButton(
              style: TextButton.styleFrom(foregroundColor: c.colors.error),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.deleteCollection(widget.collection!.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      say(netError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final items = _items?.map(Hub.i.overlay).toList();
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
            tooltip: widget.collection == null ? 'Back to topics' : 'Back',
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context)),
        actions: [
          if (widget.collection != null)
            PopupMenuButton<String>(
              tooltip: 'More actions',
              onSelected: (v) => v == 'rename' ? _rename() : _deleteCollection(),
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(
                    value: 'delete',
                    child: Text('Delete collection',
                        style: TextStyle(color: c.error))),
              ],
            ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(_name, style: t.headlineMedium)),
            if (items != null)
              Text('${items.length} ${items.length == 1 ? 'card' : 'cards'}',
                  style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
          ]),
        ),
        if (_canSearchHere && widget.topic != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Material(
              color: c.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(26),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => SearchScreen(topic: widget.topic))),
                child: SizedBox(
                  height: 52,
                  child: Row(children: [
                    const SizedBox(width: 16),
                    Icon(Icons.search, size: 22, color: c.onSurfaceVariant),
                    const SizedBox(width: 12),
                    Text('Search or ask in $_name',
                        style: t.bodyLarge?.copyWith(color: c.onSurfaceVariant)),
                  ]),
                ),
              ),
            ),
          ),
        if (items == null)
          _error != null
              ? Padding(
                  padding: const EdgeInsets.only(top: 40),
                  child: Centered(title: _error!, actions: [
                    FilledButton.tonal(
                        onPressed: _load, child: const Text('Try again'))
                  ]))
              : const Bars(rows: 4)
        else if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 40),
            child: Centered(
                title: widget.collection != null
                    ? 'Nothing in this collection yet'
                    : 'No cards here',
                body: widget.collection != null
                    ? 'Open a card, tap More, then Add to a collection.'
                    : null),
          ),
        for (final i in items ?? <Item>[])
          CardRow(
            key: ValueKey(i.id),
            item: i,
            date: 'list',
            showState: true,
            onTap: () async {
              await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => CardScreen(item: i)));
              if (widget.collection != null) _load();
            },
          ),
      ]),
    );
  }
}

/// The list of collections. Reached only from Library, Topics.
class CollectionsScreen extends StatefulWidget {
  const CollectionsScreen({super.key});

  @override
  State<CollectionsScreen> createState() => _CollectionsScreenState();
}

class _CollectionsScreenState extends State<CollectionsScreen> {
  List<CollectionRef>? _list;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await Api().collections();
      if (mounted) setState(() => _list = list);
    } catch (e) {
      if (mounted) setState(() => _list ??= []);
      say(netError(e));
    }
  }

  Future<void> _create() async {
    final field = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('New collection'),
        content: TextField(
            controller: field,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Name')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, field.text.trim()),
              child: const Text('Create')),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      await Api().createCollection(name);
      _load();
    } catch (e) {
      say(netError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final list = _list;
    return Scaffold(
      appBar: AppBar(title: const Text('Collections'), actions: [
        IconButton(
            tooltip: 'New collection',
            icon: const Icon(Icons.add),
            onPressed: _create),
      ]),
      body: list == null
          ? const Bars(rows: 3)
          : list.isEmpty
              ? const Center(
                  child: Centered(
                      title: 'No collections yet',
                      body: 'Open a card, tap More, then Add to a collection.'))
              : ListView(children: [
                  for (final col in list)
                    InkWell(
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => TopicScreen(collection: col)));
                        _load();
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 72),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 9),
                          child: Row(children: [
                            Container(
                                width: 54,
                                height: 54,
                                decoration: BoxDecoration(
                                    color: c.surfaceContainerHigh,
                                    borderRadius: BorderRadius.circular(12)),
                                child: Icon(Icons.folder_outlined,
                                    color: c.onSurfaceVariant)),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(col.name,
                                        style: context.text.titleMedium),
                                    Text(
                                        '${col.count ?? 0} ${col.count == 1 ? 'card' : 'cards'}',
                                        style: context.text.bodySmall?.copyWith(
                                            color: c.onSurfaceVariant)),
                                  ]),
                            ),
                            Icon(Icons.chevron_right,
                                size: 20, color: c.onSurfaceVariant),
                          ]),
                        ),
                      ),
                    ),
                ]),
    );
  }
}

/// "Add to a collection": one tap adds or takes out, and closes.
Future<void> showCollectionSheet(BuildContext context, Item item) async {
  final api = Api();
  List<CollectionRef>? list;
  String? problem;
  try {
    list = await api.collections();
  } catch (_) {
    problem = 'Collections need your server. Try again when it’s back.';
  }
  if (!context.mounted) return;
  final inIds = item.collections.map((c) => c.id).toSet();
  var naming = list != null && list.isEmpty;
  final field = TextEditingController();

  Future<void> add(CollectionRef col, BuildContext sheet) async {
    Navigator.pop(sheet);
    try {
      Hub.i.learn(await api.addToCollection(col.id, item.id));
      say('${item.short}: added to ${col.name}', action: 'Undo', onAction: () async {
        try {
          Hub.i.learn(await api.removeFromCollection(col.id, item.id));
        } catch (_) {}
      });
    } catch (e) {
      say(netError(e));
    }
  }

  Future<void> takeOut(CollectionRef col, BuildContext sheet) async {
    Navigator.pop(sheet);
    try {
      Hub.i.learn(await api.removeFromCollection(col.id, item.id));
      say('${item.short}: removed from ${col.name}', action: 'Undo',
          onAction: () async {
        try {
          Hub.i.learn(await api.addToCollection(col.id, item.id));
        } catch (_) {}
      });
    } catch (e) {
      say(netError(e));
    }
  }

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      final cs = c.colors;
      final t = c.text;
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom + 8),
          child: SingleChildScrollView(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                              header: true,
                              child: Text('Add to a collection',
                                  style: t.titleLarge)),
                          const SizedBox(height: 2),
                          Text(problem ?? 'It stays in Library too.',
                              style: t.bodyMedium
                                  ?.copyWith(color: cs.onSurfaceVariant)),
                        ]),
                  ),
                  for (final col in list ?? <CollectionRef>[])
                    InkWell(
                      onTap: () => inIds.contains(col.id)
                          ? takeOut(col, c)
                          : add(col, c),
                      child: SizedBox(
                        height: 56,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Row(children: [
                            Icon(Icons.folder_outlined,
                                size: 22, color: cs.onSurfaceVariant),
                            const SizedBox(width: 14),
                            Expanded(
                                child: Text(col.name, style: t.bodyLarge)),
                            Text(
                                '${col.count ?? 0} ${col.count == 1 ? 'card' : 'cards'}',
                                style: t.bodySmall
                                    ?.copyWith(color: cs.onSurfaceVariant)),
                            if (inIds.contains(col.id)) ...[
                              const SizedBox(width: 10),
                              Icon(Icons.check, size: 20, color: cs.primary),
                            ],
                          ]),
                        ),
                      ),
                    ),
                  if (list != null && !naming)
                    InkWell(
                      onTap: () => set(() => naming = true),
                      child: SizedBox(
                        height: 56,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Row(children: [
                            Icon(Icons.add, size: 22, color: cs.onSurfaceVariant),
                            const SizedBox(width: 14),
                            Text('New collection', style: t.bodyLarge),
                          ]),
                        ),
                      ),
                    ),
                  if (list != null && naming)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 8),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Name', style: t.labelLarge),
                            const SizedBox(height: 6),
                            TextField(
                                controller: field,
                                autofocus: true,
                                textCapitalization:
                                    TextCapitalization.sentences),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: () async {
                                  final name = field.text.trim();
                                  if (name.isEmpty) return;
                                  try {
                                    final col =
                                        await api.createCollection(name);
                                    if (c.mounted) await add(col, c);
                                  } catch (e) {
                                    say(netError(e));
                                  }
                                },
                                child: const Text('Create and add'),
                              ),
                            ),
                          ]),
                    ),
                ]),
          ),
        ),
      );
    }),
  );
}

/// C12: "Topics for this card". Returns the new list, or null if closed.
Future<List<String>?> showTopicsSheet(BuildContext context, Item item) async {
  final tags = [...item.tags];
  final field = TextEditingController();
  List<String> known = (await Cache.topics()).map((t) => t.name).toList();
  if (!context.mounted) return null;
  return showModalBottomSheet<List<String>>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      final t = c.text;
      final cs = c.colors;
      final typed = field.text.trim().toLowerCase();
      final matches = typed.isEmpty
          ? <String>[]
          : known
              .where((k) => k.toLowerCase().contains(typed) && !tags.contains(k))
              .take(5)
              .toList();
      void add(String name) => set(() {
            if (name.isNotEmpty && !tags.contains(name)) tags.add(name);
            field.clear();
          });
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              24, 0, 24, MediaQuery.viewInsetsOf(c).bottom + 8),
          child: SingleChildScrollView(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                      header: true,
                      child: Text('Topics for this card', style: t.titleLarge)),
                  const SizedBox(height: 2),
                  Text('In Library it’s filed under the one you use most.',
                      style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, children: [
                    for (final tag in tags)
                      InputChip(
                        label: Text(topicName(tag)),
                        deleteButtonTooltipMessage: 'Remove ${topicName(tag)}',
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        onDeleted: () => set(() => tags.remove(tag)),
                      ),
                  ]),
                  const SizedBox(height: 12),
                  Text('Add a topic', style: t.labelLarge),
                  const SizedBox(height: 6),
                  TextField(
                    controller: field,
                    onChanged: (_) => set(() {}),
                    onSubmitted: (v) => add(v.trim().toLowerCase()),
                  ),
                  Wrap(spacing: 8, children: [
                    for (final m in matches)
                      ActionChip(
                          label: Text(topicName(m)), onPressed: () => add(m)),
                    if (matches.isEmpty && typed.isNotEmpty)
                      ActionChip(
                          avatar: const Icon(Icons.add, size: 18),
                          label: Text('New topic “$typed”'),
                          onPressed: () => add(typed)),
                  ]),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                        onPressed: () => Navigator.pop(c, tags),
                        child: const Text('Save')),
                  ),
                ]),
          ),
        ),
      );
    }),
  );
}
