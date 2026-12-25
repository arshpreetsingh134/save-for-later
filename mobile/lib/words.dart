/// Everything the app says that depends on data: counts, dates, short titles
/// and what went wrong. No Flutter imports, so it's easy to test and the
/// background task can use it too.
library;

const _days = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday' //
];
const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December'
];

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

/// Whole days from [a] to [b], safe across clock changes.
int daysBetween(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day)
    .difference(DateTime.utc(a.year, a.month, a.day))
    .inDays;

/// "1 January", with the year only when it isn't this year or the next month.
String longDate(DateTime d, DateTime now) {
  final near = daysBetween(now, d).abs() < 180;
  final base = '${d.day} ${_months[d.month - 1]}';
  return d.year == now.year || near ? base : '$base ${d.year}';
}

/// "Fri 1 January", used in messages.
String dayAndDate(DateTime d, DateTime now) =>
    '${_days[d.weekday - 1].substring(0, 3)} ${longDate(d, now)}';

/// "Fri 1 Jan", used in the Later sheet.
String shortDate(DateTime d) =>
    '${_days[d.weekday - 1].substring(0, 3)} ${d.day} ${_months[d.month - 1].substring(0, 3)}';

/// "Friday 25 December", under the heading on Today.
String todayLine(DateTime now) =>
    '${_days[now.weekday - 1]} ${now.day} ${_months[now.month - 1]}';

/// "8:30 am", or "08:30" when the phone uses the 24-hour clock.
String clock(DateTime t, {bool h24 = false}) {
  final m = t.minute.toString().padLeft(2, '0');
  if (h24) return '${t.hour.toString().padLeft(2, '0')}:$m';
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:$m ${t.hour < 12 ? 'am' : 'pm'}';
}

/// "today", "yesterday", "Tuesday", "5 November". For lists and topics.
String when(DateTime t, DateTime now) {
  final n = daysBetween(t, now);
  if (n <= 0) return 'today';
  if (n == 1) return 'yesterday';
  if (n < 7) return _days[t.weekday - 1];
  return longDate(t, now);
}

/// "saved yesterday", "saved on Tuesday", "from 5 November". For Today.
String savedPhrase(DateTime t, DateTime now) {
  final n = daysBetween(t, now);
  if (n >= 7) return 'from ${longDate(t, now)}';
  return n >= 2 ? 'saved on ${when(t, now)}' : 'saved ${when(t, now)}';
}

/// "today, 8:42 pm", "24 December, 9:12 pm".
String savedAt(DateTime t, DateTime now, {bool h24 = false}) =>
    '${daysBetween(t, now) < 2 ? when(t, now) : longDate(t, now)}, ${clock(t, h24: h24)}';

/// The time a card takes to read: "40 sec", "1 min", "2 min".
String readTime(int seconds) => seconds < 60
    ? '$seconds sec'
    : seconds < 90
        ? '1 min'
        : '${(seconds / 60).round()} min';

int _minutes(int seconds) => seconds <= 0 ? 1 : (seconds / 60).ceil();

/// "about 3 minutes", always rounded up.
String aboutMinutes(int seconds) {
  final m = _minutes(seconds);
  return m == 1 ? 'about 1 minute' : 'about $m minutes';
}

/// The heading on Today.
String todayHeading({required int total, required int done, required int secondsLeft}) {
  final left = total - done;
  if (left <= 0) return total == 5 ? 'That’s today’s five.' : 'That’s all for today.';
  if (total == 1) return '1 card, about a minute';
  if (done == 0) return '$total cards, ${aboutMinutes(secondsLeft)}';
  return left == 1 ? '1 left, about a minute' : '$left left, ${aboutMinutes(secondsLeft)}';
}

/// A title that fits in a notification or a message. The server's
/// `short_title` wins; otherwise cut at the last space.
String shortTitle(String title, {String? fromServer, int max = 28}) {
  final given = fromServer?.trim() ?? '';
  if (given.isNotEmpty && given.length <= max) return given;
  var t = title.replaceAll(RegExp(r'\s+'), ' ').trim();
  // A subtitle after a colon or dash is the first thing to go.
  final head = t.split(RegExp(r'\s[-–—|]\s|:\s')).first.trim();
  if (head.length >= 10) t = head;
  if (t.length <= max) return t;
  t = t.substring(0, max + 1);
  final cut = t.lastIndexOf(' ');
  t = t.substring(0, cut > max ~/ 2 ? cut : max);
  const weak = {'a', 'an', 'and', 'as', 'at', 'by', 'for', 'from', 'in', 'is', //
      'of', 'on', 'or', 'so', 'the', 'to', 'with'};
  var words = t.split(' ');
  while (words.length > 2 && weak.contains(words.last.toLowerCase())) {
    words = words.sublist(0, words.length - 1);
  }
  return words.join(' ').replaceAll(RegExp(r'[\s,;:.\-–—]+$'), '');
}

