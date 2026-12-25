"""REST API: accepts saves and uploads, serves cards, search, ask, digest and media."""
import base64
import hmac
import io
import json
import mimetypes
import os
import random
import re
import shutil
import zipfile
from contextlib import asynccontextmanager
from datetime import date, datetime, time, timedelta, timezone
from itertools import zip_longest
from pathlib import Path
from typing import List, Optional
from uuid import UUID, uuid4
from zoneinfo import ZoneInfo

from fastapi import Depends, FastAPI, File, Form, HTTPException, Query, Request, Response, UploadFile
from fastapi.responses import FileResponse, JSONResponse
from PIL import Image, ImageOps
from pydantic import BaseModel

from . import cards, config, db, llm, urls
from .db import q, q1
from .extract.social import ig_state
from .store import abs_path, add_asset, item_dir, kind_for


@asynccontextmanager
async def lifespan(_app):
    db.init()
    yield


def auth(request: Request, token: Optional[str] = Query(None)):
    given = request.headers.get("authorization", "").removeprefix("Bearer ").strip() or token or ""
    if not hmac.compare_digest(given, config.API_TOKEN):
        raise HTTPException(401, "bad token")


app = FastAPI(title="save-for-later", lifespan=lifespan)
api = Depends(auth)


@app.exception_handler(llm.AIDown)
def ai_down(_request, exc):
    return JSONResponse({"detail": str(exc)}, status_code=503)


def today():
    return datetime.now(ZoneInfo(config.TZ_NAME)).date()


def midnight(day):
    return datetime.combine(day, time.min, ZoneInfo(config.TZ_NAME))


# Each card's main topic: of its own tags, the one used on the most cards. Ties go to the alphabet.
MAIN_TOPIC = """
    SELECT DISTINCT ON (it.item_id) it.item_id, t.name AS topic
    FROM item_tags it JOIN tags t ON t.id = it.tag_id
    JOIN (SELECT tag_id, count(*) AS uses FROM item_tags GROUP BY tag_id) u ON u.tag_id = it.tag_id
    ORDER BY it.item_id, u.uses DESC, t.name"""

ITEM_SQL = """
SELECT i.id, i.source_url, i.source_type, i.status, i.title, i.author, i.saved_at, i.read_at,
       i.archived_at, i.snoozed_until,
       CASE WHEN i.snoozed_until > now() THEN i.snoozed_until::date END AS returns_on,
       i.error, i.retry_at,
       (SELECT jsonb_build_object('attempts', j.attempts, 'max_attempts', """ + str(config.MAX_ATTEMPTS) + """,
                                  'last_tried_at', j.updated_at,
                                  'next_try_at', CASE WHEN j.state='queued' THEN j.run_after END)
          FROM jobs j WHERE j.item_id=i.id AND i.status <> 'ready' ORDER BY j.id DESC LIMIT 1) AS job,
       i.duration_s,
       (SELECT a.id FROM assets a WHERE a.item_id=i.id AND a.kind IN ('thumbnail','image','frame')
         ORDER BY (a.kind <> 'thumbnail'), a.position LIMIT 1) AS thumbnail_asset_id,
       (SELECT t.name FROM item_tags it JOIN tags t ON t.id=it.tag_id WHERE it.item_id=i.id
         ORDER BY (SELECT count(*) FROM item_tags x WHERE x.tag_id=t.id) DESC, t.name LIMIT 1) AS topic,
       COALESCE((SELECT array_agg(t.name ORDER BY t.name) FROM item_tags it JOIN tags t ON t.id=it.tag_id
                 WHERE it.item_id=i.id), '{}') AS tags,
       (SELECT jsonb_build_object('gist', c.gist, 'short_title', c.short_title, 'question', c.question,
                                  'key_points', c.key_points, 'steps', c.steps, 'step_src', c.step_src,
                                  'read_time_s', c.read_time_s, 'low_confidence', c.low_confidence)
          FROM cards c WHERE c.item_id=i.id) AS card,
       COALESCE((SELECT jsonb_agg(jsonb_build_object('id', co.id, 'name', co.name) ORDER BY co.name)
                 FROM collection_items ci JOIN collections co ON co.id=ci.collection_id
                 WHERE ci.item_id=i.id), '[]'::jsonb) AS collections
FROM items i
"""


