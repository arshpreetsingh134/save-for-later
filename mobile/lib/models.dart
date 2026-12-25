/// Data returned by the backend. Field names follow the REST contract.
/// Every [Item] keeps the JSON it was made from, so it can be stored on the
/// phone and changed in place before the server confirms.
library;

import 'words.dart';

DateTime? _date(dynamic v) =>
    v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;

/// A day without a time ("2027-01-01"), read as that local day.
DateTime? _day(dynamic v) {
  if (v is! String || v.length < 10) return null;
  final p = v.substring(0, 10).split('-').map(int.tryParse).toList();
  if (p.length != 3 || p.contains(null)) return null;
  return DateTime(p[0]!, p[1]!, p[2]!);
}

String dayString(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Where a point or step came from.
class Src {
  final String kind;
  final int? n;
  final int? tMs;
  final String? assetId;
  final String? quote;
  final String? contentLabel;
  Src({required this.kind, this.n, this.tMs, this.assetId, this.quote, this.contentLabel});

  static Src? fromJson(dynamic j) {
    if (j is! Map) return null;
    final kind = j['kind'];
    if (kind is! String) return null;
    return Src(
      kind: kind,
      n: (j['n'] as num?)?.toInt(),
      tMs: (j['t_ms'] as num?)?.toInt(),
      assetId: j['asset_id'] as String?,
      quote: j['quote'] as String?,
      contentLabel: j['content_label'] as String?,
    );
  }
}

class KeyPoint {
  final String text;
  final int? tMs;
  final Src? src;
  KeyPoint(this.text, this.tMs, this.src);

  factory KeyPoint.fromJson(dynamic j) {
    if (j is String) return KeyPoint(j, null, null);
    final m = j as Map<String, dynamic>;
    final t = (m['t_ms'] as num?)?.toInt();
    // An older server sends no src: a time is then the only evidence.
    final src = Src.fromJson(m['src']) ??
        (t != null && t > 0 ? Src(kind: 'time', tMs: t) : null);
    return KeyPoint('${m['text'] ?? ''}', t, src);
  }
}

class CardData {
  final String gist;
  final List<KeyPoint> keyPoints;
  final List<String> steps;
  final List<Src?> stepSrc;
  final String? shortTitle;
  final String? question;
  final int readTimeS;
  final bool lowConfidence;

  CardData({
    required this.gist,
    required this.keyPoints,
    required this.steps,
    required this.stepSrc,
    required this.shortTitle,
    required this.question,
    required this.readTimeS,
    required this.lowConfidence,
  });

  factory CardData.fromJson(Map<String, dynamic> j) {
    final steps = ((j['steps'] as List?) ?? []).map((e) => '$e').toList();
    final raw = (j['step_src'] as List?) ?? const [];
    return CardData(
      gist: '${j['gist'] ?? ''}',
      keyPoints:
          ((j['key_points'] as List?) ?? []).map(KeyPoint.fromJson).toList(),
      steps: steps,
      stepSrc: [
        for (var i = 0; i < steps.length; i++)
          i < raw.length ? Src.fromJson(raw[i]) : null
      ],
      shortTitle: j['short_title'] as String?,
      question: j['question'] as String?,
      readTimeS: (j['read_time_s'] as num?)?.toInt() ?? 0,
      lowConfidence: j['low_confidence'] == true,
    );
  }
}

class ContentPart {
  final String kind;
  final String text;
  final int position;
  final int? startMs;
  final String label;
  ContentPart(this.kind, this.text, this.position, this.startMs, this.label);

  factory ContentPart.fromJson(Map<String, dynamic> j) {
    final kind = '${j['kind'] ?? 'body'}';
    return ContentPart(
      kind,
      '${j['text'] ?? ''}',
      (j['position'] as num?)?.toInt() ?? 0,
      (j['start_ms'] as num?)?.toInt(),
      (j['label'] as String?)?.trim().isNotEmpty == true
          ? (j['label'] as String).trim()
          : kind.toUpperCase(),
    );
  }
}

class Asset {
  final String id;
  final String kind;
  final String? mime;
  final int position;
  final int? bytes;
  Asset(this.id, this.kind, this.mime, this.position, this.bytes);

  factory Asset.fromJson(Map<String, dynamic> j) => Asset(
        '${j['id']}',
        '${j['kind'] ?? ''}',
        j['mime'] as String?,
        (j['position'] as num?)?.toInt() ?? 0,
        (j['bytes'] as num?)?.toInt(),
      );
}

class CollectionRef {
  final String id;
  final String name;
  final int? count;
  CollectionRef(this.id, this.name, [this.count]);
  factory CollectionRef.fromJson(Map j) =>
      CollectionRef('${j['id']}', '${j['name']}', (j['count'] as num?)?.toInt());
}

class Job {
  final int attempts;
  final int maxAttempts;
  final DateTime? lastTriedAt;
  Job(this.attempts, this.maxAttempts, this.lastTriedAt);
}

class Item {
  /// The JSON this item was made from, kept for the phone's store.
  final Map<String, dynamic> raw;
  final String id;
  final String? sourceUrl;
  final String sourceType;
  final String status;
  final String? title;
  final String? author;
  final DateTime? savedAt;
  final DateTime? readAt;
  final DateTime? archivedAt;
  final DateTime? snoozedUntil;
  final DateTime? returnsOn;
  final DateTime? retryAt;
  final String? error;
  final String? thumbnailAssetId;
  final List<String> tags;
  final String? topic;
  final String? why;
  final int? durationS;
  final Job? job;
  final List<CollectionRef> collections;
  final CardData? card;
  final List<ContentPart> contents;
  final List<Asset> assets;
  final bool hasDetails;

  /// Passage that matched a search, as pieces with a flag. Null without it.
  final List<({String text, bool hit})>? match;

  Item._({
    required this.raw,
    required this.id,
    required this.sourceUrl,
    required this.sourceType,
    required this.status,
    required this.title,
    required this.author,
    required this.savedAt,
    required this.readAt,
    required this.archivedAt,
    required this.snoozedUntil,
    required this.returnsOn,
    required this.retryAt,
    required this.error,
    required this.thumbnailAssetId,
    required this.tags,
    required this.topic,
    required this.why,
    required this.durationS,
    required this.job,
    required this.collections,
    required this.card,
    required this.contents,
    required this.assets,
    required this.hasDetails,
    required this.match,
  });

  factory Item.fromJson(Map<String, dynamic> j) {
    final job = j['job'];
    final match = j['match'];
    final tags = ((j['tags'] as List?) ?? []).map((e) => '$e').toList();
    return Item._(
      raw: j,
      id: '${j['id']}',
      sourceUrl: j['source_url'] as String?,
      sourceType: '${j['source_type'] ?? 'article'}',
      status: '${j['status'] ?? 'queued'}',
      title: j['title'] as String?,
      author: j['author'] as String?,
      savedAt: _date(j['saved_at']),
      readAt: _date(j['read_at']),
      archivedAt: _date(j['archived_at']),
      snoozedUntil: _date(j['snoozed_until']),
      returnsOn: _day(j['returns_on']),
      retryAt: _date(j['retry_at']),
      error: j['error'] as String?,
      thumbnailAssetId: j['thumbnail_asset_id'] as String?,
      tags: tags,
      topic: (j['topic'] as String?) ?? (tags.isEmpty ? null : tags.first),
      why: j['why'] as String?,
      durationS: (j['duration_s'] as num?)?.toInt(),
      job: job is Map
          ? Job((job['attempts'] as num?)?.toInt() ?? 0,
              (job['max_attempts'] as num?)?.toInt() ?? 3,
              _date(job['last_tried_at']))
          : null,
      collections: ((j['collections'] as List?) ?? [])
          .whereType<Map>()
          .map(CollectionRef.fromJson)
          .toList(),
      card: j['card'] is Map<String, dynamic>
          ? CardData.fromJson(j['card'] as Map<String, dynamic>)
          : null,
      contents: ((j['contents'] as List?) ?? [])
          .map((e) => ContentPart.fromJson(e as Map<String, dynamic>))
          .toList(),
      assets: ((j['assets'] as List?) ?? [])
          .map((e) => Asset.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasDetails: j.containsKey('contents'),
      match: match is Map && match['parts'] is List
          ? [
              for (final p in match['parts'] as List)
                (text: '${p['text'] ?? ''}', hit: p['hit'] == true)
            ]
          : null,
    );
  }

  /// The same item with a change laid over it, as the server will answer once
  /// it has it: `read`, `archived`, `snooze_until`, `snooze_days: 0`, `tags`.
  Item withPatch(Map<String, dynamic> body) {
    final j = Map<String, dynamic>.from(raw);
    final now = DateTime.now().toIso8601String();
    if (body.containsKey('read')) j['read_at'] = body['read'] == true ? (j['read_at'] ?? now) : null;
    if (body.containsKey('archived')) {
      j['archived_at'] = body['archived'] == true ? (j['archived_at'] ?? now) : null;
    }
    if (body['snooze_days'] == 0) {
      j['snoozed_until'] = null;
      j['returns_on'] = null;
    }
    if (body['snooze_until'] is String) {
      j['returns_on'] = body['snooze_until'];
      j['snoozed_until'] = _day(body['snooze_until'])?.toIso8601String();
    }
    if (body['tags'] is List) j['tags'] = body['tags'];
    return Item.fromJson(j);
  }

  /// The list's copy with the details of [full] added, or the other way round.
  Item withDetailsFrom(Item full) => Item.fromJson({
        ...raw,
        'contents': full.raw['contents'],
        'assets': full.raw['assets'],
      });

  bool get isPending => status == 'queued' || status == 'processing';
  bool get isReady => status == 'ready';
  bool get needsCapture => status == 'needs_capture';
  bool get isFailed => status == 'failed';
  bool get isRead => readAt != null;
  bool get isArchived => archivedAt != null;

  /// The day a card put off with Later comes back, if that is still ahead.
  DateTime? get restingUntil {
    final d = returnsOn ?? snoozedUntil;
    if (d == null) return null;
    final today = dayOf(DateTime.now());
    return dayOf(d).isAfter(today) ? dayOf(d) : null;
  }

  bool get isResting => restingUntil != null;

  /// Done, Later and Archive all count on the tally.
  bool get isDealtWith => isRead || isArchived || isResting;

  /// Waiting for something that ends by itself, such as an Instagram pause.
  bool get waitsByItself =>
      needsCapture &&
      ((retryAt != null && retryAt!.isAfter(DateTime.now())) ||
          (error ?? '').toLowerCase().contains('paused until'));

  /// Needs screenshots, or couldn't be read.
  bool get needsYou => isFailed || (needsCapture && !waitsByItself);

  bool get isPost =>
      sourceType == 'instagram_post' ||
      sourceType == 'instagram_reel' ||
      sourceType == 'tweet';

  /// Something to show even before the card exists.
  String get displayTitle {
    if (title != null && title!.trim().isNotEmpty) return title!.trim();
    if (isPost || sourceType == 'youtube') return kindBeforeCard(sourceType);
    if (sourceUrl != null) {
      final u = Uri.tryParse(sourceUrl!);
      if (u != null && u.host.isNotEmpty) return u.host.replaceFirst('www.', '');
    }
    return kindBeforeCard(sourceType);
  }

  /// At most 28 characters, for messages and the notification.
  String get short => shortTitle(displayTitle, fromServer: card?.shortTitle);

  List<Part> get parts =>
      [for (final c in contents) (label: c.label, text: c.text)];
}

class ItemPage {
  final List<Item> items;
  final String? nextCursor;
  final int? total;
  ItemPage(this.items, this.nextCursor, [this.total]);
}

class Topic {
  final String name;
  final int count;
  final DateTime? lastSavedAt;
  final List<String> thumbs;
  Topic(this.name, this.count, [this.lastSavedAt, this.thumbs = const []]);

  Map<String, dynamic> toJson() => {
        'name': name,
        'count': count,
        'last_saved_at': lastSavedAt?.toIso8601String(),
        'thumbnail_asset_ids': thumbs,
      };
  factory Topic.fromJson(Map j) => Topic(
        '${j['name']}',
        (j['count'] as num?)?.toInt() ?? 0,
        _date(j['last_saved_at']),
        ((j['thumbnail_asset_ids'] as List?) ?? []).map((e) => '$e').toList(),
      );
}

class Citation {
  final int n;
  final String itemId;
  final String title;
  final String? sourceType;
  final DateTime? savedAt;
  final String? thumb;
  final String? quote;
  final String? passage;
  final String? contentLabel;
  final int? tMs;
  Citation.fromJson(Map c, int index)
      : n = (c['n'] as num?)?.toInt() ?? index + 1,
        itemId = '${c['item_id']}',
        title = '${c['title'] ?? 'Card'}',
        sourceType = c['source_type'] as String?,
        savedAt = _date(c['saved_at']),
        thumb = c['thumbnail_asset_id'] as String?,
        quote = c['quote'] as String?,
        passage = c['passage'] as String?,
        contentLabel = c['content_label'] as String?,
        tMs = (c['t_ms'] as num?)?.toInt();
}

class Answer {
  final String answer;
  final List<Citation> citations;
  final bool covered;
  Answer(this.answer, this.citations, this.covered);
}

class Health {
  final bool ok;
  final String? name;
  final int queueDepth;
  final bool? aiOk;
  final bool? igSignedIn;
  final DateTime? instagramPausedUntil;
  final int instagramFetchesToday;
  final int? igDailyCap;
  Health.fromJson(Map<String, dynamic> j)
      : ok = j['ok'] == true,
        name = j['name'] as String?,
        queueDepth = (j['queue_depth'] as num?)?.toInt() ?? 0,
        aiOk = j['ai_ok'] as bool?,
        igSignedIn = (j['instagram'] as Map?)?['signed_in'] as bool?,
        instagramPausedUntil = _date((j['instagram'] as Map?)?['paused_until']),
        instagramFetchesToday =
            ((j['instagram'] as Map?)?['fetches_today'] as num?)?.toInt() ?? 0,
        igDailyCap = ((j['instagram'] as Map?)?['daily_cap'] as num?)?.toInt();
}

class TodayBatch {
  final String date;
  final List<Item> items;
  final DateTime? nextReturn;
  final int nextReturnCount;
  TodayBatch(this.date, this.items, this.nextReturn, this.nextReturnCount);

  factory TodayBatch.fromJson(Map<String, dynamic> j) {
    final nr = j['next_return'];
    return TodayBatch(
      '${j['date'] ?? ''}',
      ((j['items'] as List?) ?? [])
          .map((e) => Item.fromJson(e as Map<String, dynamic>))
          .toList(),
      nr is Map ? _day(nr['date']) : null,
      nr is Map ? (nr['count'] as num?)?.toInt() ?? 0 : 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'date': date,
        'items': [for (final i in items) i.raw],
        'next_return': nextReturn == null
            ? null
            : {'date': dayString(nextReturn!), 'count': nextReturnCount},
      };
}
