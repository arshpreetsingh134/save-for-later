"""Background worker: claims jobs from Postgres and runs each item through the pipeline."""
import threading
import time
import traceback
from datetime import datetime, timezone

from . import cards, config, db, llm
from .db import q, q1
from .extract import media, social, web
from .store import Gone, NeedsCapture, abs_path, add_content, reset_derived

CAPTURE_FALLBACK = ("instagram_post", "instagram_reel", "tweet", "article")


def stage(job_id, name):
    q("UPDATE jobs SET stage=%s, updated_at=now() WHERE id=%s", (name, job_id))


def process(job, item):
    item_id = item["id"]
    reset_derived(item_id)
    # Title, author and length are re-derived on every run, so a reprocess can correct them.
    q("UPDATE items SET title=NULL, author=NULL, published_at=NULL, duration_s=NULL WHERE id=%s", (item_id,))
    stage(job["id"], "fetch")
    uploads = q("SELECT * FROM assets WHERE item_id=%s AND origin='upload' ORDER BY position", (item_id,))
    kind = item["source_type"]
    meta = {}
    if uploads:
        # Files the user shared are the source: either an upload item, or the capture
        # for an item whose download failed.
        for a in uploads:
            if a["kind"] == "pdf":
                meta = web.pdf(item_id, a)
        media.extract(item_id, uploads, noun="SCREENSHOT" if kind != "pdf" else "IMAGE")
    elif kind == "note":
        add_content(item_id, "body", "NOTE", item["note_text"])
    elif kind == "youtube":
        meta = web.youtube(item)
    elif kind in ("instagram_post", "instagram_reel"):
        meta = social.instagram(item)
    elif kind == "tweet":
        meta = social.tweet(item)
    else:
        meta = web.article(item)

    q("""UPDATE items SET title=COALESCE(title, %s), author=COALESCE(author, %s),
           published_at=COALESCE(published_at, %s::timestamptz), source_type=COALESCE(%s, source_type),
           duration_s=%s
         WHERE id=%s""",
      (meta.get("title"), meta.get("author"), _date(meta.get("published_at")),
       meta.get("source_type"), meta.get("duration_s") or stored_video_seconds(item_id), item_id))
    item = q1("SELECT * FROM items WHERE id=%s", (item_id,))

    stage(job["id"], "card")
    cards.generate(item)
    stage(job["id"], "embed")
    cards.index(item_id)
    q("UPDATE items SET status='ready', error=NULL WHERE id=%s", (item_id,))


def stored_video_seconds(item_id):
    """Length of the item's video when a single stored video is the whole item (a reel, a recording)."""
    rows = q("SELECT * FROM assets WHERE item_id=%s AND kind IN ('image','video')", (item_id,))
    if len(rows) != 1 or rows[0]["kind"] != "video":
        return None
    return media.duration_s(abs_path(rows[0]))


def _date(value):
    """Extractors return dates in several shapes; keep only ones Postgres will accept."""
    if not value:
        return None
    try:
        return q1("SELECT %s::timestamptz AS d", (str(value),))["d"].isoformat()
    except Exception:
        return None


def claim():
    # One item, one job at a time: a job queued while another runs for the same item waits for it.
    return q1("""UPDATE jobs SET state='running', attempts=attempts+1, updated_at=now()
                 WHERE id = (SELECT j.id FROM jobs j
                             WHERE j.state='queued' AND j.run_after <= now()
                               AND NOT EXISTS (SELECT 1 FROM jobs r WHERE r.item_id=j.item_id AND r.state='running')
                             ORDER BY j.run_after FOR UPDATE OF j SKIP LOCKED LIMIT 1)
                 RETURNING *""")


def run_job(job):
    item = q1("SELECT * FROM items WHERE id=%s", (job["item_id"],))
    q("UPDATE items SET status='processing', retry_at=NULL WHERE id=%s", (item["id"],))
    try:
        process(job, item)
        q("UPDATE jobs SET state='done', last_error=NULL, updated_at=now() WHERE id=%s", (job["id"],))
        print(f"[worker] ready: {item['source_type']} {item['source_url'] or item['id']}", flush=True)
    except NeedsCapture as e:
        q("UPDATE jobs SET state='failed', last_error=%s, updated_at=now() WHERE id=%s", (str(e), job["id"]))
        retry_at = schedule_retry(item["id"], e.retry_at) if e.retry_at else None
        q("UPDATE items SET status='needs_capture', error=%s, retry_at=%s WHERE id=%s", (str(e), retry_at, item["id"]))
        print(f"[worker] needs capture: {item['source_url']}: {e}", flush=True)
    except Gone as e:  # trying again or adding screenshots can't help
        q("UPDATE jobs SET state='failed', last_error=%s, updated_at=now() WHERE id=%s", (str(e), job["id"]))
        q("UPDATE items SET status='failed', error=%s WHERE id=%s", (str(e), item["id"]))
        print(f"[worker] gone: {item['source_url']}: {e}", flush=True)
    except llm.AIDown as e:
        if ai_answers():
            # The model is up, so this call failed for this item (too large, a file it rejects).
            # Count the try: handing it back for free would loop for ever.
            failed(job, item, e)
            return
        # Nothing is wrong with the item: back in the queue without using up one of its tries.
        q("""UPDATE jobs SET state='queued', attempts=GREATEST(attempts-1, 0), last_error=%s, updated_at=now(),
               run_after=now() + interval '1 minute' WHERE id=%s""", (str(e), job["id"]))
        q("UPDATE items SET status='queued', error=%s WHERE id=%s", (str(e)[:1000], item["id"]))
        print(f"[worker] AI not answering, waiting: {e}", flush=True)
        wait_for_ai()
    except Exception as e:
        traceback.print_exc()
        failed(job, item, e)