def items_by_ids(ids):
    """Items in the order of the given ids."""
    if not ids:
        return []
    rows = {r["id"]: r for r in q(ITEM_SQL + " WHERE i.id = ANY(%s)", (list(ids),))}
    return [rows[i] for i in ids if i in rows]


def get_item(item_id):
    try:
        row = q1(ITEM_SQL + " WHERE i.id=%s", (item_id,))
    except Exception:
        row = None
    if not row:
        raise HTTPException(404, "no such item")
    return row


def enqueue(item_id):
    # A newer request replaces whatever was waiting, so the card is not made twice.
    q("""UPDATE jobs SET state='failed', last_error='superseded', updated_at=now()
         WHERE item_id=%s AND state='queued'""", (item_id,))
    q("UPDATE items SET status='queued', error=NULL, retry_at=NULL WHERE id=%s", (item_id,))
    q("INSERT INTO jobs (item_id) VALUES (%s)", (item_id,))


# --- saving -------------------------------------------------------------------

class SaveBody(BaseModel):
    url: Optional[str] = None
    text: Optional[str] = None


@app.post("/items", dependencies=[api])
def save(body: SaveBody):
    url = urls.first_url(body.url or "") or urls.first_url(body.text or "")
    if url:
        canonical = urls.canonical(url)
        existing = q1("SELECT id, status FROM items WHERE canonical_url=%s", (canonical,))
        if existing:
            return save_again(existing)
        row = q1("""INSERT INTO items (source_url, canonical_url, source_type)
                    VALUES (%s,%s,%s) RETURNING id""", (url, canonical, urls.detect(url)))
    else:
        text = (body.text or "").strip()
        if not text:
            raise HTTPException(422, "give a url or some text")
        row = q1("INSERT INTO items (source_type, note_text) VALUES ('note', %s) RETURNING id", (text,))
    enqueue(row["id"])
    return {"id": row["id"], "status": "queued", "duplicate": False}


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


@app.post("/items/upload", dependencies=[api])
def upload(files: List[UploadFile] = File(...), item_id: Optional[str] = Form(None)):
    kinds = []
    for f in files:
        mime = f.content_type if kind_for(f.content_type) else mimetypes.guess_type(f.filename or "")[0]
        if not kind_for(mime):
            raise HTTPException(415, f"unsupported file type: {f.content_type or f.filename}")
        kinds.append((f, mime, kind_for(mime)))
    if item_id:
        get_item(item_id)
        start = q1("SELECT COALESCE(max(position), 0) n FROM assets WHERE item_id=%s AND origin='upload'",
                   (item_id,))["n"]
    else:
        only = {k for _, _, k in kinds}
        source_type = "pdf" if only == {"pdf"} else "video" if only == {"video"} else "image"
        item_id = q1("INSERT INTO items (source_type) VALUES (%s) RETURNING id", (source_type,))["id"]
        start = 0
    folder = item_dir(item_id)
    for n, (f, mime, kind) in enumerate(kinds, start + 1):
        ext = mimetypes.guess_extension(mime) or ""
        dest = folder / f"upload_{n:02d}{ext}"
        with dest.open("wb") as out:
            shutil.copyfileobj(f.file, out)
        add_asset(item_id, dest, kind=kind, origin="upload", position=n, mime=mime)
    enqueue(item_id)
    return {"id": item_id, "status": "queued"}


# --- reading ------------------------------------------------------------------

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


