import 'package:material_ui/material_ui.dart';

import '../actions.dart';
import '../api.dart';
import '../cache.dart';
import '../cover.dart';
import '../hub.dart';
import '../ink.dart';
import '../models.dart';
import '../motion.dart';
import '../open.dart';
import '../parts.dart';
import '../theme.dart';
import '../widgets.dart';
import '../words.dart';
import 'search_screen.dart';

String _cards(int n) => n == 1 ? '1 card' : '$n cards';

/// A folder on a quiet tile, where a collection has no cover of its own.
class _FolderTile extends StatelessWidget {
  const _FolderTile();

  @override
  Widget build(BuildContext context) => Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
          color: context.colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(Corners.tile)),
      child: Icon(Icons.folder_outlined, color: context.colors.onSurfaceVariant));
}

/// A row that leads somewhere: a tile, a title, a line, a chevron.
class _LinkRow extends StatelessWidget {
  final Widget tile;
  final String title;
  final String line;
  final VoidCallback onTap;
  const _LinkRow(
      {required this.tile,
      required this.title,
      required this.line,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 76),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(children: [
            ExcludeSemantics(child: tile),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleMedium),
                    const SizedBox(height: 4),
                    Text(line,
                        style: context.text.bodySmall?.tnum
                            .copyWith(color: c.onSurfaceVariant)),
                  ]),
            ),
            Icon(Icons.chevron_right_rounded, size: 20, color: c.outline),
          ]),
        ),
      ),
    );
  }
}

/// D2: the topics, shown inside Library when Topics is chosen. Each topic is
/// a tile with a cover of its own colour; the cards filed under it show as
/// small prints in the corner.
class TopicsList extends StatefulWidget {
  /// Asks the list to fetch the topics again, each time it changes (the
  /// Library's pull to refresh).
  final Listenable? reload;
  const TopicsList({super.key, this.reload});

  @override
  State<TopicsList> createState() => _TopicsListState();
}

class _TopicsListState extends State<TopicsList> {
  List<Topic>? _topics;
  List<CollectionRef> _collections = [];

  @override
  void initState() {
    super.initState();
    widget.reload?.addListener(_load);
    _load();
  }

  @override
  void didUpdateWidget(TopicsList old) {
    super.didUpdateWidget(old);
    if (old.reload != widget.reload) {
      old.reload?.removeListener(_load);
      widget.reload?.addListener(_load);
    }
  }

  @override
  void dispose() {
    widget.reload?.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final stored = await Cache.topics();
    if (mounted && stored.isNotEmpty && _topics == null) {
      setState(() => _topics = stored);
    }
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
    // One wide tile to a row once the text is large; two otherwise.
    final columns = largeText(context) ? 1 : 2;

    Widget grid(int count, Widget Function(int) tile) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(children: [
            for (var r = 0; r < count; r += columns)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var k = r; k < r + columns; k++) ...[
                        if (k > r) const SizedBox(width: 14),
                        Expanded(
                            child: k < count ? tile(k) : const SizedBox.shrink()),
                      ],
                    ]),
              ),
          ]),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
        child: Text(
            'Your server files each card under one topic. Nothing for you to sort.',
            style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
      ),
      if (_collections.isNotEmpty)
        _LinkRow(
          tile: const _FolderTile(),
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
        Breathing(
          child: grid(
            4,
            (_) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                      aspectRatio: columns == 1 ? 16 / 7 : 4 / 3,
                      child: const Bone(height: 0, radius: Corners.small)),
                  const SizedBox(height: 10),
                  const Bone(height: 16, width: 96),
                  const SizedBox(height: 6),
                  const Bone(height: 12, width: 56, radius: 6),
                ]),
          ),
        )
      else if (topics.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 40),
          child: Center(
            child: Centered(
                art: Art.emptyLibrary,
                title: 'No topics yet',
                body: 'They appear as cards are made.'),
          ),
        )
      else
        grid(
          topics.length,
          (k) => Appear(
            index: k,
            child: _TopicTile(
              topic: topics[k],
              wide: columns == 1,
              spoken:
                  '${topicName(topics[k].name)}, ${_cards(topics[k].count)}${topics[k].lastSavedAt == null ? '' : ', last saved ${when(topics[k].lastSavedAt!, now)}'}',
            ),
          ),
        ),
    ]);
  }
}