def schedule_retry(item_id, at):
    """Queue a job for when the cause has ended by itself. Returns the time it will run.

    Two minutes clear of any other waiting job, so that ten waiting reels do not all go at
    once and trigger the next pause.
    """
    at = q1("SELECT GREATEST(%s::timestamptz, now()) AS at", (at,))["at"]
    while True:
        near = q1("""SELECT max(run_after) AS t FROM jobs WHERE state='queued'
                     AND run_after > %(at)s - interval '2 minutes' AND run_after < %(at)s + interval '2 minutes'""",
                  {"at": at})["t"]
        if not near:
            break
        at = q1("SELECT %s::timestamptz + interval '2 minutes' AS at", (near,))["at"]
    q("INSERT INTO jobs (item_id, run_after) VALUES (%s, %s)", (item_id, at))
    return at


def failed(job, item, e):
    error = f"{type(e).__name__}: {e}"[:1000]
    if job["attempts"] < config.MAX_ATTEMPTS:
        delay = 30 * 4 ** (job["attempts"] - 1)
        q("""UPDATE jobs SET state='queued', last_error=%s, updated_at=now(),
               run_after=now() + make_interval(secs => %s) WHERE id=%s""", (error, delay, job["id"]))
        q("UPDATE items SET status='queued', error=%s WHERE id=%s", (error, item["id"]))
    else:
        # Screenshots only help when the download is what failed, not the card or the index.
        at = q1("SELECT stage FROM jobs WHERE id=%s", (job["id"],))["stage"]
        fallback = (item["source_type"] in CAPTURE_FALLBACK and at == "fetch"
                    and not isinstance(e, llm.AIDown))
        q("UPDATE jobs SET state='failed', last_error=%s, updated_at=now() WHERE id=%s", (error, job["id"]))
        q("UPDATE items SET status=%s, error=%s WHERE id=%s",
          ("needs_capture" if fallback else "failed", error, item["id"]))


# --- when the AI bridge is down -------------------------------------------------
# It runs outside Docker and does not come back by itself after a restart of the machine.
# Nothing is downloaded while no card can be made: every thread stops claiming jobs.

_ai_down = threading.Event()
_ai_lock = threading.Lock()


def ai_answers():
    try:
        llm.chat([{"role": "user", "content": "Reply with OK."}], model=config.LLM_MODEL_VISION, retries=0)
        return True
    except Exception:
        return False


def wait_for_ai():
    """Block until the model answers again, asking once a minute. /health reports it meanwhile."""
    _ai_down.set()
    with _ai_lock:
        if not _ai_down.is_set():  # another thread waited it out while this one stood in line
            return
        q("INSERT INTO kv (key, value) VALUES ('ai_down_since', %s) ON CONFLICT (key) DO NOTHING",
          (datetime.now(timezone.utc).isoformat(),))
        while not ai_answers():
            time.sleep(60)
        q("DELETE FROM kv WHERE key='ai_down_since'")
        _ai_down.clear()
        print("[worker] AI is answering again", flush=True)


def loop():
    while True:
        if _ai_down.is_set():
            time.sleep(1.5)
            continue
        try:
            job = claim()
        except Exception:
            traceback.print_exc()
            job = None
        if job:
            run_job(job)
        else:
            time.sleep(1.5)


def main():
    db.init()
    # Anything left running belonged to a worker that was stopped mid-job.
    q("UPDATE jobs SET state='queued', attempts=GREATEST(attempts-1, 0), updated_at=now() WHERE state='running'")
    print(f"[worker] started with {config.WORKER_THREADS} threads", flush=True)
    if q1("SELECT 1 FROM kv WHERE key='ai_down_since'"):  # stopped while waiting: check before downloading anything
        wait_for_ai()
    for _ in range(config.WORKER_THREADS - 1):
        threading.Thread(target=loop, daemon=True).start()
    loop()


if __name__ == "__main__":
    main()