@app.get("/items", dependencies=[api])
def list_items(filter: str = "all", state: Optional[str] = None, type: Optional[str] = None,
               topic: Optional[str] = None, tag: Optional[str] = None, collection: Optional[str] = None,
               saved_after: Optional[date] = None, saved_before: Optional[date] = None,
               cursor: Optional[str] = None, limit: int = Query(30, ge=1, le=100)):
    if state is None:  # the older parameter: anything it does not know means "all"
        state = filter if filter in ("unread", "needs_capture", "archived") else "all"
    where, params = item_filter(state, type, topic, saved_after, saved_before)
    if tag:
        where += (" AND EXISTS (SELECT 1 FROM item_tags it JOIN tags t ON t.id=it.tag_id "
                  "WHERE it.item_id=i.id AND t.name=%s)")
        params.append(tag)
    if collection:
        where += (" AND EXISTS (SELECT 1 FROM collection_items ci WHERE ci.item_id=i.id "
                  "AND ci.collection_id::text=%s)")
        params.append(collection)
    total = None
    if cursor:
        try:
            saved_at, last_id = base64.urlsafe_b64decode(cursor).decode().split("|")
        except Exception:
            raise HTTPException(422, "bad cursor")
        where += " AND (i.saved_at, i.id) < (%s::timestamptz, %s::uuid)"
        params += [saved_at, last_id]
    else:
        total = q1("SELECT count(*)::int AS n FROM items i WHERE " + where, params)["n"]
    rows = q(ITEM_SQL + " WHERE " + where + " ORDER BY i.saved_at DESC, i.id DESC LIMIT %s",
             params + [limit + 1])
    next_cursor = None
    if len(rows) > limit:
        rows = rows[:limit]
        last = rows[-1]
        next_cursor = base64.urlsafe_b64encode(f"{last['saved_at'].isoformat()}|{last['id']}".encode()).decode()
    return {"items": rows, "next_cursor": next_cursor, "total": total}


@app.get("/items/{item_id}", dependencies=[api])
def item_detail(item_id: str):
    row = get_item(item_id)
    row["contents"] = q("""SELECT kind, label, text, position, start_ms FROM contents WHERE item_id=%s
                           ORDER BY array_position(ARRAY['caption','body','ocr','transcript'], kind), position""",
                        (item_id,))
    row["assets"] = q("""SELECT id, kind, mime, position, bytes FROM assets
                         WHERE item_id=%s AND kind <> 'html' ORDER BY position""", (item_id,))
    return row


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
        # Midnight at the start of the day, so the card is in that day's batch whenever it is fetched.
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


@app.delete("/items/{item_id}", status_code=204, dependencies=[api])
def delete_item(item_id: str):
    row = get_item(item_id)
    q("DELETE FROM items WHERE id=%s", (item_id,))
    shutil.rmtree(item_dir(row["id"]), ignore_errors=True)
    return Response(status_code=204)


@app.post("/items/{item_id}/reprocess", dependencies=[api])
def reprocess(item_id: str):
    get_item(item_id)
    enqueue(item_id)
    return {"id": item_id, "status": "queued"}


@app.get("/tags", dependencies=[api])
def tags():
    return q("""SELECT t.name, count(*)::int AS count FROM tags t
                JOIN item_tags it ON it.tag_id=t.id JOIN items i ON i.id=it.item_id
                WHERE i.archived_at IS NULL GROUP BY t.name ORDER BY count(*) DESC, t.name""")


class TagBody(BaseModel):
    name: str


@app.patch("/tags/{name:path}", dependencies=[api])
def rename_tag(name: str, body: TagBody):
    """Rename a tag everywhere. If the new name is already a tag, the two merge."""
    old = q1("SELECT id FROM tags WHERE name=%s", (name,))
    if not old:
        raise HTTPException(404, "no such tag")
    new = re.sub(r"\s+", " ", body.name).strip().lower()[:40]
    if not new:
        raise HTTPException(422, "give a name")
    if new != name:
        other = q1("SELECT id FROM tags WHERE name=%s", (new,))
        if other:
            q("""INSERT INTO item_tags (item_id, tag_id) SELECT item_id, %s FROM item_tags WHERE tag_id=%s
                 ON CONFLICT DO NOTHING""", (other["id"], old["id"]))
            q("DELETE FROM tags WHERE id=%s", (old["id"],))
        else:
            q("UPDATE tags SET name=%s WHERE id=%s", (new, old["id"]))
    return q1("""SELECT t.name, count(it.item_id)::int AS count FROM tags t
                 LEFT JOIN item_tags it ON it.tag_id=t.id WHERE t.name=%s GROUP BY t.name""", (new,))