/// "Name (@handle)" → "Name".
String? plainAuthor(String? author) {
  final a = author?.replaceFirst(RegExp(r'\s*\(@[^)]*\)\s*$'), '').trim();
  return a == null || a.isEmpty ? null : a;
}

class LaterOption {
  final String label;
  final DateTime date;
  const LaterOption(this.label, this.date);
}

/// The rows of the Later sheet, in date order, each with a real date.
List<LaterOption> laterOptions(DateTime now) {
  final today = dayOf(now);
  DateTime plus(int n) => DateTime(today.year, today.month, today.day + n);
  final lastDay = DateTime(today.year, today.month + 2, 0).day;
  final month = DateTime(
      today.year, today.month + 1, today.day > lastDay ? lastDay : today.day);
  // The first Saturday that isn't today or tomorrow.
  var toSaturday = (DateTime.saturday - today.weekday) % 7;
  if (toSaturday < 2) toSaturday += 7;
  final list = [
    LaterOption('Tomorrow', plus(1)),
    LaterOption('In a week', plus(7)),
    if (toSaturday != 7)
      LaterOption(today.weekday < DateTime.friday ? 'This weekend' : 'Next weekend',
          plus(toSaturday)),
    LaterOption('In a month', month),
  ]..sort((a, b) => a.date.compareTo(b.date));
  return list;
}

enum Fix { addScreenshots, tryAgain, openOriginal, delete, settings }

class PlainError {
  final String text;
  final List<Fix> offers;
  const PlainError(this.text, this.offers);
}

/// The server's own words, turned into something a person can act on. Keep the
/// original for "What went wrong".
PlainError plainError(String? raw,
    {String sourceType = '', DateTime? now, DateTime? retryAt, bool h24 = false}) {
  final e = (raw ?? '').toLowerCase();
  final n = now ?? DateTime.now();
  if (e.contains('llm call failed')) {
    return const PlainError(
        'The AI that writes your cards isn’t answering. It may not be running on your server.',
        [Fix.tryAgain]);
  }
  if (e.contains('paused until')) {
    final at = retryAt ?? _pausedUntil(raw!);
    final wait = at == null
        ? 'Waiting until tomorrow.'
        : 'Waiting until ${clock(at, h24: h24)}${_dayWord(at, n)}.';
    return PlainError('$wait Instagram asked your server to slow down.',
        const [Fix.addScreenshots]);
  }
  if (e.contains('daily instagram limit')) {
    final cap = RegExp(r'limit of (\d+)').firstMatch(e)?.group(1);
    return PlainError(
        'Waiting until tomorrow. Your server has done its ${cap ?? ''} '
                'Instagram downloads for today.'
            .replaceAll('  ', ' '),
        const [Fix.addScreenshots]);
  }
  if (e.contains('no instagram cookies')) {
    return const PlainError(
        'Your server isn’t signed in to Instagram, so posts need screenshots.',
        [Fix.addScreenshots]);
  }
  if (e.contains('instagram download failed')) {
    return const PlainError('Instagram blocked the download.',
        [Fix.addScreenshots, Fix.tryAgain]);
  }
  if (e.contains('x download failed')) {
    return const PlainError(
        'X blocked the download.', [Fix.addScreenshots, Fix.tryAgain]);
  }
  if (e.contains('could not extract readable text') ||
      e.contains('401 unauthorized') ||
      e.contains('403 forbidden')) {
    return const PlainError(
        'Your server couldn’t read this page. It may need a login.',
        [Fix.openOriginal, Fix.addScreenshots, Fix.tryAgain]);
  }
  if (e.contains('no captions or description')) {
    return const PlainError(
        'This video has no captions and no clear speech.', [Fix.openOriginal]);
  }
  if (e.contains('nothing readable could be extracted')) {
    return const PlainError('There was no text to make a card from.',
        [Fix.openOriginal, Fix.delete]);
  }
  if (e.contains('404 not found') || e.contains('410 gone')) {
    return const PlainError(
        'This page is gone.', [Fix.openOriginal, Fix.delete]);
  }
  if (e.contains('timeout') || e.contains('timed out')) {
    return const PlainError('The site didn’t answer.', [Fix.tryAgain]);
  }
  return const PlainError(
      'Something went wrong on your server.', [Fix.tryAgain]);
}