/// One topic: its cover, with up to three of its cards' pictures laid on it
/// like prints, then its name and how many cards it holds.
class _TopicTile extends StatelessWidget {
  final Topic topic;
  final bool wide;

  /// What TalkBack says: "Careers, 5 cards, last saved today".
  final String spoken;
  const _TopicTile({required this.topic, required this.wide, required this.spoken});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final thumbs = topic.thumbs.take(3).toList();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hue = Cover.hueOf('topic:${topic.name}', 'article', topic.name);
    void open() => Navigator.of(context).push(ExpandRoute<void>(
        builder: (_) => TopicScreen(topic: topic.name),
        source: context,
        radius: Corners.small));
    return Semantics(
      button: true,
      label: spoken,
      excludeSemantics: true,
      onTap: open,
      child: Pressable(
        onTap: open,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: wide ? 16 / 7 : 4 / 3,
            child: Stack(fit: StackFit.expand, children: [
              Cover(
                  id: 'topic:${topic.name}',
                  kind: 'article',
                  topic: topic.name,
                  glyph: false,
                  radius: Corners.small),
              // The topic's first letter, set quietly into the cover.
              Positioned(
                left: 16,
                bottom: 8,
                child: Text(
                  topicName(topic.name).characters.first,
                  textScaler: TextScaler.noScaling,
                  style: context.text.displaySmall?.copyWith(
                      fontSize: 44,
                      height: 1.1,
                      color: HSLColor.fromAHSL(
                              dark ? 0.55 : 0.5, hue, dark ? 0.35 : 0.45, dark ? 0.86 : 0.3)
                          .toColor()),
                ),
              ),
              if (thumbs.isNotEmpty)
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: SizedBox(
                    width: 44.0 + 22 * (thumbs.length - 1),
                    height: 44,
                    child: Stack(children: [
                      for (final (k, id) in thumbs.indexed)
                        Positioned(
                          left: 22.0 * k,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                                color: context.sfl.card,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: context.sfl.lift),
                            child: Pic(assetId: id, width: 40, height: 40, corner: 10),
                          ),
                        ),
                    ]),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 10),
          Text(topicName(topic.name),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleMedium),
          const SizedBox(height: 2),
          Text(_cards(topic.count),
              style: context.text.bodySmall?.tnum
                  .copyWith(color: c.onSurfaceVariant)),
        ]),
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
  bool _arriving = true;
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
        // A card's chips list every topic it touches, not only the one it is
        // filed under. For those, show the cards that carry the word.
        if (byTopic && items.isEmpty) {
          items = (await _api.listItems(tag: widget.topic, limit: 100)).items;
          _canSearchHere = false;
        }
      }
      if (mounted) {
        // Only the rows of the first answer come in one after another.
        if (_items == null) {
          Future.delayed(
              const Duration(milliseconds: 700), () => _arriving = false);
        }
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
    final col = widget.collection;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
            tooltip: col == null ? 'Back to topics' : 'Back',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.pop(context)),
        actions: [
          if (col != null)
            PopupMenuButton<String>(
              tooltip: 'More actions',
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (v) => v == 'rename' ? _rename() : _deleteCollection(),
              itemBuilder: (_) => [
                const PopupMenuItem(
                    value: 'rename', height: 52, child: Text('Rename')),
                PopupMenuItem(
                    value: 'delete',
                    height: 52,
                    child: Text('Delete collection',
                        style: TextStyle(color: c.error))),
              ],
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
            // The same cover as the tile this page grew out of.
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: SizedBox(
                height: 112,
                child: Cover(
                    id: col == null ? 'topic:${widget.topic}' : 'collection:${col.id}',
                    kind: 'article',
                    topic: col == null ? widget.topic : col.name,
                    glyph: false,
                    radius: Corners.card),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                        header: true,
                        child: Text(_name, style: t.headlineMedium)),
                    if (items != null) ...[
                      const SizedBox(height: 4),
                      Text(_cards(items.length),
                          style: t.bodyMedium?.tnum
                              .copyWith(color: c.onSurfaceVariant)),
                    ],
                  ]),
            ),
            if (_canSearchHere && widget.topic != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Semantics(
                  button: true,
                  child: Material(
                    color: c.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(Corners.button),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => SearchScreen(topic: widget.topic))),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 52),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          child: Row(children: [
                            Icon(Icons.search_rounded,
                                size: 22, color: c.onSurfaceVariant),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text('Search or ask in $_name',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.bodyLarge
                                      ?.copyWith(color: c.onSurfaceVariant)),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (items == null)
              _error != null
                  ? Padding(
                      padding: const EdgeInsets.only(top: 32),
                      child: Centered(art: Art.offline, title: _error!, actions: [
                        FilledButton.tonal(
                            onPressed: _load, child: const Text('Try again'))
                      ]))
                  : const Bars(rows: 5)
            else if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 32),
                child: Centered(
                    art: Art.emptyLibrary,
                    title: col != null
                        ? 'Nothing in this collection yet'
                        : 'No cards here',
                    body: col != null
                        ? 'Open a card, tap More, then Add to a collection.'
                        : null),
              ),
            for (final (k, i) in (items ?? <Item>[]).indexed)
              _Arrive(
                key: ValueKey(i.id),
                animate: _arriving,
                index: k,
                child: CardRow(
                  item: i,
                  date: 'list',
                  showState: true,
                  onOpen: (row) async {
                    await openCard(row, item: i, from: row);
                    if (col != null) _load();
                  },
                ),
              ),
          ]),
        ),
      ),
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
  bool _arriving = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await Api().collections();
      if (_list == null) {
        Future.delayed(
            const Duration(milliseconds: 700), () => _arriving = false);
      }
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
    final list = _list;
    return Scaffold(
      appBar: AppBar(title: const Text('Collections'), actions: [
        IconButton(
            tooltip: 'New collection',
            icon: const Icon(Icons.add_rounded),
            onPressed: _create),
      ]),
      body: list == null
          ? const Bars(rows: 3)
          : list.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Centered(
                        art: Art.emptyLibrary,
                        title: 'No collections yet',
                        body: 'Open a card, tap More, then Add to a collection.',
                        actions: [
                          FilledButton.tonal(
                              onPressed: _create,
                              child: const Text('New collection')),
                        ]),
                  ),
                )
              : ListView(padding: const EdgeInsets.only(bottom: 24), children: [
                  for (final (k, col) in list.indexed)
                    _Arrive(
                      key: ValueKey(col.id),
                      animate: _arriving,
                      index: k,
                      child: _LinkRow(
                        tile: SizedBox(
                          width: 56,
                          height: 56,
                          child: Stack(fit: StackFit.expand, children: [
                            Cover(
                                id: 'collection:${col.id}',
                                kind: 'article',
                                topic: col.name,
                                glyph: false,
                                radius: Corners.tile),
                            Icon(Icons.folder_outlined,
                                size: 22,
                                color: Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? const Color(0xCCFFFFFF)
                                    : const Color(0xB31C1917)),
                          ]),
                        ),
                        title: col.name,
                        line: _cards(col.count ?? 0),
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => TopicScreen(collection: col)));
                          _load();
                        },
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
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 56),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 8),
                          child: Row(children: [
                            Icon(Icons.folder_outlined,
                                size: 22, color: cs.onSurfaceVariant),
                            const SizedBox(width: 14),
                            Expanded(
                                child: Text(col.name, style: t.bodyLarge)),
                            Text(_cards(col.count ?? 0),
                                style: t.bodySmall?.tnum
                                    .copyWith(color: cs.onSurfaceVariant)),
                            if (inIds.contains(col.id)) ...[
                              const SizedBox(width: 10),
                              Semantics(
                                  label: 'In this collection',
                                  child: InkCheck(size: 20, color: cs.primary)),
                            ],
                          ]),
                        ),
                      ),
                    ),
                  if (list != null && !naming)
                    InkWell(
                      onTap: () => set(() => naming = true),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 56),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 8),
                          child: Row(children: [
                            Icon(Icons.add_rounded, size: 22, color: cs.primary),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text('New collection',
                                  style: t.bodyLarge?.copyWith(color: cs.primary)),
                            ),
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
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 2, children: [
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
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 2, children: [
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