@app.get("/topics", dependencies=[api])
def topics():
    """Each card under one topic, unlike /tags, which counts a card once under every tag."""
    return q(f"""
        SELECT m.topic AS name, count(*)::int AS count, max(i.saved_at) AS last_saved_at,
               (array_agg(p.id ORDER BY i.saved_at DESC) FILTER (WHERE p.id IS NOT NULL))[1:3] AS thumbnail_asset_ids
        FROM ({MAIN_TOPIC}) m JOIN items i ON i.id = m.item_id AND i.archived_at IS NULL
        LEFT JOIN LATERAL (SELECT a.id FROM assets a WHERE a.item_id = i.id AND a.kind IN ('thumbnail','image','frame')
                           ORDER BY (a.kind <> 'thumbnail'), a.position LIMIT 1) p ON true
        GROUP BY m.topic ORDER BY count(*) DESC, m.topic""")


WIDTHS = (160, 320, 1080)
VARIANTS = Path("/tmp/sfl-variants")  # made on demand and safe to lose, so not in the backed-up media folder
FOREVER = {"Cache-Control": "private, max-age=31536000, immutable"}  # an asset never changes once it has an id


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


@app.get("/media/{asset_id}", dependencies=[api])
def media(asset_id: str, w: Optional[int] = None):
    try:
        asset = q1("SELECT * FROM assets WHERE id=%s", (asset_id,))
    except Exception:
        asset = None
    if not asset or not abs_path(asset).exists():
        raise HTTPException(404, "no such file")
    if w is None:
        return FileResponse(abs_path(asset), media_type=asset["mime"], headers=FOREVER)
    if w not in WIDTHS:
        raise HTTPException(422, "w must be 160, 320 or 1080")
    if asset["kind"] == "video":
        # A video's picture is its first stored frame (frames sit at position * 100 onwards).
        asset = q1("""SELECT * FROM assets WHERE item_id=%s AND kind='frame' AND position >= %s AND position < %s
                      ORDER BY position LIMIT 1""",
                   (asset["item_id"], asset["position"] * 100, asset["position"] * 100 + 100))
        if not asset or not abs_path(asset).exists():
            raise HTTPException(404, "no picture for this video")
    try:
        return FileResponse(variant(asset, w), media_type="image/webp", headers=FOREVER)
    except OSError:  # not a picture: a PDF, audio, a page snapshot
        raise HTTPException(404, "no picture for this file")


# --- collections ---------------------------------------------------------------

class CollectionBody(BaseModel):
    name: str


def _collection(collection_id):
    row = q1("SELECT id, name FROM collections WHERE id::text=%s", (collection_id,))
    if not row:
        raise HTTPException(404, "no such collection")
    return row


@app.get("/collections", dependencies=[api])
def collections():
    return q("""SELECT c.id, c.name, count(ci.item_id)::int AS count FROM collections c
                LEFT JOIN collection_items ci ON ci.collection_id=c.id
                GROUP BY c.id ORDER BY c.name""")


@app.post("/collections", dependencies=[api])
def create_collection(body: CollectionBody):
    name = re.sub(r"\s+", " ", body.name).strip()[:80]
    if not name:
        raise HTTPException(422, "give a name")
    row = q1("""INSERT INTO collections (name) VALUES (%s)
                ON CONFLICT (name) DO UPDATE SET name=EXCLUDED.name RETURNING id, name""", (name,))
    return {**row, "count": q1("SELECT count(*)::int n FROM collection_items WHERE collection_id=%s",
                               (row["id"],))["n"]}


@app.patch("/collections/{collection_id}", dependencies=[api])
def rename_collection(collection_id: str, body: CollectionBody):
    row = _collection(collection_id)
    name = re.sub(r"\s+", " ", body.name).strip()[:80]
    if not name or q1("SELECT 1 FROM collections WHERE name=%s AND id<>%s", (name, row["id"])):
        raise HTTPException(409, "that name is empty or already used")
    q("UPDATE collections SET name=%s WHERE id=%s", (name, row["id"]))
    return {"id": row["id"], "name": name}


@app.delete("/collections/{collection_id}", status_code=204, dependencies=[api])
def delete_collection(collection_id: str):
    q("DELETE FROM collections WHERE id=%s", (_collection(collection_id)["id"],))
    return Response(status_code=204)


