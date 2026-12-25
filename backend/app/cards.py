"""Digest card generation, tagging and search indexing."""
import json
import re
import threading

from . import config, llm
from .db import q, q1

PROMPT_VERSION = 3
MAX_INPUT_CHARS = 48_000
SECTION_CHARS = 24_000
SHORT_TITLE_CHARS = 28
QUESTION_CHARS = 60

CARD_SYSTEM = """You write the digest card for one saved item in a personal library. The reader saved \
this to come back to later; the card is the 60-second version that lets them get the value without \
opening the original.

You receive everything extracted from the item, each part labelled by where it came from (caption, \
slide number, on-screen text with a timestamp, speech transcript, article text).

Reply with one JSON object and nothing else:
{
  "title": "<the source's own title if one is given; otherwise a plain, specific title of at most 10 words>",
  "short_title": "<a complete, natural phrase of at most 28 characters naming the subject, such as 'Cold brew at 1:8' or 'Habits for deep work'; it must read as finished, never cut off mid-phrase; no trailing punctuation>",
  "gist": "<at most three sentences: what this is and why it is worth the reader's time>",
  "question": "<one question, at most 60 characters, that this card fully answers, in the words its owner would use>",
  "key_points": [{"text": "<one concrete point>", "t": <seconds into the video where it is made, or null>, "from": "<label of the part it came from>", "quote": "<words copied from that part, or null>"}],
  "steps": [{"text": "<one step>", "t": <seconds, or null>, "from": "<label>", "quote": "<words, or null>"}],
  "tags": ["<tag>"],
  "low_confidence": <true or false>
}

Rules:
- State only what the content says. Never add advice, facts or numbers that are not in it.
- key_points: three to seven. Each one must be useful by itself: give the actual tip, number, name, \
tool, ingredient or claim, not a description of the fact that the content mentions it.
- For a carousel or multi-slide post, follow slide order so the sequence reads as one whole.
- "t": only for video or audio, taken from the [mm:ss] timestamps, converted to seconds. Otherwise null.
- "from": the label between the === marks of the part the point came from, copied exactly, for example \
"SLIDE 4" or "PAGE 14". If it draws on several parts, name the one that says it most directly. In \
condensed text, use the label in square brackets at the start of the line, and take the quote from \
the words in double quotes at the end of the line.
- "quote": 4 to 20 consecutive words from that part that back up the point, copied exactly as written \
there, in the source's own language. Never reword or join pieces. Null if no run of words does.
- steps: fill only when the content is a how-to, recipe, routine or workflow; give the full ordered \
steps with quantities and settings. Otherwise an empty list. Steps do not need repeating in key_points.
- tags: three to five lowercase topic tags, one or two words each. Reuse tags from the existing list \
when they fit; invent a new one only when none fits.
- low_confidence: true when the extracted text is thin, garbled, mostly missing, or you had to guess \
at the meaning. A short note or short post that is complete as written is not low confidence.
- Write in English, in plain words, whatever language the source uses. Keep names and terms as given. \
Quotes are the exception: they stay exactly as the source has them."""

SECTION_SYSTEM = """You are condensing one section of a long item so it can be summarised as a whole \
later. List every substantive point, fact, number, name and step in this section as short bullet \
lines, in order, up to 15 lines. Start every line with the label of the part it came from in square \
brackets, copied exactly, for example [PAGE 14], followed by any [mm:ss] timestamp. Keep the source's \
own wording wherever you can, and end every line with the 5 to 15 consecutive words of the text that \
best back it up, copied exactly, in double quotes. State only what the text says."""


def content_rows(item_id):
    """The item's extracted parts in the order the model reads them."""
    order = {"caption": 0, "body": 1, "ocr": 2, "transcript": 3}
    rows = q("SELECT kind, label, text, position, start_ms FROM contents WHERE item_id=%s", (item_id,))
    rows.sort(key=lambda r: (order.get(r["kind"], 9), r["position"]))
    return rows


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


def _condense(rows):
    sections = _sections(rows)
    parts = []
    for n, section in enumerate(sections, 1):
        summary = llm.chat([{"role": "system", "content": SECTION_SYSTEM},
                            {"role": "user", "content": section}])
        parts.append(f"=== SECTION {n} OF {len(sections)} (condensed) ===\n{summary}")
    return "\n\n".join(parts)


# --- where each point came from ---------------------------------------------

_NUMBERED = {"SLIDE": "slide", "SCREENSHOT": "shot", "PAGE": "page", "POST": "post", "ATTACHMENT": "picture", "IMAGE": "picture"}


def find_span(quote, text):
    """(start, end) of the quote in the text, or None. Ignores case, spacing and punctuation."""
    words = re.findall(r"\w+", quote or "")
    if len(words) < 4:
        return None
    m = re.search(r"(?<!\w)" + r"[\W_]+".join(map(re.escape, words)), text, re.I)
    if not m:
        return None
    end = m.end()
    while end < len(text) and not text[end].isspace():  # keep the last word whole, with its full stop
        end += 1
    return m.start(), m.start() + len(text[m.start():end].rstrip("\"'”’)]"))