/// Older servers only put the time in the text: "paused until 2026-12-26T03:00 UTC".
DateTime? _pausedUntil(String raw) {
  final m = RegExp(r'until (\d{4}-\d\d-\d\dT\d\d:\d\d)').firstMatch(raw);
  return m == null ? null : DateTime.tryParse('${m.group(1)}Z')?.toLocal();
}

String _dayWord(DateTime t, DateTime now) => switch (daysBetween(now, t)) {
      0 => ' today',
      1 => ' tomorrow',
      _ => ' on ${dayAndDate(t, now)}',
    };

/// What a saved thing is called in lists: "Article · 40 sec".
String kindLabel(String sourceType) => switch (sourceType) {
      'youtube' => 'YouTube',
      'video' => 'Video',
      'instagram_post' => 'Instagram',
      'instagram_reel' => 'Reel',
      'tweet' => 'X post',
      'pdf' => 'PDF',
      'image' => 'Screenshots',
      'note' => 'Note',
      _ => 'Article',
    };

/// The same, when it has no title yet: "Instagram post needs screenshots".
String kindBeforeCard(String sourceType) => switch (sourceType) {
      'youtube' => 'YouTube video',
      'instagram_post' => 'Instagram post',
      'instagram_reel' => 'Instagram reel',
      _ => kindLabel(sourceType),
    };

/// One row of `contents`: where the text came from, and the text.
typedef Part = ({String label, String text});

int _numbered(List<Part> parts, String noun) => parts
    .map((p) => RegExp('^$noun (\\d+)').firstMatch(p.label)?.group(1))
    .whereType<String>()
    .toSet()
    .length;

int wordCount(String text) => RegExp(r'\S+').allMatches(text).length;

int _wordsOnScreen(List<Part> parts) => parts
    .where((p) => p.label.contains('ON-SCREEN TEXT'))
    .fold(0, (n, p) => n + wordCount(p.text));

/// "the caption and 7 slides", for the line under a card's title. Null for
/// notes, and when there's nothing to name.
String? builtFrom(List<Part> parts, String sourceType) {
  if (sourceType == 'note') return null;
  bool has(String s) => parts.any((p) => p.label.contains(s));
  String many(int n, String one) => n == 1 ? '1 $one' : '$n ${one}s';
  final slides = _numbered(parts, 'SLIDE');
  final shots = _numbered(parts, 'SCREENSHOT');
  final pages = _numbered(parts, 'PAGE');
  final posts = _numbered(parts, 'POST');
  final pictures = _numbered(parts, 'ATTACHMENT') + _numbered(parts, 'IMAGE');
  final single = parts.any((p) => p.label == 'IMAGE');
  final onScreen = _wordsOnScreen(parts);
  final list = [
    if (parts.any((p) => p.label == 'CAPTION')) 'the caption',
    if (has('TRANSCRIPT')) 'the transcript',
    if (has('VIDEO DESCRIPTION')) 'the description',
    if (has('ARTICLE TEXT')) 'the article text',
    if (posts > 0) many(posts, 'post') else if (has('POST TEXT')) 'the post',
    if (slides > 0) many(slides, 'slide'),
    if (shots > 0) many(shots, 'screenshot'),
    if (pages > 0) many(pages, 'page'),
    if (pictures > 0) many(pictures, 'picture'),
    if (single) sourceType == 'image' ? '1 screenshot' : 'the picture',
    if (has('SPEECH')) 'the speech',
    if (onScreen > 0) onScreen < 10 ? 'a little on-screen text' : 'on-screen text',
  ];
  if (list.isEmpty) return null;
  // "the transcript and the description" → "the transcript and description"
  for (var i = list.length - 1; i > 0; i--) {
    if (list[i].startsWith('the ') && list[i - 1].startsWith('the ')) {
      list[i] = list[i].substring(4);
    }
  }
  return list.length == 1
      ? list.first
      : '${list.sublist(0, list.length - 1).join(', ')} and ${list.last}';
}