@app.put("/collections/{collection_id}/items/{item_id}", dependencies=[api])
def add_to_collection(collection_id: str, item_id: str):
    row = _collection(collection_id)
    get_item(item_id)
    q("INSERT INTO collection_items (collection_id, item_id) VALUES (%s,%s) ON CONFLICT DO NOTHING",
      (row["id"], item_id))
    return get_item(item_id)


@app.delete("/collections/{collection_id}/items/{item_id}", dependencies=[api])
def remove_from_collection(collection_id: str, item_id: str):
    row = _collection(collection_id)
    get_item(item_id)
    q("DELETE FROM collection_items WHERE collection_id=%s AND item_id=%s", (row["id"], item_id))
    return get_item(item_id)


# --- clean-up prompt -------------------------------------------------------------

STALE = ("FROM items WHERE status='ready' AND read_at IS NULL AND archived_at IS NULL "
         "AND saved_at < now() - interval '60 days' "
         "AND (snoozed_until IS NULL OR snoozed_until <= now())")


@app.get("/cleanup", dependencies=[api])
def cleanup():
    """Cards still unread after 60 days, offered for archiving at most once a week."""
    ids = [r["id"] for r in q(f"SELECT id {STALE} ORDER BY saved_at LIMIT 100")]
    last = q1("SELECT value FROM kv WHERE key='cleanup_prompted_at'")
    recent = last and datetime.fromisoformat(last["value"]) > datetime.now(timezone.utc) - timedelta(days=7)
    return {"due": bool(ids) and not recent, "items": items_by_ids(ids)}


class CleanupBody(BaseModel):
    archive_ids: List[str] = []


@app.post("/cleanup", dependencies=[api])
def cleanup_done(body: CleanupBody):
    """Archive the chosen cards (possibly none) and do not prompt again for a week."""
    archived = q("UPDATE items SET archived_at=now() WHERE id::text = ANY(%s) AND archived_at IS NULL RETURNING id",
                 (body.archive_ids,))
    q("""INSERT INTO kv (key, value) VALUES ('cleanup_prompted_at', %s)
         ON CONFLICT (key) DO UPDATE SET value=EXCLUDED.value""", (datetime.now(timezone.utc).isoformat(),))
    return {"archived": len(archived)}


# --- Markdown export -------------------------------------------------------------

def _yaml(value):
    return '"' + str(value or "").replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ") + '"'


def to_markdown(item, contents=None):
    card = item["card"] or {}
    lines = ["---", f"title: {_yaml(item['title'] or 'Untitled')}", f"source: {_yaml(item['source_url'])}",
             f"type: {item['source_type']}", f"author: {_yaml(item['author'])}",
             f"saved: {item['saved_at'].date().isoformat()}",
             "tags: [" + ", ".join(_yaml(t) for t in item["tags"]) + "]", "---", "",
             f"# {item['title'] or 'Untitled'}", ""]
    if card.get("low_confidence"):
        lines += ["> This card may be incomplete: the source could only be partly read.", ""]
    if card.get("gist"):
        lines += [card["gist"], ""]
    if card.get("key_points"):
        lines += ["## Key points", ""]
        for p in card["key_points"]:
            stamp = f" ({p['t_ms'] // 60000}:{p['t_ms'] // 1000 % 60:02d})" if p.get("t_ms") else ""
            lines.append(f"- {p['text']}{stamp}")
        lines.append("")
    if card.get("steps"):
        lines += ["## Steps", ""] + [f"{n}. {s}" for n, s in enumerate(card["steps"], 1)] + [""]
    if item["source_url"]:
        lines += [f"[Open original]({item['source_url']})", ""]
    if contents:
        lines += ["## Full extracted text", ""]
        for c in contents:
            lines += [f"### {c['label'].title()}", "", c["text"], ""]
    return "\n".join(lines)


def _slug(item):
    name = re.sub(r"[^\w\s-]", "", item["title"] or "untitled").strip().lower()
    return re.sub(r"[\s_-]+", "-", name)[:60] or "untitled"


@app.get("/items/{item_id}/export.md", dependencies=[api])
def export_item(item_id: str):
    item = get_item(item_id)
    contents = q("""SELECT label, text FROM contents WHERE item_id=%s
                    ORDER BY array_position(ARRAY['caption','body','ocr','transcript'], kind), position""",
                 (item_id,))
    return Response(to_markdown(item, contents), media_type="text/markdown; charset=utf-8",
                    headers={"Content-Disposition": f'attachment; filename="{_slug(item)}.md"'})


