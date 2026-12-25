# Server changes the design needs

For whoever builds the backend. This file stands on its own. Screens are named by their board (B1, F4 and so on), and each one is described in [app-spec.md](app-spec.md).

Written on 25 December 2026 against `backend/app` as it was at 02:54. Every change is additive: an app that doesn't know a new field ignores it, and **Until then** says how the app copes with a server that doesn't have it yet.

The Python and SQL marked "tested" was run that night in a throwaway `pgvector/pgvector:pg17` database with this repo's `schema.sql`, using the `save-for-later-api` image. The endpoints around it, the prompts and the model's behaviour were not run.

## Contents

| # | Change | Needed for | Order |
|---|---|---|---|
| 1 | [Digest: returning cards first, then new and old in turns](#1-digest) | The date promised by Later, B1, B7, J1 | First |
| 2 | [Say where each point and step came from](#2-sources) | Evidence tags on every card, C1 to C9 | First |
| 3 | [Give each citation its quote](#3-ask) | E3, E4, E6 | First |
| 4 | [Saving the same link again brings it back tomorrow](#4-saving-the-same-link-again) | A4 | First |
| 5 | [Filter by kind, state and date, with a total](#5-filters) | D1, D4, D5 | Next |
| 6 | [Let screenshots finish any failed save](#6-screenshots-finish-any-failed-save) | F1, F5, A2 | Next |
| 7 | [Try paused Instagram items again by itself](#7-paused-items-retry-themselves) | F4 | Next |
| 8 | [A short title](#8-short-title) | J1, messages | Next |
| 9 | [Small pictures](#9-small-pictures) | Every list, offline storage | Next |
| 10 | [Show why something matched](#10-why-it-matched) | E2 | Then |
| 11 | [A log for the four-week check](#11-event-log) | Knowing whether any of this works | Then |
| 12 | [One question each card answers](#12-example-questions) | E1 | Then |
| 13 to 19 | [Smaller things found while writing the app spec](#13-to-19-smaller-things) | D2, F5, G2, H1, C2, C5 | Then, but [17](#17-when-the-ai-bridge-is-down) early |

### Already there

Checked in the code. Nothing to do, and the app can rely on it.

| What | Detail |
|---|---|
| `/ask` numbers match | `[1]`, `[2]` in `answer` are numbered per card, in order of first use. Each citation has `n` |
| `filter=unread` | Leaves out cards snoozed into the future |
| Uploads that are only video | `source_type` is `"video"` |
| `t_ms` of 0 | Comes back as `null` |
| `POST /items/{id}/reprocess` | Cancels older queued jobs for the item first |
| Collections | `GET /collections` → `[{id, name, count}]`, `POST /collections {name}`, `PATCH` and `DELETE /collections/{id}`, `PUT` and `DELETE /collections/{id}/items/{item_id}` → the item, `GET /items?collection=<id>`, and `collections: [{id, name}]` on every item |
| Weekly clean-up | `GET /cleanup` → `{due, items}`, `POST /cleanup {archive_ids}` → `{archived}`. An empty list means "not now", and it stays quiet for a week |
| Markdown export | `GET /items/{id}/export.md` and `GET /export.zip?full_text=` |

---

## Groundwork used by several changes

### One time zone for every connection

"Tomorrow" and "Friday 1 January" have to mean the same thing in every query. Set the zone once, in `db.py`, and `::date` means the local day everywhere. The option is tested on a plain connection, not through the pool.

```python
pool = ConnectionPool(config.DATABASE_URL, min_size=1, max_size=8, open=False,
                      kwargs={"row_factory": dict_row, "autocommit": True,
                              "options": f"-c TimeZone={config.TZ_NAME}"})
```

Times in the JSON then end in `+05:30` instead of `+00:00`. The app already parses offsets, so nothing breaks. It also fixes the Markdown export, where a card saved at 1 am gets the day before as its `saved:` date, because `.date()` is currently taken in UTC.

### Schema

Add to the end of `schema.sql`. It's safe to run on every start. Tested twice in a row.

```sql
ALTER TABLE digests ADD COLUMN IF NOT EXISTS why text[];
ALTER TABLE cards   ADD COLUMN IF NOT EXISTS step_src jsonb NOT NULL DEFAULT '[]';
ALTER TABLE cards   ADD COLUMN IF NOT EXISTS short_title text;
ALTER TABLE cards   ADD COLUMN IF NOT EXISTS question text;
ALTER TABLE items   ADD COLUMN IF NOT EXISTS retry_at timestamptz;
ALTER TABLE items   ADD COLUMN IF NOT EXISTS duration_s int;
ALTER TABLE jobs    ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();
```

The `events` table is in [change 11](#11-event-log).

### The item, once everything here is done

New fields: `returns_on`, `retry_at`, `job`, `duration_s`, `topic`, and in `card`: `short_title`, `question`, `step_src` and `key_points[].src`.

```json
{
  "id": "8f0c7a52-3b1e-4a86-9d0e-6f3c2b7a1d44",
  "source_url": "https://www.instagram.com/p/Cx1aBcDeFgH/",
  "source_type": "instagram_post",
  "status": "ready",
  "title": "Season a cast-iron tawa so rotis stop sticking",
  "author": "Tawa Notes (@tawanotes)",
  "saved_at": "2026-12-24T21:12:04+05:30",
  "read_at": null,
  "archived_at": null,
  "snoozed_until": null,
  "returns_on": null,
  "error": null,
  "retry_at": null,
  "job": null,
  "duration_s": null,
  "thumbnail_asset_id": "0b7de1c4-52f0-4e0e-8a53-0d8f8f5b6a01",
  "topic": "cooking",
  "tags": ["cast iron", "cooking", "kitchen care"],
  "collections": [],
  "card": {
    "gist": "How to turn a new or rusty cast-iron tawa non-stick with nothing but oil and heat. It takes about an hour, most of it waiting.",
    "short_title": "Season a cast-iron tawa",
    "question": "How do I look after a cast-iron tawa?",
    "key_points": [
      {
        "text": "Keep tomato, tamarind and lemon off it until the surface is deep black. Acid strips the layer.",
        "t_ms": null,
        "src": {"kind": "caption", "content_label": "CAPTION", "quote": "no tomato, imli or nimbu till it's properly black"}
      }
    ],
    "steps": [
      "Wash once with dish soap and a scrubber, then dry it on a low flame.",
      "Rub ½ tsp sunflower or groundnut oil over every side, handle too."
    ],
    "step_src": [
      {"kind": "slide", "n": 2, "asset_id": "5a0e3a53-6d0f-4d0c-8f0e-0a3f1c9d2b02", "content_label": "SLIDE 2"},
      {"kind": "slide", "n": 3, "asset_id": "c2b7c0f6-1a34-4f8d-9d55-7b0f5e6a3c03", "content_label": "SLIDE 3"}
    ],
    "read_time_s": 40,
    "low_confidence": false
  }
}
```

Two of them are plain additions to `ITEM_SQL`. Tested:

```sql
CASE WHEN i.snoozed_until > now() THEN i.snoozed_until::date END AS returns_on,
(SELECT t.name FROM item_tags it JOIN tags t ON t.id=it.tag_id WHERE it.item_id=i.id
  ORDER BY (SELECT count(*) FROM item_tags x WHERE x.tag_id=t.id) DESC, t.name LIMIT 1) AS topic,
```

`returns_on` is a date without a time (`"2027-01-01"`), so the app never has to convert between time zones to name the day.

---

## 1. Digest

**What the app needs.** Tapping Later says "back Fri 1 January", so the card has to be in the five on that day. Today it only rejoins the pool, and an older one comes back by chance. The five also need to arrive in the order they're shown: old and new in turns, so that reading only two still brings back something forgotten.

### Snoozing is by day

`PATCH /items/{id}` takes a day as well as a number of days:

```json
{"snooze_until": "2027-01-01"}
```

| Field | Type | Meaning |
|---|---|---|
| `snooze_until` | date, `YYYY-MM-DD` | The day it comes back. Today or earlier → 422. Wins over `snooze_days` |
| `snooze_days` | int | Older form: days from today. `0` clears the snooze |

- `snoozed_until` is stored as **midnight at the start of that day, server time**. Now plus seven days isn't good enough: a card snoozed at 8:35 would miss a batch fetched at 5:00 on its own day.
- Snoozing clears `read_at` and `archived_at`. Something that's coming back is neither done nor put away.
- Apply the snooze first, then `read`, then `archived`. Undo sends all three at once. In today's code `snooze_days: 0` also wipes `read_at`, so undoing Later on a card that was already Done loses the Done.
- The app prefers `snooze_until`, because a change made offline may reach the server days later and still has to mean the same date.

Tested:

```python
class PatchBody(BaseModel):
    read: Optional[bool] = None
    archived: Optional[bool] = None
    snooze_until: Optional[date] = None  # the day it comes back, in the server's time zone
    snooze_days: Optional[int] = None    # older form: days from today; 0 clears
    tags: Optional[List[str]] = None


@app.patch("/items/{item_id}", dependencies=[api])
def patch_item(item_id: str, body: PatchBody):
    get_item(item_id)
    # Snooze first, then read and archived, so an Undo that sends all three in one call works.
    until = body.snooze_until or (today() + timedelta(days=body.snooze_days) if body.snooze_days else None)
    if until:
        if until <= today():
            raise HTTPException(422, "pick a day after today")
        q("UPDATE items SET snoozed_until=%s, read_at=NULL, archived_at=NULL WHERE id=%s",
          (midnight(until), item_id))
    elif body.snooze_days == 0:
        q("UPDATE items SET snoozed_until=NULL WHERE id=%s", (item_id,))
    if body.read is not None:
        q("UPDATE items SET read_at = CASE WHEN %s THEN COALESCE(read_at, now()) END WHERE id=%s",
          (body.read, item_id))
    if body.archived is not None:
        q("UPDATE items SET archived_at = CASE WHEN %s THEN COALESCE(archived_at, now()) END WHERE id=%s",
          (body.archived, item_id))
    if body.tags is not None:
        cards.set_tags(item_id, body.tags)
    return get_item(item_id)
```

Existing snoozes can be tidied once: `UPDATE items SET snoozed_until = date_trunc('day', snoozed_until) WHERE snoozed_until > now();`

### `GET /digest/today`

```json
{
  "date": "2027-01-01",
  "items": [
    {"id": "…", "title": "Boring backups: three copies, two kinds of storage, one away from home", "why": "returning"},
    {"id": "…", "title": "Container queries, explained with one card", "why": "new"},
    {"id": "…", "title": "Rooftop solar for homes: a buyer’s guide", "why": "old"}
  ],
  "next_return": {"date": "2027-01-05", "count": 1}
}
```

Each entry is the full item plus `why`. Only the interesting fields are shown here.

| Field | Type | Meaning |
|---|---|---|
| `items` | list, 0 to 5 | **Already in the order to show.** The app doesn't sort |
| `items[].why` | `"returning"`, `"new"`, `"old"` | Decides the wording beside the kind: "back today", "saved yesterday", "from 5 November" |
| `next_return` | object or null | The next day something comes back, and how many. For B7, "One card is resting until Friday 1 January" |

**Who is in it**

1. The pool is every item that is `ready`, not read, not archived, and not snoozed past today. Compare days, not times.
2. **Returning** cards come first: their day is today or earlier, and they haven't been in a batch since that day. Oldest due first, at most five. If more are due, the rest come first tomorrow.
3. The remaining places are shared: half to old cards, rounded down. So 5 → 3 new and 2 old, 4 → 2 and 2, 3 → 2 and 1, 2 → 1 and 1, 1 → 1 new.
4. **New** means saved within 14 days, **old** means before that. If one side runs short, the other fills in.
5. Within each side, cards that have never been shown come first, then the ones shown longest ago. New ones are otherwise newest first, old ones random. Without this rule the same three unread cards come back every morning, and a missed day isn't "a fresh five".

**In what order.** Returning, then new, old, new, old, new.

**When it's fixed**

- Chosen on the first request of the day and then never changed. Cards saved later that day go into tomorrow's.
- One exception: on the very first day (no earlier row in `digests`), cards join as they become ready, up to five. Otherwise the first card to finish would be the only one all day.
- An empty library stores nothing.
- After the insert, read the row back and use what it says. Today, if the background task and the app ask at the same moment, one of them gets a batch that was never stored.
- Dealing with a card doesn't remove it from the list. The app needs all five to draw the tally.

Tested, including the seven days in between, more than five due at once, and the first day:

```python
DIGEST_SIZE = 5
OLD_AFTER_DAYS = 14


def today():
    return datetime.now(ZoneInfo(config.TZ_NAME)).date()


def midnight(day):
    return datetime.combine(day, time.min, ZoneInfo(config.TZ_NAME))


def pick_digest(day):
    """[(item_id, why)]: cards due back today, then new and old cards in turns."""
    pool = q("""
        SELECT i.id, i.saved_at, i.saved_at::date AS saved_day, i.snoozed_until::date AS due, s.last_day
        FROM items i
        LEFT JOIN (SELECT x.item_id, max(d.day) AS last_day
                   FROM digests d CROSS JOIN LATERAL unnest(d.item_ids) AS x(item_id)
                   WHERE d.day < %(day)s GROUP BY x.item_id) s ON s.item_id = i.id
        WHERE i.status='ready' AND i.read_at IS NULL AND i.archived_at IS NULL
          AND (i.snoozed_until IS NULL OR i.snoozed_until::date <= %(day)s)""", {"day": day})
    newest_first = lambda r: -r["saved_at"].timestamp()
    shown = lambda r: r["last_day"] or date.min

    # Due back, and not yet shown since the day it was due.
    back = [r for r in pool if r["due"] and shown(r) < r["due"]]
    back.sort(key=lambda r: (r["due"], newest_first(r)))
    back = back[:DIGEST_SIZE]

    taken = {r["id"] for r in back}
    rest = [r for r in pool if r["id"] not in taken]
    cutoff = day - timedelta(days=OLD_AFTER_DAYS)
    new = sorted((r for r in rest if r["saved_day"] >= cutoff), key=lambda r: (shown(r), newest_first(r)))
    old = [r for r in rest if r["saved_day"] < cutoff]
    random.shuffle(old)
    old.sort(key=shown)  # stable, so cards never shown come first, in random order

    room = DIGEST_SIZE - len(back)
    n_old = min(len(old), max(room // 2, room - len(new)))
    n_new = min(len(new), room - n_old)
    picks = [(r["id"], "returning") for r in back]
    for a, b in zip_longest(new[:n_new], old[:n_old]):
        picks += [(r["id"], why) for r, why in ((a, "new"), (b, "old")) if r]
    return picks


@app.get("/digest/today", dependencies=[api])
def digest_today():
    """Up to five cards for today. Chosen on the first request of the day, then fixed."""
    day = today()
    row = q1("SELECT item_ids, why FROM digests WHERE day=%s", (day,))
    if not row:
        picks = pick_digest(day)
        if picks:  # an empty library should not fix an empty batch for the whole day
            q("INSERT INTO digests (day, item_ids, why) VALUES (%s,%s,%s) ON CONFLICT (day) DO NOTHING",
              (day, [i for i, _ in picks], [w for _, w in picks]))
        # Read it back: if two requests raced, both must return the batch that was stored.
        row = q1("SELECT item_ids, why FROM digests WHERE day=%s", (day,)) or {"item_ids": [], "why": []}
    elif len(row["item_ids"]) < DIGEST_SIZE and not q1("SELECT 1 FROM digests WHERE day < %s", (day,)):
        # The very first day: cards join as they become ready, so the app isn't empty until tomorrow.
        more = [r["id"] for r in q("""
            SELECT id FROM items WHERE status='ready' AND read_at IS NULL AND archived_at IS NULL
              AND (snoozed_until IS NULL OR snoozed_until::date <= %s) AND id <> ALL(%s)
            ORDER BY saved_at LIMIT %s""", (day, row["item_ids"], DIGEST_SIZE - len(row["item_ids"])))]
        if more:
            row = q1("""UPDATE digests SET item_ids = item_ids || %s::uuid[], why = why || %s::text[]
                        WHERE day=%s RETURNING item_ids, why""", (more, ["new"] * len(more), day))
    why = dict(zip(row["item_ids"], row["why"] or []))
    items = [{**i, "why": why.get(i["id"], "new")} for i in items_by_ids(row["item_ids"])]
    return {"date": day.isoformat(), "items": items, "next_return": next_return(day)}


def next_return(day):
    """The next day a card comes back, for "One card is resting until Friday 1 January"."""
    return q1("""SELECT snoozed_until::date AS date, count(*)::int AS count FROM items
                 WHERE status='ready' AND archived_at IS NULL AND read_at IS NULL AND snoozed_until::date > %s
                 GROUP BY 1 ORDER BY 1 LIMIT 1""", (day,))
```

It needs `import random`, `from datetime import date, time` and `from itertools import zip_longest`.

**Until then.** The app puts old and new in turns itself, using `saved_at`. The Later message says "back in a week or so" without a date, and Change isn't offered.

**Check.** Snooze a card by one day. The next day it's first, marked `returning`. Leave it, and the day after it isn't marked again.

---

## 2. Sources

**What the app needs.** Every point and step carries one small tag in the right margin that opens the exact place it came from: a time, a slide, a page, a post, or the sentence itself. This is what makes a card checkable, so a wrong tag is worse than none.

### Shape

`key_points[].src` is an object or null. Steps stay plain strings, so nothing that reads them breaks. Their sources go in a second list, `step_src`, with the same length and order and null where there's nothing to point at.

| Field | Type | Present when |
|---|---|---|
| `kind` | string, see below | Always |
| `n` | int, from 1 | Numbered kinds: slide, shot, page, post, picture |
| `t_ms` | int | There's a moment to play from |
| `asset_id` | uuid | There's a stored picture or video to open |
| `quote` | string | The exact words were found in the text. Copied from the source, line breaks included |
| `content_label` | string | Always. The `label` of the `contents` row, so the app can open the right text |

There are no character positions on purpose. Python counts characters and Dart counts UTF-16 units, so one emoji in a caption would shift the highlight. The app looks for `quote` in the text instead, which works because it's an exact copy.

### What it looks like for each kind of thing

| Saved item | Part it came from | `src` | Tag | Tapping it |
|---|---|---|---|---|
| YouTube video | `VIDEO TRANSCRIPT (…)` | `{"kind": "time", "t_ms": 280000}` | ▶ 4:40 | Opens YouTube at that time |
| | `VIDEO DESCRIPTION` | `{"kind": "description"}` | Description | Opens the description |
| Reel or uploaded video | `VIDEO SPEECH (…)`, `VIDEO ON-SCREEN TEXT at 00:06` | `{"kind": "time", "t_ms": 6000, "asset_id": "…"}` | ▶ 0:06 | Plays the stored video from there |
| | `CAPTION` | `{"kind": "caption", "quote": "…"}` | Caption | Opens the caption with the words marked |
| Carousel | `SLIDE 4` | `{"kind": "slide", "n": 4, "asset_id": "…"}` | The slide itself, small | Opens slide 4 |
| | `SLIDE 3 SPEECH (…)`, a video among the slides | `{"kind": "slide", "n": 3, "t_ms": 42000, "asset_id": "…"}` | The slide itself | Opens slide 3 at 0:42 |
| Post with one picture | `IMAGE` | `{"kind": "slide", "n": 1, "asset_id": "…"}` | The picture itself | Opens it |
| Screenshots, or a post finished with them | `SCREENSHOT 2`, `IMAGE` if there's only one | `{"kind": "shot", "n": 2, "asset_id": "…"}` | Shot 2 | Opens that screenshot |
| PDF | `PAGE 14` | `{"kind": "page", "n": 14}` | p. 14 | Opens that page's text. A scanned page also has `asset_id` |
| Article | `ARTICLE TEXT` | `{"kind": "quote", "quote": "…"}` | A quote mark | Opens the sentence in place |
| Thread on X | `POST 4` | `{"kind": "post", "n": 4}` | Post 4 | Opens the thread at that post |
| Single post on X | `POST TEXT` | `{"kind": "quote", "quote": "…"}` | A quote mark | Opens the sentence |
| Picture on a post | `ATTACHMENT 2` | `{"kind": "picture", "n": 2, "asset_id": "…"}` | Picture 2 | Opens the picture |
| Note | `NOTE` | null | None | A note is shown word for word, so nothing needs proving |
| Anything else, or not sure | | null | None | |

Every kind may also carry `quote`. For articles and single posts it's required: without the exact words there's nothing to open, so `src` is null.

### Rules

1. The model names the part and copies the words. **The server checks both.** An unknown part gives null. A quote that isn't in that part is dropped.
2. Matching ignores case, spacing and punctuation, and nothing else. A quote needs at least four words.
3. `t_ms` stays on key points as it is now, for older apps. `src.t_ms` is the one the design uses. If the model gives no time but the label has one (`VIDEO ON-SCREEN TEXT at 00:04`), use that.
4. A video part without a time gives null. "Somewhere in this video" isn't evidence.
5. Never fill a gap with the nearest thing. No tag beats a guess.

### Code

In `cards.py`. Tested with 22 cases: every row of the table above, an invented quote, an unknown slide, a quote across a line break, and a Hindi caption.

```python
_NUMBERED = {"SLIDE": "slide", "SCREENSHOT": "shot", "PAGE": "page", "POST": "post", "ATTACHMENT": "picture", "IMAGE": "picture"}


def find_quote(quote, text):
    """The quote exactly as it stands in the text, or None. Ignores case, spacing and punctuation."""
    words = re.findall(r"\w+", quote or "")
    if len(words) < 4:
        return None
    m = re.search(r"[\W_]+".join(map(re.escape, words)), text, re.I)
    if not m:
        return None
    end = m.end()
    while end < len(text) and not text[end].isspace():  # keep the last word whole, with its full stop
        end += 1
    return text[m.start():end].rstrip("\"'”’)]")


def source_of(claim, item, contents, assets):
    """Turn what the model says about a point into something the app can open. None beats a guess.

    claim: {"from": "<part label>", "t": seconds or None, "quote": "<words>" or None}
    contents: this item's contents rows. assets: its image, video and frame assets, by position.
    """
    want = str(claim.get("from") or "").strip().strip("=").strip().upper()
    part = next((c for c in contents if c["label"].upper() == want), None)
    if not part or part["label"] == "NOTE":
        return None
    label = part["label"].upper()
    media = [a for a in assets if a["kind"] in ("image", "video")]
    t = claim.get("t")
    t_ms = int(float(t) * 1000) if isinstance(t, (int, float)) and t > 0 else part["start_ms"] or None
    out = {"content_label": part["label"]}
    quote = find_quote(claim.get("quote"), part["text"])
    if quote:
        out["quote"] = quote
    if t_ms and "PAGE" not in label:
        out["t_ms"] = t_ms

    m = re.match(r"(SLIDE|SCREENSHOT|PAGE|POST|ATTACHMENT|IMAGE) (\d+)", label)
    if m:
        kind, n = _NUMBERED[m.group(1)], int(m.group(2))
        out.update(kind=kind, n=n)
        if kind == "page":  # a scanned page was read from a picture, which is worth showing
            hit = next((a for a in assets if a["kind"] == "frame" and a["position"] == n), None)
        else:
            hit = media[n - 1] if n <= len(media) else None
        if hit:
            out["asset_id"] = hit["id"]
        return out
    if label == "IMAGE" and media:  # the only picture in the item
        kind = "shot" if media[0]["origin"] == "upload" else "slide" if item["source_type"] == "instagram_post" else "picture"
        return {**out, "kind": kind, "n": 1, "asset_id": media[0]["id"]}
    if label.startswith("VIDEO") and label != "VIDEO DESCRIPTION":
        if not t_ms:
            return None
        if media:  # a stored video; for YouTube the app opens the link instead
            out["asset_id"] = media[0]["id"]
        return {**out, "kind": "time"}
    if label in ("CAPTION", "VIDEO DESCRIPTION"):
        return {**out, "kind": "caption" if label == "CAPTION" else "description"}
    return {**out, "kind": "quote"} if quote else None  # articles and single posts need the exact words
```

`assets` is `SELECT id, kind, origin, position FROM assets WHERE item_id=%s AND kind IN ('image','video','frame') ORDER BY position`. `SLIDE 4` is the fourth image or video in that order, which is how `media.extract` numbers them.

In `generate`, steps arrive as objects now. Accept plain strings too:

```python
steps, step_src = [], []
for s in card.get("steps") or []:
    s = s if isinstance(s, dict) else {"text": s}
    if str(s.get("text") or "").strip():
        steps.append(str(s["text"]).strip())
        step_src.append(source_of(s, item, contents, assets))
```

Save `step_src` beside `steps`, put `src` into each key point, and add `'step_src', c.step_src` to the card in `ITEM_SQL`. `index()` needs no change, because steps are still strings.

### Prompt

In `CARD_SYSTEM`, change the shapes and add two rules. Raise `PROMPT_VERSION` to 2.

```text
"key_points": [{"text": "<one concrete point>", "t": <seconds into the video where it is made, or null>, "from": "<label of the part it came from>", "quote": "<words copied from that part, or null>"}],
"steps": [{"text": "<one step>", "t": <seconds, or null>, "from": "<label>", "quote": "<words, or null>"}],

- "from": the label between the === marks of the part the point came from, copied exactly, for example "SLIDE 4" or "PAGE 14". If it draws on several parts, name the one that says it most directly. In condensed text, use the label in square brackets at the start of the line.
- "quote": 4 to 20 consecutive words from that part that back up the point, copied exactly as written there, in the source's own language. Never reword or join pieces. Null if no run of words does.
```

### Two things that lose the labels today

**Long items.** Past 48,000 characters, `_condense` cuts the text every 24,000 characters and the page and slide labels disappear. Cut at the parts instead, and have each condensed line carry its label. Tested:

```python
def _sections(rows):
    """Cut a long item into sections made of whole parts, repeating the label when a part is split."""
    out, current = [], ""
    for r in rows:
        for i in range(0, len(r["text"]), SECTION_CHARS):
            piece = f"=== {r['label']} ===\n{r['text'][i:i + SECTION_CHARS]}"
            if current and len(current) + len(piece) > SECTION_CHARS:
                out.append(current)
                current = ""
            current += ("\n\n" if current else "") + piece
    return out + ([current] if current else [])
```

`rows` are the `contents` rows in the order `labelled_text` puts them. Add to `SECTION_SYSTEM`: *Start every line with the label of the part it came from in square brackets, copied exactly, for example [PAGE 14], followed by any [mm:ss] timestamp. Keep the source's own wording wherever you can.* That last sentence matters, because quotes are checked against the full text and only survive if the wording did.

**Threads.** The whole thread is stored as one blob, so no point can say which post it came from. In `social.tweet`, replace the single `add_content(... "POST TEXT (thread order)" ...)` with one row per post:

```python
    posts = [t["content"].strip() for t in thread if (t.get("content") or "").strip()]
    for n, text in enumerate(posts, 1):
        add_content(item["id"], "body", f"POST {n}" if len(posts) > 1 else "POST TEXT", text, position=n)
```

### Cards that already exist

They have no `src` and simply show no tags, apart from times. To give them tags without downloading anything again, run `cards.generate(item)` and `cards.index(item["id"])` for every ready item whose `prompt_version` is below 2. All the text is already in `contents`.

**Until then.** The app shows a tag only where `t_ms` is set.

**Check.** On ten real cards, open every tag. Each one must land on the words that support the point. If more than one in twenty doesn't, tighten the prompt before trusting it. Nobody has measured how often this model copies quotes exactly, so this check is worth doing.

---

## 3. Ask

**What the app needs.** Tapping a number in an answer shows the passage it rests on, with the words marked (E4). Below the answer, every source shows its quote (E3). And when nothing saved covers the question, the app needs to know that for certain rather than reading it out of a sentence (E6).

**Request.** `POST /ask`

```json
{"question": "What did I save about backing up Postgres?", "topic": "self-hosting"}
```

`topic` is optional. It keeps the answer inside one topic (D3).

**Response**

```json
{
  "answer": "Use pg_dump, not a copy of the data folder. Files copied while Postgres is running may not start again [1]. Test a restore every month in a throwaway container [2].",
  "covered": true,
  "citations": [
    {
      "n": 1,
      "item_id": "1f6f0b7e-2f43-4a0b-8a55-4a1f0f0f7a10",
      "title": "Boring backups: three copies, two kinds of storage, one away from home",
      "source_type": "article",
      "saved_at": "2026-11-05T23:20:11+05:30",
      "thumbnail_asset_id": "e0a0a4f0-55d8-4f8a-bb51-93d1d2f1aa21",
      "quote": "Copying the data directory of a running database gives you a folder, not a backup.",
      "passage": "Databases need more care than files. Copying the data directory of a running database gives you a folder, not a backup. The files change while you copy them, so the copy may never start.",
      "content_label": "ARTICLE TEXT",
      "t_ms": null
    }
  ]
}
```

| Field | Type | Rules |
|---|---|---|
| `covered` | bool | False when there are no matching passages, or when the model says the sources don't answer it. Then `citations` is empty and the app ignores `answer` |
| `citations[].quote` | string or null | One sentence or less, an exact copy of the stored text, and the best support for the first sentence that uses this number |
| `citations[].passage` | string or null | The quote with up to 300 characters on each side, cut at sentence ends. `quote` must appear in it unchanged |
| `citations[].content_label` | string or null | Which text it's in, so "Article text" opens the right one |
| `citations[].t_ms` | int or null | For speech and transcripts: the last `[mm:ss]` before the quote |

**How.** Ask the model for JSON: `{"answer": "…", "covered": true, "quotes": [{"n": 1, "quote": "…"}]}`, with two rules added: *End every sentence with the number of the source it rests on* and *Each quote is copied exactly from that source, 4 to 25 words*. Then look for the quote with `find_quote` from change 2, in that item's `contents` rows and then in its key points. If it isn't there, use the sentence from that card's retrieved text that shares the most words with the sentence in the answer. If nothing fits, send null and keep the citation. Do this before the numbers are renumbered, or renumber the quotes with them.

**Until then.** No quotes under the sources. Tapping a number opens the card. An empty `citations` list counts as "nothing covers it".

**Check.** Ask something the library doesn't cover ("How do I descale a washing machine?"): `covered` is false, with no citations. Ask something it does: every `quote` is found, letter for letter, in that item's text.

---

## 4. Saving the same link again

**What the app needs.** Sharing something twice means the person wants it. Today nothing happens, and a card they had archived stays archived. The confirmation should be able to say "You already have this. It'll be in tomorrow's five" and mean it.

**Response of `POST /items` for a link that's already saved**

```json
{
  "id": "1f6f0b7e-2f43-4a0b-8a55-4a1f0f0f7a10",
  "duplicate": true,
  "status": "ready",
  "title": "Boring backups: three copies, two kinds of storage, one away from home",
  "source_type": "article",
  "saved_at": "2026-11-05T23:20:11+05:30",
  "in_today": false,
  "returns_on": "2026-12-26"
}
```

A new save keeps its current answer: `{"id": "…", "status": "queued", "duplicate": false}`.

| Where the card is | What the server does | `returns_on` | `in_today` | The app says |
|---|---|---|---|---|
| Unread, not in today's five | Snooze it until tomorrow | tomorrow | false | You already have this. It'll be in tomorrow's five |
| Done, archived, or resting until any later date | Clear all three, snooze until tomorrow | tomorrow | false | The same |
| In today's five, not dealt with | Nothing | null | true | You already have this. It's in today's five |
| In today's five, already dealt with | Clear, snooze until tomorrow | tomorrow | false | It'll be in tomorrow's five |
| Being made | Nothing | null | false | Already on its way. Your card is still being made |
| Needs screenshots | Nothing | null | false | You already have this. It needs screenshots |
| Failed | Queue it again, `status` is `queued` | null | false | Trying this one again |
| Saved less than ten minutes ago | Nothing | null | false | You already have this |

- "Until tomorrow" uses the same snooze as change 1. That's what puts it first in tomorrow's five, with nothing extra to build.
- `saved_at` doesn't change. Library keeps it under the day it was first saved.
- A card resting until 5 February comes back tomorrow instead. The newer wish wins.
- Text without a link is always a new note.
- Within ten minutes of the first save, nothing changes. That's the phone sending the same save again after a lost answer, not a second wish. A failed item is still tried again.

Tested, every row. Call it from `save` where it now returns `{**existing, "duplicate": True}`:

```python
def save_again(existing):
    """The same link shared twice means the person wants it: first in tomorrow's five."""
    item = get_item(existing["id"])
    out = {"id": item["id"], "duplicate": True, "status": item["status"], "title": item["title"],
           "source_type": item["source_type"], "saved_at": item["saved_at"], "in_today": False, "returns_on": None}
    if item["status"] == "failed":
        enqueue(item["id"])
        return {**out, "status": "queued"}
    if datetime.now(timezone.utc) - item["saved_at"] < timedelta(minutes=10):
        return out  # the phone sending the same save again, not a second wish
    if item["status"] != "ready":  # being made, or waiting for screenshots: nothing to bring back yet
        return out
    dealt_with = item["read_at"] or item["archived_at"] or (
        item["snoozed_until"] and item["snoozed_until"].date() > today())
    in_today = q1("SELECT 1 FROM digests WHERE day=%s AND %s = ANY(item_ids)", (today(), item["id"]))
    if in_today and not dealt_with:
        return {**out, "in_today": True}
    back = today() + timedelta(days=1)
    q("UPDATE items SET read_at=NULL, archived_at=NULL, snoozed_until=%s WHERE id=%s", (midnight(back), item["id"]))
    return {**out, "returns_on": back.isoformat()}
```

**Until then.** The app says only "You already have this" and offers Open.

**Check.** Archive a card, share its link again, and look at `/digest/today` the next day: it's first.

---

## 5. Filters

**What the app needs.** Kind is the filter people reach for most with their own things, so Library has a chip for each kind, plus Unread, Done and Archived, and a date range (D1, D4). The button says how many cards will show.

**Request.** `GET /items`, all optional and combined with "and":

| Parameter | Type | Values |
|---|---|---|
| `state` | string | See below. `filter` keeps working, and `state` wins if both are sent |
| `type` | list, comma separated | Any `source_type` values, for example `type=youtube,video` |
| `topic` | string | Cards whose main topic is this one. See change 13 |
| `tag`, `collection`, `cursor`, `limit` | | As now |
| `saved_after`, `saved_before` | `YYYY-MM-DD` | From that day on, and before that day, in server time |

| `state` | Means |
|---|---|
| `all` | Everything that isn't archived. The default, as now |
| `unread` | Not read, not archived, not resting. As now |
| `done` | Read and not archived |
| `archived` | Archived |
| `snoozed` | Resting until a later day |
| `needs_you` | Failed, or needs screenshots and isn't about to retry by itself |
| `needs_capture` | As now |
| `any` | Everything, archived included. For collections, see change 18 |

**Response.** The same, plus a count on the first page:

```json
{"items": [], "next_cursor": null, "total": 19}
```

`total` counts everything the filters match. Send it only when there's no `cursor`, and null otherwise. The filter sheet asks with `limit=1` each time a choice changes.

The app maps its chips like this: Videos → `youtube,video`. Instagram → `instagram_post,instagram_reel`. Articles → `article`. PDFs → `pdf`. Screenshots → `image`. X posts → `tweet`. Notes → `note`.

Tested, every state and each parameter:

```python
READY_UNREAD = ("i.read_at IS NULL AND i.archived_at IS NULL "
                "AND (i.snoozed_until IS NULL OR i.snoozed_until <= now())")
STATES = {
    "all": "i.archived_at IS NULL",
    "unread": READY_UNREAD,
    "done": "i.read_at IS NOT NULL AND i.archived_at IS NULL",
    "archived": "i.archived_at IS NOT NULL",
    "snoozed": "i.snoozed_until > now() AND i.archived_at IS NULL",
    "needs_you": ("(i.status='failed' OR (i.status='needs_capture' AND (i.retry_at IS NULL OR i.retry_at <= now()))) "
                  "AND i.archived_at IS NULL"),
    "needs_capture": "i.status='needs_capture' AND i.archived_at IS NULL",
    "any": "true",
}


def item_filter(state="all", type=None, topic=None, saved_after=None, saved_before=None):
    """(where, params) shared by /items and its count."""
    if state not in STATES:
        raise HTTPException(422, "unknown state")
    where, params = [STATES[state]], []
    if type:
        where.append("i.source_type = ANY(%s)")
        params.append([t.strip() for t in type.split(",") if t.strip()])
    if topic:
        where.append(f"i.id IN (SELECT item_id FROM ({MAIN_TOPIC}) m WHERE m.topic = %s)")
        params.append(topic)
    if saved_after:
        where.append("i.saved_at::date >= %s")
        params.append(saved_after)
    if saved_before:
        where.append("i.saved_at::date < %s")
        params.append(saved_before)
    return " AND ".join(where), params
```

`MAIN_TOPIC` is in change 13. `needs_you` uses `retry_at` from change 7.

**Until then.** The app shows the Unread chip only, and leaves out the kinds and the count.

---

## 6. Screenshots finish any failed save

**What the app needs.** An article behind a login can be finished with screenshots exactly like a blocked post (F5). At the moment it ends as `failed`, so the share screen doesn't offer it.

**Rules**

- A page that can't be read is `needs_capture`, not `failed`: less than 200 characters of text, or an answer of 401, 402, 403 or 451. Raise `NeedsCapture` straight away. Three more tries won't get past a login.
- `failed` is for what screenshots can't help with: a page that no longer exists (404, 410), a video with no words in it, or an error on the server itself. A missing page fails at once, without retries.
- Timeouts and 5xx answers from the site still get their three tries. If they run out, an article goes to `needs_capture`, like posts do: add `"article"` to `CAPTURE_FALLBACK`.
- If the AI is what failed, never ask for screenshots. See change 17.
- Keep the words `Could not extract readable text from this page` in the message. The app recognises them.
- `POST /items/upload` with an `item_id` already works for any item and any status. Keep it that way, because the app also offers items that are `failed`.
- **Uploading cancels older queued jobs for that item.** Otherwise a retry that was already waiting runs too, and the card gets made twice. `reprocess` already does this, so move that line into `enqueue`.
- **One item, one job at a time.** If a job is running when screenshots arrive, the new one waits for it.

In `web.article`, before `raise_for_status()`, with `class Gone(Exception)` next to `NeedsCapture` in `store.py`:

```python
if r.status_code in (404, 410):
    raise Gone(f"{r.status_code} {r.reason_phrase}")
if r.status_code in (401, 402, 403, 451):
    raise NeedsCapture(f"Could not extract readable text from this page (HTTP {r.status_code}, it may need a login).")
```

In `worker.run_job`:

```python
except Gone as e:  # trying again or adding screenshots can't help
    q("UPDATE jobs SET state='failed', last_error=%s, updated_at=now() WHERE id=%s", (str(e), job["id"]))
    q("UPDATE items SET status='failed', error=%s WHERE id=%s", (str(e), item["id"]))
```

In `worker.claim`. Tested:

```sql
UPDATE jobs SET state='running', attempts=attempts+1, updated_at=now()
WHERE id = (SELECT j.id FROM jobs j
            WHERE j.state='queued' AND j.run_after <= now()
              AND NOT EXISTS (SELECT 1 FROM jobs r WHERE r.item_id=j.item_id AND r.state='running')
            ORDER BY j.run_after FOR UPDATE OF j SKIP LOCKED LIMIT 1)
RETURNING *
```

**Until then.** The app lists failed items in the chooser too, since the upload works for them.

**Check.** Save a page that needs a login. It becomes `needs_capture` on the first try. Share two screenshots, choose it, and it becomes a card with `src.kind` of `shot`.

---

## 7. Paused items retry themselves

**What the app needs.** When Instagram pushes back, downloads stop for a day. F4 says "You don't have to do anything. Your server will try this reel again when the pause ends", so the server has to do that, and say when.

**New field on the item:** `retry_at`, a time or null. It's set only while an item waits for something that ends by itself.

| Cause | `status` | `retry_at` |
|---|---|---|
| Downloads are paused | `needs_capture` | `ig_paused_until` |
| 30 downloads in 24 hours | `needs_capture` | When the oldest of them is 24 hours old |
| No cookies, blocked, anything else | `needs_capture` | null |

**Rules**

- Queue a job for `retry_at` in the same step. Space them two minutes apart, oldest first, so that ten waiting reels don't all go at once and trigger the next pause.
- When the job starts, clear `retry_at`. If it fails the same way, it gets a new one.
- Adding screenshots first cancels it, through `enqueue` from change 6.
- `state=needs_you` leaves out items with `retry_at` ahead, so the app's yellow dot only means "you have to do something".

`NeedsCapture` gets an optional second argument, `retry_at`. In `run_job`, after setting the status, the error and `retry_at`. Tested:

```sql
INSERT INTO jobs (item_id, run_after)
SELECT %(item)s, GREATEST(%(at)s::timestamptz, max(run_after) + interval '2 minutes')
FROM jobs WHERE state='queued' AND run_after >= %(at)s
```

For the daily limit. The cap counts the last 24 hours, not the calendar day. Tested:

```sql
SELECT at + interval '24 hours' AS retry_at FROM fetch_log
WHERE source='instagram' AND at > now() - interval '24 hours'
ORDER BY at
OFFSET GREATEST((SELECT count(*) FROM fetch_log
                 WHERE source='instagram' AND at > now() - interval '24 hours') - %(cap)s, 0)
LIMIT 1
```

**Until then.** The app reads the time out of the message ("paused until 2026-12-26T03:00 UTC"), says "Instagram downloads are paused until 8:30 am tomorrow. Try again after that", and keeps "Try the download again".

---

## 8. Short title

**What the app needs.** Android cuts a notification title to one line and never shows the rest. The messages at the bottom ("Season a cast-iron tawa: done") have the same problem.

**New field:** `card.short_title`, at most 28 characters, or null.

- Ask for it in the same call as the card: `"short_title": "<the title in at most 28 characters: the subject and what is special about it, no trailing punctuation>"`.
- If the model goes over, cut at the last space before 28 and drop a trailing "a", "the", "and", "of" and so on. If nothing sensible is left, send null.
- It's for display only. `title` stays as it is, and search doesn't index it.

Good ones: "Season a cast-iron tawa" (23), "How Postgres picks an index" (27), "Boring backups: 3, 2, 1" (23).

**Until then.** The app cuts the title itself, with `shortTitle` in app-spec.md.

---

## 9. Small pictures

**What the app needs.** A 54-pixel thumbnail currently downloads the whole slide. Twenty rows do that twenty times, over a phone connection to a home server. The app also keeps the last 100 cards' pictures on the phone.

**Request.** `GET /media/{asset_id}?w=160`

| `w` | Used for |
|---|---|
| 160 | Row pictures (54), the slide beside a step (48 × 60) |
| 320 | The next card, a card's header, the strip under Source |
| 1080 | The picture viewer, and pictures kept for offline reading |
| Left out | The original file, as now. For playing a video and opening a PDF |

**Rules**

- Any other value gives 422.
- WebP, no wider than `w`, same shape, never enlarged, turned the right way up.
- For a video, `w` returns its first stored frame: the `frame` asset of the same item with the lowest `position` from `position * 100`. 404 if there is none.
- Send `Cache-Control: private, max-age=31536000, immutable`. An asset never changes once it has an id.
- Keep the small copies outside the media folder. They can always be made again, and the nightly backup shouldn't carry them.

Tested with a sideways photo, a transparent PNG and a very tall image:

```python
WIDTHS = (160, 320, 1080)
VARIANTS = Path("/tmp/sfl-variants")  # made on demand and safe to lose, so not in the backed-up media folder


def variant(asset, w):
    """A WebP no wider than w. Made once, then served from disk."""
    dest = VARIANTS / f"{asset['id']}_{w}.webp"
    if not dest.exists():
        VARIANTS.mkdir(parents=True, exist_ok=True)
        with Image.open(abs_path(asset)) as im:
            im = ImageOps.exif_transpose(im)
            im = im.convert("RGBA" if "A" in im.getbands() or "transparency" in im.info else "RGB")
            im.thumbnail((w, w * 4))  # keeps the shape and never enlarges
            part = dest.with_suffix(f".{uuid4().hex}.part")
            im.save(part, "WEBP", quality=80)
        os.replace(part, dest)
    return dest
```

`Pillow` is already in `requirements.txt`. It needs `import os`, `from pathlib import Path`, `from uuid import uuid4` and `from PIL import Image, ImageOps`.

**Until then.** The app asks for the full picture and decodes it small with `cacheWidth`. It looks the same and uses more data.

---

## 10. Why it matched

**What the app needs.** A result should show the words that matched, not the card's summary, which may not mention them at all (E2).

Each item in `GET /search` gets `match`, or null:

```json
{
  "match": {
    "parts": [
      {"text": "Wipe it off until the tawa looks ", "hit": false},
      {"text": "dry", "hit": true},
      {"text": ". Extra oil turns sticky.", "hit": false}
    ]
  }
}
```

- It comes from the item's best-ranked chunk, 12 to 26 words long.
- Pieces with a flag, not positions, for the same reason as in change 2.
- A result found by meaning has a passage and no hits. That's normal: "sticking" doesn't match "sticky" for Postgres, but the meaning search finds it. The app then shows the passage with nothing in bold.
- The first line of every chunk is the card's title, so leave it out.

Tested, including empty, unbalanced and Hindi queries:

```python
_HIT = re.compile("\x02(.*?)\x03", re.S)


def match_parts(headline):
    """ts_headline output as [{"text", "hit"}], ready to turn into text spans."""
    out, at, text = [], 0, re.sub(r"\s+", " ", headline).strip()
    for m in _HIT.finditer(text):
        if m.start() > at:
            out.append({"text": text[at:m.start()], "hit": False})
        out.append({"text": m.group(1), "hit": True})
        at = m.end()
    if at < len(text):
        out.append({"text": text[at:], "hit": False})
    return out


def best_passages(query, chunk_ids):
    """{chunk_id: parts}. A chunk's first line is the card's title, so it is left out.

    The query's words are joined with "or" here, so a passage that has only some of them still shows those.
    """
    rows = q("""SELECT c.id, ts_headline('english', substr(c.text, strpos(c.text, E'\n') + 1),
                       replace(websearch_to_tsquery('english', %s)::text, '&', '|')::tsquery, %s) AS headline
                FROM chunks c WHERE c.id = ANY(%s)""",
             (query, "StartSel=\x02, StopSel=\x03, MaxFragments=1, MaxWords=26, MinWords=12", chunk_ids))
    return {r["id"]: match_parts(r["headline"]) for r in rows}
```

`GET /search` also takes `topic`, for searching inside one topic (D3).

**Until then.** The app shows the gist.

---

## 11. Event log

**What it's for.** The design rests partly on judgement. Four weeks of a small private log answers whether five a day is right, whether Later is a plan or a dodge, and whether old cards get read or only cleared. It never leaves the server.

```sql
CREATE TABLE IF NOT EXISTS events (
  id uuid PRIMARY KEY,                               -- made on the phone, so a repeat is harmless
  at timestamptz NOT NULL,
  item_id uuid REFERENCES items ON DELETE SET NULL,
  action text NOT NULL,
  origin text,
  extra jsonb NOT NULL DEFAULT '{}'
);
CREATE INDEX IF NOT EXISTS events_at_idx ON events (at);
```

**Request.** `POST /events`

```json
{
  "events": [
    {"id": "0f5e8a0e-8a51-4a0f-9e55-0c6e2f6b1a01", "at": "2026-12-25T08:36:10+05:30", "item_id": "8f0c7a52-3b1e-4a86-9d0e-6f3c2b7a1d44", "action": "done", "origin": "today", "extra": {"why": "new"}},
    {"id": "5b0c5f0a-3a8a-4c57-8b49-6f7f0a2b1a02", "at": "2026-12-25T08:36:41+05:30", "item_id": "1f6f0b7e-2f43-4a0b-8a55-4a1f0f0f7a10", "action": "later", "origin": "card", "extra": {"why": "old", "days": 7}}
  ]
}
```

**Response.** `{"stored": 2}`

- The phone makes the `id`, so sending the same batch twice is harmless: `ON CONFLICT (id) DO NOTHING`.
- `at` is when it happened, not when it arrived.
- An `item_id` that no longer exists is stored as null. Never refuse a batch because of one entry.

| Field | Values |
|---|---|
| `action` | `open`, `done`, `later`, `archive`, `undo`, `original`, `evidence`, `full_text`, `save`, `today_opened`, `notified` |
| `origin` | `notification`, `today`, `card`, `library`, `search`, `share` |
| `extra` | `why` for cards in today's five, `days` for Later, `ms` for `save` (time until "Saved" showed), `kind` for `evidence` |

**What to look at after four weeks**

| Question | From the log | Good enough |
|---|---|---|
| Do you come back? | Days with at least one `done`, `later` or `archive` | 4 days in 7, in weeks 2 to 4 |
| Is five the right number? | Those actions per day that has `today_opened` | 4 or 5 on most of those days |
| Are old cards read, or cleared? | `done` against `later` and `archive`, split by `why` | Old cards are done at least half as often as new ones |
| Is Later a plan or a dodge? | What happens to a card with `why: returning` | Fewer than a third are put off again |
| Does saving feel instant? | `ms` on `save`, and saves that never became `ready` | Under a second, and fewer than 1 in 20 lost |
| Is the card enough? | `original` per kind | No target. This one is for learning |

**Until then.** The app keeps the same entries in a file on the phone and sends them once the endpoint exists.

---

## 12. Example questions

**What it's for.** The search page shows three questions the library can answer (E1). That teaches what can be asked better than an instruction does.

**New field:** `card.question`, at most 60 characters, or null. Ask in the same call: `"question": "<one question, at most 60 characters, that this card fully answers, in the words its owner would use>"`.

The app picks three from different topics among recent cards. The server only stores the text.

**Until then.** That part of Search is left out.

---

## 13 to 19. Smaller things

Found while writing the app spec. They weren't on the original list.

### 13. Topics

D2 gives each card one home: of its own tags, the one used on the most cards. `/tags` can't show that, because it counts a card once under every tag.

`GET /topics`

```json
[
  {"name": "cooking", "count": 23, "last_saved_at": "2026-12-25T13:04:00+05:30", "thumbnail_asset_ids": ["0b7de1c4-52f0-4e0e-8a53-0d8f8f5b6a01", "5a0e3a53-6d0f-4d0c-8f0e-0a3f1c9d2b02", "c2b7c0f6-1a34-4f8d-9d55-7b0f5e6a3c03"]}
]
```

Tested:

```python
# Each card's main topic: of its own tags, the one used on the most cards. Ties go to the alphabet.
MAIN_TOPIC = """
    SELECT DISTINCT ON (it.item_id) it.item_id, t.name AS topic
    FROM item_tags it JOIN tags t ON t.id = it.tag_id
    JOIN (SELECT tag_id, count(*) AS uses FROM item_tags GROUP BY tag_id) u ON u.tag_id = it.tag_id
    ORDER BY it.item_id, u.uses DESC, t.name"""


@app.get("/topics", dependencies=[api])
def topics():
    return q(f"""
        SELECT m.topic AS name, count(*)::int AS count, max(i.saved_at) AS last_saved_at,
               (array_agg(p.id ORDER BY i.saved_at DESC) FILTER (WHERE p.id IS NOT NULL))[1:3] AS thumbnail_asset_ids
        FROM ({MAIN_TOPIC}) m JOIN items i ON i.id = m.item_id AND i.archived_at IS NULL
        LEFT JOIN LATERAL (SELECT a.id FROM assets a WHERE a.item_id = i.id AND a.kind IN ('thumbnail','image','frame')
                           ORDER BY (a.kind <> 'thumbnail'), a.position LIMIT 1) p ON true
        GROUP BY m.topic ORDER BY count(*) DESC, m.topic""")
```

Up to three thumbnails, newest first, and null when no card has a picture. Cards without tags aren't in the list.

Renaming a topic would be `PATCH /tags/{name}` with `{"name": "baking"}`. If the new name exists, the two merge. The app hides that action until it exists. **Until then** for the list: use `/tags` as it is, without dates and pictures, and open a topic with `?tag=`.

### 14. `/health`

G2 and H1 say "home-server answered in 42 ms", "Your server isn't signed in to Instagram" and "6 of 30 used today".

```json
{
  "ok": true,
  "name": "home-server",
  "queue_depth": 0,
  "ai_ok": true,
  "instagram": {"signed_in": false, "paused_until": null, "fetches_today": 6, "daily_cap": 30}
}
```

`name` comes from a new environment variable, `SERVER_NAME`, because inside Docker the host name is a random id. `signed_in` is `os.path.exists(config.IG_COOKIES)`. `ai_ok` comes from change 17. **Until then:** the app shows the address instead of the name, and "6 used today".

### 15. Attempts

F5 says "Tried 3 times, last at 11:06 am", and a row in Library says "Trying again, 2 of 3". Add `job` to the item. It's null once the card is ready:

```json
{"job": {"attempts": 2, "max_attempts": 3, "last_tried_at": "2026-12-25T11:06:00+05:30", "next_try_at": "2026-12-25T11:08:00+05:30"}}
```

As a column in `ITEM_SQL`, tested. Set `updated_at=now()` wherever `jobs` is updated.

```sql
(SELECT jsonb_build_object('attempts', j.attempts, 'max_attempts', 3, 'last_tried_at', j.updated_at,
                          'next_try_at', CASE WHEN j.state='queued' THEN j.run_after END)
FROM jobs j WHERE j.item_id=i.id AND i.status <> 'ready' ORDER BY j.id DESC LIMIT 1) AS job
```

**Until then:** "Trying again" without the numbers.

### 16. Lengths and sizes

- `duration_s` on the item, for YouTube (`info["duration"]`) and stored videos (`ffprobe`). C2 shows "18:24" on the picture and "18 min" beside Transcript.
- `bytes` in `assets[]` of `GET /items/{id}`. The column is already filled. C5 shows "2.1 MB".
- A `thumbnail` asset for PDFs: page 1, 320 wide. Without it a PDF only shows an icon.

**Until then:** the app leaves them out.

### 17. When the AI bridge is down

This one is worth doing early. The AI bridge runs outside Docker and doesn't come back by itself after the machine restarts. Everything saved in the meantime fails three times within a few minutes, and each item then has to be retried by hand. Instagram posts are downloaded again for every try, which uses up the daily 30. And a post that downloaded perfectly well ends as `needs_capture`, asking for screenshots nobody needs.

- Give this failure its own type. In `llm.py`: `class AIDown(RuntimeError)`, and the last line of `chat` becomes `raise AIDown(f"LLM call failed: {last}")`. Keep those three words, because the app recognises them.
- `AIDown` puts the item back in the queue without using up one of its tries.
- The worker thread then waits. Once a minute it makes one tiny call, and carries on when that's answered. Nothing is downloaded while no card can be made.
- Keep the state in `kv` under `ai_down_since`, so `/health` can report `ai_ok`.

In `worker.run_job`. The SQL is tested, the waiting isn't:

```python
except llm.AIDown as e:  # nothing is wrong with the item
    q("""UPDATE jobs SET state='queued', attempts=GREATEST(attempts-1, 0), last_error=%s, updated_at=now(),
           run_after=now() + interval '1 minute' WHERE id=%s""", (str(e), job["id"]))
    q("UPDATE items SET status='queued', error=%s WHERE id=%s", (str(e), item["id"]))
    wait_for_ai()


def wait_for_ai():
    q("""INSERT INTO kv (key, value) VALUES ('ai_down_since', %s) ON CONFLICT (key) DO NOTHING""",
      (datetime.now(timezone.utc).isoformat(),))
    while True:
        try:
            llm.chat([{"role": "user", "content": "Reply with OK."}], retries=0)
            q("DELETE FROM kv WHERE key='ai_down_since'")
            return
        except Exception:
            time.sleep(60)
```

**Until then:** the app shows "The AI that writes your cards isn't answering. It may not be running on your server." with Try again.

### 18. Collections count archived cards, but the list hides them

`GET /collections` counts every card. `GET /items?collection=…` leaves archived ones out, so "12 cards" can open a page with 11. Someone who files a card by hand and later archives it from Today still expects to find it there. So `GET /items?collection=…&state=any` should list them all, and the app marks the archived ones. **Until then:** the app asks twice, with `filter=all` and `filter=archived`, and merges the two by `saved_at`.

### 19. Clean-up order

`/cleanup` returns the oldest first, at most 100. The app shows them in that order. If there are exactly 100, it says "100 cards or more".

---

## What not to add

- A count of everything unread, or anything that could become a streak. Nothing on screen uses them. In seven studies, people used something less once a streak they could see was broken (Silverman and Barasch, 2023).
- A second notification, or a "top up" when the five are done. The day is meant to end.
- An answer from general knowledge when the library has none. `covered: false` is the right answer.