def find_quote(quote, text):
    """The quote exactly as it stands in the text, or None."""
    span = find_span(quote, text)
    return text[span[0]:span[1]] if span else None


def _bare(label):
    """A label as the model may repeat it: no === marks or brackets, no trailing "(timestamps are mm:ss)"."""
    return re.sub(r"\s*\([^)]*\)\s*$", "", str(label or "").strip().strip("=[]").strip()).upper()


def source_of(claim, item, contents, assets):
    """Turn what the model says about a point into something the app can open. None beats a guess.

    claim: {"from": "<part label>", "t": seconds or None, "quote": "<words>" or None}
    contents: this item's contents rows. assets: its image, video and frame assets, by position.
    """
    want = _bare(claim.get("from"))
    part = next((c for c in contents if _bare(c["label"]) == want), None)
    if not part or part["label"] == "NOTE":
        return None
    label = part["label"].upper()
    media = [a for a in assets if a["kind"] in ("image", "video")]
    # A time only means something in a part that has a timeline.
    timed = (any(w in label for w in ("VIDEO", "SPEECH", "ON-SCREEN", "TRANSCRIPT"))
             and not label.endswith(("DESCRIPTION", "VISUALS")))
    t = claim.get("t")
    t_ms = None
    if timed:
        t_ms = int(float(t) * 1000) if isinstance(t, (int, float)) and t > 0 else part["start_ms"] or None
    out = {"content_label": part["label"]}
    quote = find_quote(claim.get("quote"), part["text"])
    if quote:
        out["quote"] = quote
    if t_ms:
        out["t_ms"] = t_ms

    m = re.match(r"(SLIDE|SCREENSHOT|PAGE|POST|ATTACHMENT|IMAGE) (\d+)", label)
    if m:
        kind, n = _NUMBERED[m.group(1)], int(m.group(2))
        out.update(kind=kind, n=n)
        if kind == "page":  # a scanned page was read from a picture, which is worth showing
            hit = next((a for a in assets if a["kind"] == "frame" and a["position"] == n), None)
        elif kind == "post":
            hit = None
        else:
            hit = media[n - 1] if n <= len(media) else None
        if hit:
            out["asset_id"] = str(hit["id"])
        return out
    if label == "IMAGE" and media:  # the only picture in the item
        kind = "shot" if media[0]["origin"] == "upload" else "slide" if item["source_type"] == "instagram_post" else "picture"
        return {**out, "kind": kind, "n": 1, "asset_id": str(media[0]["id"])}
    if label.startswith("VIDEO") and label != "VIDEO DESCRIPTION":
        if not t_ms:
            return None
        if media:  # a stored video; for YouTube the app opens the link instead
            out["asset_id"] = str(media[0]["id"])
        return {**out, "kind": "time"}
    if label in ("CAPTION", "VIDEO DESCRIPTION"):
        return {**out, "kind": "caption" if label == "CAPTION" else "description"}
    return {**out, "kind": "quote"} if quote else None  # articles and single posts need the exact words


_DANGLING = {"a", "an", "the", "and", "or", "of", "to", "in", "on", "for", "with", "at", "by", "from",
             "vs", "is", "are", "your", "how", "why", "what", "&"}


def short_title(text, limit=SHORT_TITLE_CHARS):
    """At most `limit` characters, cut at a word and never ending on "the" or "of". None if little is left."""
    text = re.sub(r"\s+", " ", str(text or "")).strip().rstrip(" .,;:!-–—")
    if len(text) <= limit:
        return text or None
    words = text[:text.rfind(" ", 0, limit + 1)].split() if " " in text[:limit + 1] else []
    while words and words[-1].lower().strip(",;:") in _DANGLING:
        words.pop()
    text = " ".join(words).rstrip(" .,;:!-–—")
    return text if len(words) >= 2 else None