@app.get("/export.zip", dependencies=[api])
def export_all(full_text: bool = False):
    """Every ready card as a Markdown file, including archived ones."""
    buf = io.BytesIO()
    rows = q(ITEM_SQL + " WHERE i.status='ready' ORDER BY i.saved_at")
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
        for item in rows:
            contents = q("SELECT label, text FROM contents WHERE item_id=%s ORDER BY position",
                         (item["id"],)) if full_text else None
            z.writestr(f"{item['saved_at'].date().isoformat()}-{_slug(item)}-{str(item['id'])[:8]}.md",
                       to_markdown(item, contents))
    return Response(buf.getvalue(), media_type="application/zip",
                    headers={"Content-Disposition": 'attachment; filename="save-for-later-export.zip"'})


# --- search and ask -----------------------------------------------------------

def ranked_chunks(query, limit=40, topic=None):
    """Keyword and semantic results merged by reciprocal rank fusion, optionally inside one topic."""
    vectors = cards.embed([query])
    vec = cards.vec_literal(vectors[0]) if vectors else None
    return q(f"""
      WITH scope AS (SELECT item_id FROM ({MAIN_TOPIC}) m WHERE m.topic = %(topic)s),
      kw AS (
        SELECT c.id, row_number() OVER (ORDER BY ts_rank_cd(c.tsv, query) DESC) AS r
        FROM chunks c, websearch_to_tsquery('english', %(q)s) query
        WHERE c.tsv @@ query AND (%(topic)s::text IS NULL OR c.item_id IN (SELECT item_id FROM scope)) LIMIT 40),
      sem AS (
        SELECT c.id, row_number() OVER (ORDER BY c.embedding <=> %(v)s::vector) AS r
        FROM chunks c
        WHERE %(v)s::vector IS NOT NULL AND c.embedding IS NOT NULL
          AND c.embedding <=> %(v)s::vector < 0.55
          AND (%(topic)s::text IS NULL OR c.item_id IN (SELECT item_id FROM scope))
        ORDER BY c.embedding <=> %(v)s::vector LIMIT 40),
      fused AS (
        SELECT id, sum(1.0 / (60 + r)) AS score FROM (SELECT * FROM kw UNION ALL SELECT * FROM sem) u
        GROUP BY id)
      SELECT c.id, c.item_id, c.text, f.score FROM fused f JOIN chunks c ON c.id=f.id
      JOIN items i ON i.id=c.item_id
      ORDER BY f.score DESC LIMIT %(n)s""", {"q": query, "v": vec, "n": limit, "topic": topic or None})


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


@app.get("/search", dependencies=[api])
def search(q_: str = Query(..., alias="q"), topic: Optional[str] = None):
    best = {}  # item -> its best-ranked chunk
    for c in ranked_chunks(q_, topic=topic):
        best.setdefault(c["item_id"], c["id"])
    ids = list(best)[:25]
    parts = best_passages(q_, [best[i] for i in ids]) if ids else {}
    return {"items": [{**i, "match": {"parts": parts[best[i["id"]]]} if parts.get(best[i["id"]]) else None}
                      for i in items_by_ids(ids)]}


class AskBody(BaseModel):
    question: str
    topic: Optional[str] = None


NOT_COVERED = "Nothing in your library covers this yet."
ASK_SYSTEM = """You answer a question using only the numbered sources from the user's saved library.

Reply with one JSON object and nothing else:
{"answer": "<the answer>", "covered": <true or false>, "quotes": [{"n": <source number>, "quote": "<words copied from that source>"}]}

Rules:
- Use only what the sources say. Never answer from general knowledge.
- End every sentence of the answer with the number of the source it rests on, like [1] or [2].
- quotes: one for each source number used in the answer. Each quote is copied exactly from that source, \
4 to 25 consecutive words, one sentence or less, in the source's own language: the words that best \
support the first sentence that cites it. Never reword or join pieces.
- covered: false when the sources do not answer the question. Then "answer" is one short sentence \
saying that nothing saved covers it, and "quotes" is empty.
- Be brief and direct."""