/// What to say in the yellow panel. The server only sends yes or no, so the
/// reason is read from what is missing.
String whyIncomplete(List<Part> parts, String sourceType) {
  bool has(String s) => parts.any((p) => p.label.contains(s));
  final caption = parts.any((p) => p.label == 'CAPTION');
  if ((sourceType == 'instagram_reel' || sourceType == 'video') &&
      !has('SPEECH') &&
      !has('SCREENSHOT')) {
    final n = _wordsOnScreen(parts);
    final what = sourceType == 'video' ? 'video' : 'reel';
    final screen = switch (n) {
      0 => 'and no words on screen',
      1 => 'and only one word on screen',
      < 30 => 'and only $n words on screen',
      _ => 'only words on screen',
    };
    return 'There is no speech in this $what, $screen.'
        '${caption && n < 30 ? ' Most of this comes from the caption.' : ''}';
  }
  if (sourceType == 'youtube' && !has('TRANSCRIPT')) {
    return 'The video has no captions and no clear speech. This comes from its description.';
  }
  if (has('ARTICLE TEXT') &&
      parts.firstWhere((p) => p.label == 'ARTICLE TEXT').text.length < 1000) {
    return 'Only the first part of the page could be read. The rest may need a login.';
  }
  if (sourceType == 'pdf') {
    final read = parts
        .map((p) => int.tryParse(RegExp(r'^PAGE (\d+)').firstMatch(p.label)?.group(1) ?? ''))
        .whereType<int>()
        .toSet();
    final last = read.isEmpty ? 0 : read.reduce((a, b) => a > b ? a : b);
    final missing = last - read.length;
    if (missing > 0) {
      return '$missing of $last pages had no text that could be read.';
    }
  }
  return 'Little of this one could be read, so points may be missing.';
}

/// Screenshots in the order they were taken. Names usually carry the time
/// (Screenshot_20261225_204210.jpg), or a number that goes up. If neither, the
/// order they arrived in is kept.
List<String> inOrderTaken(List<String> paths) {
  final time = RegExp(
      r'(20\d\d)[-_.]?(\d\d)[-_.]?(\d\d)[-_. ]?(\d\d)[-_.]?(\d\d)[-_.]?(\d\d)(?:[-_.]?(\d{3})(?!\d))?');
  String base(String p) =>
      p.split('/').last.replaceFirst(RegExp(r'\.[^.]*$'), '');
  List<String>? by(String? Function(String name) key) {
    final keyed = [
      for (final (i, p) in paths.indexed) (key(base(p)), i, p),
    ];
    if (keyed.any((k) => k.$1 == null)) return null;
    keyed.sort((a, b) {
      final c = a.$1!.compareTo(b.$1!);
      return c != 0 ? c : a.$2.compareTo(b.$2);
    });
    return [for (final k in keyed) k.$3];
  }

  return by((n) {
        final m = time.firstMatch(n);
        return m == null
            ? null
            : [for (var g = 1; g <= 6; g++) m[g]!, m[7] ?? '000'].join();
      }) ??
      by((n) => RegExp(r'^\d+$').hasMatch(n) ? n.padLeft(20, '0') : null) ??
      paths;
}

typedef DigestNote = ({String title, String body, String big});

/// The one notification. [left] is what's still to deal with, in order.
DigestNote digestNote(
    {required List<({String title, String gist, int seconds})> left,
    required int total}) {
  const words = ['', 'one', 'two', 'three', 'four', 'five'];
  final first = left.first;
  final seconds = left.fold(0, (n, c) => n + c.seconds);
  final about = aboutMinutes(seconds);
  final time = '${about[0].toUpperCase()}${about.substring(1)}.';
  final body = total == 1
      ? 'Today’s only card. About a minute.'
      : left.length == total
          ? 'First of today’s ${words[total]}. $time'
          : '${left.length} left of today’s ${words[total]}. $time';
  final then = left.skip(1).map((c) => c.title).join(', ');
  return (
    title: first.title,
    body: body,
    big: then.isEmpty ? first.gist : '${first.gist}\n\nThen: $then.',
  );
}

