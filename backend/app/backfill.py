"""One-off catch-up for cards made before the current prompt. Safe to run again: it skips what is done.

    docker compose exec worker python -m app.backfill

Rewrites every ready card whose prompt_version is older (sources on points and steps, short title,
question) from the text already stored, so nothing is downloaded again. Tags, read state and dates
are left alone. Also fills in video lengths and PDF thumbnails. One model call per card.
"""
import pymupdf as fitz
import yt_dlp

from . import cards, db, llm
from .db import q
from .extract import web
from .store import abs_path
from .worker import stored_video_seconds


def main():
    db.init()
    rows = q("""SELECT i.* FROM items i JOIN cards c ON c.item_id=i.id
                WHERE i.status='ready' AND COALESCE(c.prompt_version, 0) < %s ORDER BY i.saved_at""",
             (cards.PROMPT_VERSION,))
    print(f"[backfill] {len(rows)} cards to rewrite", flush=True)
    for item in rows:
        try:
            card = cards.generate(item, keep_tags=True)
            cards.index(item["id"])
        except llm.AIDown as e:
            print(f"[backfill] stopped, the AI is not answering: {e}", flush=True)
            return
        except Exception as e:
            print(f"[backfill] skipped {item['id']}: {type(e).__name__}: {e}", flush=True)
            continue
        claims = card["key_points"] + [{"src": s} for s in card["step_src"]]
        print(f"[backfill] {item['title']!r}: {sum(1 for c in claims if c['src'])} of {len(claims)} "
              "points and steps have a source", flush=True)

    for item in q("SELECT * FROM items WHERE status='ready' AND duration_s IS NULL"):
        seconds = stored_video_seconds(item["id"])
        if item["source_type"] == "youtube" and not seconds:
            try:
                with yt_dlp.YoutubeDL({"quiet": True, "no_warnings": True, "skip_download": True}) as ydl:
                    seconds = int(ydl.extract_info(item["source_url"], download=False).get("duration") or 0)
            except Exception as e:
                print(f"[backfill] no length for {item['source_url']}: {e}", flush=True)
        if seconds:
            q("UPDATE items SET duration_s=%s WHERE id=%s", (seconds, item["id"]))
            print(f"[backfill] length {seconds}s: {item['title']!r}", flush=True)

    for a in q("""SELECT * FROM assets a WHERE kind='pdf' AND NOT EXISTS
                  (SELECT 1 FROM assets t WHERE t.item_id=a.item_id AND t.kind='thumbnail')"""):
        web.pdf_thumbnail(a["item_id"], fitz.open(abs_path(a)))
        print(f"[backfill] thumbnail for PDF {a['path']}", flush=True)


if __name__ == "__main__":
    main()