_STAMP = re.compile(r"\[(\d+):(\d\d)\]")


def _located(row, start, end):
    """A citation's evidence, given where the quote sits in one contents row."""
    text = row["text"]
    lo, hi = max(0, start - 300), min(len(text), end + 300)
    before, after = text[lo:start], text[end:hi]
    if lo > 0:  # start the passage at a sentence, or failing that at a word
        m = re.search(r"[.!?]\s+|\n", before) or re.search(r"\s+", before)
        before = before[m.end():] if m else ""
    if hi < len(text):
        ends = [m.end() for m in re.finditer(r"[.!?](?=\s)|\n", after)]
        after = after[:ends[-1]] if ends else after[:max(after.rfind(" "), 0)]
    stamps = _STAMP.findall(text[:end]) if row["kind"] == "transcript" else []
    t_ms = (int(stamps[-1][0]) * 60 + int(stamps[-1][1])) * 1000 if stamps else row["start_ms"]
    return {"quote": text[start:end], "passage": (before + text[start:end] + after).strip(),
            "content_label": row["label"], "t_ms": t_ms or None}


def _closest(claim, texts):
    """The retrieved sentence (or 25-word run of a long one) sharing the most words with the claim, or None."""
    words = lambda s: {w for w in re.findall(r"\w+", s.lower()) if len(w) > 3}
    want, best, score = words(claim), None, 2  # fewer than three shared words is a coincidence
    for text in texts:
        for sentence in re.split(r"(?<=[.!?])\s+|\n+", text):
            sentence = _STAMP.sub("", sentence).strip() if _STAMP.match(sentence.strip()) else sentence.strip()
            spans = [m.span() for m in re.finditer(r"\S+", sentence)]
            runs = [sentence] if len(spans) <= 40 else [sentence[spans[i][0]:spans[min(i + 24, len(spans) - 1)][1]]
                                                         for i in range(0, len(spans), 8)]
            for run in runs:
                n = len(want & words(run))
                if n > score and len(run.split()) >= 4:
                    best, score = run, n
    return best


def evidence(item_id, quote, claim, retrieved):
    """{quote, passage, content_label, t_ms} for one citation. Every quote is an exact copy of stored text."""
    rows = cards.content_rows(item_id)
    for row in rows:
        span = cards.find_span(quote, row["text"])
        if span:
            return _located(row, *span)
    card = q1("SELECT gist, key_points, steps FROM cards WHERE item_id=%s", (item_id,)) or {}
    lines = [card.get("gist") or ""] + [p["text"] for p in card.get("key_points") or []] + list(card.get("steps") or [])
    for line in lines:
        found = cards.find_quote(quote, line)
        if found:
            return {"quote": found, "passage": line, "content_label": None, "t_ms": None}
    # The model's words are not in the source as given: use the retrieved sentence closest to what it claimed.
    best = _closest(claim, retrieved)
    if best:
        for row in rows:
            at = row["text"].find(best)
            if at >= 0:
                return _located(row, at, at + len(best))
        if any(best in line for line in lines):
            return {"quote": best, "passage": next(line for line in lines if best in line),
                    "content_label": None, "t_ms": None}
    return {"quote": None, "passage": None, "content_label": None, "t_ms": None}


def _claim(answer, n):
    """The first sentence of the answer that cites source n, without its markers."""
    at = answer.find(f"[{n}]")
    sentences = [s for s in re.split(r"(?<=[.!?])\s+", re.sub(r"\s*\[\d+\]", "", answer[:at]).strip()) if s]
    return sentences[-1] if sentences else ""