def generate(item, keep_tags=False):
    rows = content_rows(item["id"])
    text = "\n\n".join(f"=== {r['label']} ===\n{r['text']}" for r in rows)
    if len(text.strip()) < 20:
        raise RuntimeError("Nothing readable could be extracted from this item.")
    if len(text) > MAX_INPUT_CHARS:
        text = _condense(rows)
    existing = [r["name"] for r in q(
        "SELECT t.name FROM tags t JOIN item_tags it ON it.tag_id=t.id GROUP BY t.name ORDER BY count(*) DESC LIMIT 60")]
    header = (f"Source type: {item['source_type']}\n"
              f"Source title: {item['title'] or '(none given)'}\n"
              f"Author: {item['author'] or '(unknown)'}\n"
              f"Existing tags: {', '.join(existing) or '(none yet)'}\n\n")
    card = llm.chat_json([{"role": "system", "content": CARD_SYSTEM},
                          {"role": "user", "content": header + text}])
    assets = q("""SELECT id, kind, origin, position FROM assets
                  WHERE item_id=%s AND kind IN ('image','video','frame') ORDER BY position, path""", (item["id"],))

    points = []
    for p in card.get("key_points") or []:
        if isinstance(p, str):
            p = {"text": p, "t": None}
        if isinstance(p, dict) and str(p.get("text") or "").strip():
            t = p.get("t")
            points.append({"text": str(p["text"]).strip(),
                           "t_ms": int(float(t) * 1000) if isinstance(t, (int, float)) and t > 0 else None,
                           "src": source_of(p, item, rows, assets)})
    steps, step_src = [], []
    for s in card.get("steps") or []:
        s = s if isinstance(s, dict) else {"text": s}
        if str(s.get("text") or "").strip():
            steps.append(str(s["text"]).strip())
            step_src.append(source_of(s, item, rows, assets))
    gist = str(card.get("gist") or "").strip()
    if not gist:
        raise RuntimeError("The model returned a card without a gist.")
    words = len(re.findall(r"\w+", " ".join([gist] + [p["text"] for p in points] + steps)))
    read_time_s = max(10, round(words / 230 * 60 / 5) * 5)
    question = re.sub(r"\s+", " ", str(card.get("question") or "")).strip()
    if not 0 < len(question) <= QUESTION_CHARS:  # a question cut short reads worse than none
        question = None

    q("""INSERT INTO cards (item_id, gist, key_points, steps, step_src, short_title, question,
                            read_time_s, low_confidence, model, prompt_version)
         VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)
         ON CONFLICT (item_id) DO UPDATE SET gist=EXCLUDED.gist, key_points=EXCLUDED.key_points,
           steps=EXCLUDED.steps, step_src=EXCLUDED.step_src, short_title=EXCLUDED.short_title,
           question=EXCLUDED.question, read_time_s=EXCLUDED.read_time_s,
           low_confidence=EXCLUDED.low_confidence, model=EXCLUDED.model, prompt_version=EXCLUDED.prompt_version""",
      (item["id"], gist, json.dumps(points), json.dumps(steps), json.dumps(step_src),
       short_title(card.get("short_title")), question, read_time_s,
       bool(card.get("low_confidence")) and item["source_type"] != "note", config.LLM_MODEL_CARD, PROMPT_VERSION))
    if not item["title"] and card.get("title"):
        q("UPDATE items SET title=%s WHERE id=%s", (str(card["title"]).strip()[:300], item["id"]))
    if not keep_tags:
        set_tags(item["id"], card.get("tags") or [])
    return {"gist": gist, "key_points": points, "steps": steps, "step_src": step_src}


def set_tags(item_id, names):
    names = list(dict.fromkeys(re.sub(r"\s+", " ", str(n)).strip().lower()[:40] for n in names))[:8]
    q("DELETE FROM item_tags WHERE item_id=%s", (item_id,))
    for name in filter(None, names):
        tag = q1("""INSERT INTO tags (name) VALUES (%s)
                    ON CONFLICT (name) DO UPDATE SET name=EXCLUDED.name RETURNING id""", (name,))
        q("INSERT INTO item_tags (item_id, tag_id) VALUES (%s,%s) ON CONFLICT DO NOTHING", (item_id, tag["id"]))
    q("DELETE FROM tags WHERE id NOT IN (SELECT tag_id FROM item_tags)")


# --- search index -----------------------------------------------------------

_embedder = None
_embed_lock = threading.Lock()


def embed(texts):
    """384-dimension multilingual embeddings, computed locally. Returns None if unavailable."""
    global _embedder
    try:
        with _embed_lock:
            if _embedder is None:
                from fastembed import TextEmbedding
                _embedder = TextEmbedding(config.EMBED_MODEL)
        return [v.tolist() for v in _embedder.embed(texts)]
    except Exception as e:
        print(f"[embed] embeddings unavailable, keyword search only: {e}", flush=True)
        return None


def vec_literal(v):
    return "[" + ",".join(f"{x:.6f}" for x in v) + "]"


def _split(text, size=900, overlap=120):
    text = text.strip()
    out, start = [], 0
    while start < len(text):
        end = min(len(text), start + size)
        if end < len(text):
            cut = max(text.rfind("\n", start, end), text.rfind(". ", start, end))
            if cut > start + size // 2:
                end = cut + 1
        out.append(text[start:end].strip())
        if end >= len(text):
            break
        start = end - overlap
    return [c for c in out if c]


def index(item_id):
    item = q1("SELECT title, author FROM items WHERE id=%s", (item_id,))
    card = q1("SELECT gist, key_points, steps FROM cards WHERE item_id=%s", (item_id,))
    head = f"{item['title'] or ''}\n"
    chunks = []
    if card:
        chunks.append(head + card["gist"] + "\n" + "\n".join(p["text"] for p in card["key_points"])
                      + "\n" + "\n".join(card["steps"]))
    for row in q("SELECT text FROM contents WHERE item_id=%s ORDER BY position", (item_id,)):
        chunks += [head + c for c in _split(row["text"])]
    chunks = chunks[:200]
    vectors = embed(chunks) if chunks else None
    q("DELETE FROM chunks WHERE item_id=%s", (item_id,))
    for i, text in enumerate(chunks):
        q("INSERT INTO chunks (item_id, text, embedding) VALUES (%s,%s,%s::vector)",
          (item_id, text, vec_literal(vectors[i]) if vectors else None))