/// A written answer as short paragraphs, so it doesn't read as one wall. The
/// answer's own line breaks win. A single long paragraph is cut at sentence
/// ends, two or three sentences at a time. No word is changed or moved, and a
/// citation such as "[2]" stays with the sentence it follows.
List<String> answerParagraphs(String answer) {
  final given = answer
      .split(RegExp(r'\s*\n\s*'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  if (given.length != 1 || given.first.length <= 320) return given;
  final text = given.first;
  // A sentence ends at . ! ? (or the danda), then any closing quote or
  // bracket, then any citations, then a space before something that isn't a
  // small letter.
  final ends = RegExp(r'[.!?।]["”’)\]]*(?:\s?\[\d+\])*\s+(?=[^a-z\s])');
  const notAnEnd = {'e.g', 'i.e', 'vs', 'mr', 'mrs', 'ms', 'dr', 'st', 'no', 'etc', 'cf'};
  final sentences = <String>[];
  var from = 0;
  for (final m in ends.allMatches(text)) {
    final word =
        text.substring(from, m.start).split(RegExp(r'\s+')).last.toLowerCase();
    if (word.length == 1 || notAnEnd.contains(word)) continue; // "G.", "e.g."
    sentences.add(text.substring(from, m.end).trim());
    from = m.end;
  }
  if (from < text.length) sentences.add(text.substring(from).trim());
  final out = <String>[];
  var now = <String>[];
  var length = 0;
  for (final s in sentences) {
    now.add(s);
    length += s.length;
    if (now.length == 3 || (now.length == 2 && length >= 220) || length >= 320) {
      out.add(now.join(' '));
      now = [];
      length = 0;
    }
  }
  if (now.isNotEmpty) {
    final rest = now.join(' ');
    // One short sentence left over joins the paragraph before it.
    if (out.isNotEmpty && now.length == 1 && rest.length < 90) {
      out[out.length - 1] = '${out.last} $rest';
    } else {
      out.add(rest);
    }
  }
  return out;
}

/// The plain account of a finished day, on the end screen: "4 cards read,
/// 1 for later · about 4 minutes". Says what happened and nothing more: no
/// totals to beat, no days in a row.
String recapLine(
    {required int read, required int later, required int archived, required int seconds}) {
  final did = [
    if (read > 0) '$read ${read == 1 ? 'card' : 'cards'} read',
    if (later > 0) '$later for later',
    if (archived > 0) '$archived archived',
  ].join(', ');
  return read > 0 && seconds > 0 ? '$did · ${aboutMinutes(seconds)}' : did;
}

/// Names that are not written the way a plain word is.
const _spelled = {
  'nasa': 'NASA', 'isro': 'ISRO', 'html': 'HTML', 'json': 'JSON',
  'http': 'HTTP', 'yaml': 'YAML', 'saas': 'SaaS', 'llms': 'LLMs',
  'apis': 'APIs', 'ios': 'iOS', 'macos': 'macOS', 'iphone': 'iPhone',
  'youtube': 'YouTube', 'github': 'GitHub', 'openai': 'OpenAI',
  'chatgpt': 'ChatGPT', 'javascript': 'JavaScript',
  'typescript': 'TypeScript', 'devops': 'DevOps', 'mlops': 'MLOps',
};

/// Short words that are initials wherever they stand in a topic.
const _initials = {
  'ai', 'ml', 'ui', 'ux', 'vr', 'ar', 'us', 'uk', 'eu', 'api', 'llm', 'sql',
  'css', 'gpu', 'cpu', 'seo', 'nlp', 'rag', 'aws', 'diy',
};

/// "Cast iron" from "cast iron", "AI" from "ai", "NASA" from "nasa" and
/// "AI agents" from "ai agents". The server stores topics in lower case.
String topicName(String t) {
  final words = t.trim().split(RegExp(r'\s+'));
  if (words.length == 1 && words.first.isEmpty) return t;
  final alone = words.length == 1;
  return [
    for (final (i, w) in words.indexed)
      _spelled[w] ??
          ((alone && w.length <= 3) || _initials.contains(w)
              ? w.toUpperCase() // "AI", "X", "SQL"
              : i == 0
                  ? '${w[0].toUpperCase()}${w.substring(1)}'
                  : w),
  ].join(' ');
}

/// "Careers, AI and Thinking": the topics a day's cards were filed under.
String recapTopics(List<String> topics) {
  const name = topicName;
  final seen = <String>{};
  final list = [
    for (final t in topics)
      if (t.trim().isNotEmpty && seen.add(t.toLowerCase())) name(t.trim())
  ];
  if (list.length > 3) return '${list.take(3).join(', ')} and more';
  return list.length <= 1
      ? list.join()
      : '${list.sublist(0, list.length - 1).join(', ')} and ${list.last}';
}

/// What Today says about where you are: "2 of 5", or "One more" for a card
/// asked for after the batch.
String todayPlace({required int index, required int total, bool extra = false}) =>
    extra ? 'One more' : '${index + 1} of $total';

/// "about 3 min left", under the date on Today.
String timeLeft(int seconds) {
  final m = _minutes(seconds);
  return 'about $m min';
}

/// The line under "That's today.": when the next batch comes.
String nextBatchLine({required bool five, required bool notify, required String time}) =>
    five
        ? (notify
            ? 'The next five are here at $time tomorrow.'
            : 'The next five are here tomorrow.')
        : 'Anything you save now shows up here tomorrow.';