@app.post("/ask", dependencies=[api])
def ask(body: AskBody):
    chunks = ranked_chunks(body.question, limit=8, topic=body.topic)
    if not chunks:
        return {"answer": NOT_COVERED, "covered": False, "citations": []}
    # Number sources per card, not per excerpt, so every [n] in the answer maps to one citation.
    order = list(dict.fromkeys(c["item_id"] for c in chunks))
    items = {i["id"]: i for i in items_by_ids(order)}
    title = lambda item_id: items[item_id]["title"] or "Untitled"
    excerpts = "\n\n".join(
        f"[{n}] \"{title(item_id)}\"\n" + "\n...\n".join(c["text"] for c in chunks if c["item_id"] == item_id)
        for n, item_id in enumerate(order, 1))
    try:
        data = llm.chat_json([{"role": "system", "content": ASK_SYSTEM},
                              {"role": "user", "content": f"Question: {body.question}\n\nSources:\n{excerpts}"}])
    except ValueError:
        raise HTTPException(502, "The model's reply could not be read. Try again.")
    raw = str(data.get("answer") or "").strip()
    # Renumber the markers to 1..k in order of first use and return citations in that order.
    renumber = {}
    for n in (int(x) for x in re.findall(r"\[(\d+)\]", raw)):
        if 1 <= n <= len(order) and n not in renumber:
            renumber[n] = len(renumber) + 1
    if data.get("covered") is False or not renumber:
        # An answer that rests on no source is not an answer from the library.
        said = re.sub(r"\s*\[\d+\]", "", raw) if data.get("covered") is False else ""
        return {"answer": said or NOT_COVERED, "covered": False, "citations": []}
    answer = re.sub(r"\[(\d+)\]", lambda m: f"[{renumber[int(m.group(1))]}]" if int(m.group(1)) in renumber else "", raw)
    quotes = {}
    for x in data.get("quotes") or []:
        if isinstance(x, dict) and str(x.get("n")).isdigit():
            quotes.setdefault(int(x["n"]), str(x.get("quote") or ""))
    citations = []
    for old, new in renumber.items():  # quotes are looked up under the model's own numbers
        item = items[order[old - 1]]
        retrieved = [c["text"].split("\n", 1)[-1] for c in chunks if c["item_id"] == item["id"]]
        citations.append({"n": new, "item_id": item["id"], "title": title(item["id"]),
                          "source_type": item["source_type"], "saved_at": item["saved_at"],
                          "thumbnail_asset_id": item["thumbnail_asset_id"],
                          **evidence(item["id"], quotes.get(old), _claim(raw, old), retrieved)})
    return {"answer": answer, "covered": True, "citations": citations}


# --- event log ------------------------------------------------------------------

class EventsBody(BaseModel):
    events: List[dict] = []


@app.post("/events", dependencies=[api])
def events(body: EventsBody):
    """A private log of what was done with cards, for judging the design after four weeks."""
    stored = 0
    for e in body.events:
        try:  # never refuse a batch because of one entry
            extra = e.get("extra") if isinstance(e.get("extra"), dict) else {}
            # The phone makes the id, so a batch sent twice is harmless. An item that is gone is stored as null.
            q("""INSERT INTO events (id, at, item_id, action, origin, extra)
                 VALUES (%s, %s, (SELECT id FROM items WHERE id::text = %s), %s, %s, %s)
                 ON CONFLICT (id) DO NOTHING""",
              (str(UUID(str(e["id"]))), datetime.fromisoformat(str(e["at"])), str(e.get("item_id") or ""),
               str(e["action"])[:40], str(e["origin"])[:40] if e.get("origin") else None, json.dumps(extra)))
            stored += 1
        except Exception:
            continue
    return {"stored": stored}


# --- digest -------------------------------------------------------------------

DIGEST_SIZE = 5
OLD_AFTER_DAYS = 14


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


def next_return(day):
    """The next day a card comes back, for "One card is resting until Friday 1 January"."""
    return q1("""SELECT snoozed_until::date AS date, count(*)::int AS count FROM items
                 WHERE status='ready' AND archived_at IS NULL AND read_at IS NULL AND snoozed_until::date > %s
                 GROUP BY 1 ORDER BY 1 LIMIT 1""", (day,))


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


@app.get("/health")
def health():
    # Retries scheduled for after a pause are not work in progress.
    depth = q1("""SELECT count(*)::int n FROM jobs WHERE state='running'
                  OR (state='queued' AND run_after <= now() + interval '10 minutes')""")["n"]
    return {"ok": True, "name": config.SERVER_NAME, "queue_depth": depth,
            "ai_ok": not q1("SELECT 1 FROM kv WHERE key='ai_down_since'"), "instagram": ig_state()}
