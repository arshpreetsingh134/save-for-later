"""Instagram and X, downloaded with gallery-dl (yt-dlp as a second try for reels).

Every failure here ends in NeedsCapture, so the user can finish the item by
sharing screenshots or a screen recording.
"""
import json
import mimetypes
import os
import random
import re
import subprocess
import tempfile
import time
from datetime import datetime, timedelta, timezone
from pathlib import Path

import httpx
import yt_dlp

from .. import config
from ..db import q, q1
from ..store import NeedsCapture, add_asset, add_content, kind_for
from . import media

# Responses that mean Instagram is pushing back on the account or the IP.
PUSHBACK = re.compile(r"challenge|checkpoint|429|too many requests|feedback_required|"
                      r"please wait a few minutes|login_required|redirect to login", re.I)


def ig_state():
    row = q1("SELECT value FROM kv WHERE key='ig_paused_until'")
    paused = row["value"] if row else None
    if paused and datetime.fromisoformat(paused) <= datetime.now(timezone.utc):
        paused = None
    today = q1("SELECT count(*) n FROM fetch_log WHERE source='instagram' AND at > now() - interval '24 hours'")
    return {"signed_in": os.path.exists(config.IG_COOKIES), "paused_until": paused,
            "fetches_today": today["n"], "daily_cap": config.IG_DAILY_CAP}


def _pause(reason):
    until = datetime.now(timezone.utc) + timedelta(hours=config.IG_PAUSE_HOURS)
    q("""INSERT INTO kv (key, value) VALUES ('ig_paused_until', %s)
         ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value""", (until.isoformat(),))
    print(f"[instagram] fetching paused until {until.isoformat()}: {reason}", flush=True)
    return until


def _cap_lifts_at():
    """When the oldest of the last IG_DAILY_CAP downloads is 24 hours old. The cap counts 24 hours, not the day."""
    row = q1("""SELECT at + interval '24 hours' AS retry_at FROM fetch_log
                WHERE source='instagram' AND at > now() - interval '24 hours'
                ORDER BY at
                OFFSET GREATEST((SELECT count(*) FROM fetch_log
                                 WHERE source='instagram' AND at > now() - interval '24 hours') - %(cap)s, 0)
                LIMIT 1""", {"cap": config.IG_DAILY_CAP})
    return row["retry_at"] if row else None


def _gallery_dl(url, cookies, out, extra=()):
    cmd = ["gallery-dl", "--write-metadata", "--write-info-json", "-D", str(out), *extra]
    if cookies:
        cmd += ["--cookies", cookies]
    proc = subprocess.run(cmd + [url], capture_output=True, text=True, timeout=600)
    files = []
    for f in sorted(out.iterdir()):
        if f.suffix == ".json" or f.name.endswith(".part"):
            continue
        meta_file = f.with_name(f.name + ".json")
        meta = json.loads(meta_file.read_text()) if meta_file.exists() else {}
        files.append((meta.get("num") or 0, f.name, f, meta))
    files.sort(key=lambda x: (x[0], x[1]))
    info_file = out / "info.json"
    info = json.loads(info_file.read_text()) if info_file.exists() else {}
    return [(f, meta) for _, _, f, meta in files], info, proc.stderr.strip()


def _store_media(item_id, files):
    assets = []
    for position, (path, _meta) in enumerate(files, 1):
        kind = kind_for(mimetypes.guess_type(path.name)[0])
        if kind in ("image", "video"):
            assets.append(add_asset(item_id, path, kind=kind, position=position))
    return assets


def _ytdlp_reel(url, cookies, out):
    opts = {"quiet": True, "no_warnings": True, "outtmpl": f"{out}/reel.%(ext)s",
            "format": "best[height<=1080]/best"}
    if cookies:
        opts["cookiefile"] = cookies
    with yt_dlp.YoutubeDL(opts) as ydl:
        info = ydl.extract_info(url, download=True)
    files = [f for f in Path(out).iterdir() if f.stem == "reel"]
    meta = {"description": info.get("description"),
            "username": info.get("channel") or info.get("uploader_id"),
            "fullname": info.get("uploader"),
            "post_date": datetime.fromtimestamp(info["timestamp"], timezone.utc).isoformat()
            if info.get("timestamp") else None}
    return [(f, meta) for f in files]


def _author_comments(url, meta):
    """The post author's (and co-authors') own top-level comments from the first
    page of comments, with their replies to themselves, oldest first. Authors often continue a caption that hit
    Instagram's 2,200-character limit there. One request, made through
    gallery-dl's own session so it carries the same cookies and headers.
    Never fatal: any problem returns [] (and pauses fetching on pushback)."""
    post_id, owner = meta.get("post_id"), meta.get("owner_id")
    if not post_id or not owner or not os.path.exists(config.IG_COOKIES):
        return []
    try:
        from gallery_dl import config as gdl_config, extractor as gdl_extractor
        gdl_config.set(("extractor",), "cookies", config.IG_COOKIES)
        extr = gdl_extractor.find(url)
        extr.initialize()
        data = extr.api._call(f"/v1/media/{post_id}/comments/",
                              params={"can_support_threading": "true", "permalink_enabled": "false"})
    except Exception as e:
        if PUSHBACK.search(str(e)):
            _pause(str(e))
        print(f"[instagram] author comments skipped: {type(e).__name__}: {str(e)[:200]}", flush=True)
        return []
    authors = {str(owner)} | {str(c.get("id")) for c in meta.get("coauthors") or [] if isinstance(c, dict)}
    found = []
    by_author = lambda x: str((x.get("user") or {}).get("pk")) in authors
    for c in data.get("comments") or []:
        if not by_author(c):
            continue  # the author's replies to other people are not part of the post
        for x in [c, *(c.get("preview_child_comments") or [])]:
            text = (x.get("text") or "").strip()
            if text and by_author(x):
                found.append((x.get("created_at") or 0, text))
    return [t for _, t in sorted(set(found))]


def instagram(item):
    state = ig_state()
    if state["paused_until"]:
        raise NeedsCapture(f"Instagram downloads are paused until {state['paused_until'][:16]} UTC "
                           "after a login or rate-limit response.", retry_at=state["paused_until"])
    if state["fetches_today"] >= config.IG_DAILY_CAP:
        raise NeedsCapture(f"Daily Instagram limit of {config.IG_DAILY_CAP} downloads reached.",
                           retry_at=_cap_lifts_at())
    cookies = config.IG_COOKIES if os.path.exists(config.IG_COOKIES) else None
    is_reel = item["source_type"] == "instagram_reel"
    if not cookies and not is_reel:
        raise NeedsCapture("No Instagram cookies file is configured, so posts cannot be downloaded.")

    time.sleep(random.uniform(2, 10))
    q("INSERT INTO fetch_log (source) VALUES ('instagram')")
    files, errors = [], []
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp)
        if cookies:
            files, _info, stderr = _gallery_dl(item["source_url"], cookies, out)
            if not files:
                errors.append(stderr[-400:] or "gallery-dl downloaded nothing")
        if not files and is_reel:
            try:
                files = _ytdlp_reel(item["source_url"], cookies, out)
            except Exception as e:
                errors.append(str(e)[-400:])
        if not files:
            detail = " | ".join(errors)
            paused_until = _pause(detail) if cookies and PUSHBACK.search(detail) else None
            raise NeedsCapture(f"Instagram download failed: {detail}", retry_at=paused_until)
        meta = files[0][1]
        assets = _store_media(item["id"], files)
    caption = (meta.get("description") or "").strip()
    extra = _author_comments(item["source_url"], meta)
    if extra:
        caption += "\n\n[Author's comments on the post]\n" + "\n\n".join(extra)
    add_content(item["id"], "caption", "CAPTION", caption)
    media.extract(item["id"], assets)
    author = meta.get("fullname") or meta.get("username")
    if meta.get("username") and meta.get("fullname"):
        author = f"{meta['fullname']} (@{meta['username']})"
    return {"author": author, "published_at": meta.get("post_date") or meta.get("date")}


def tweet(item):
    """The saved post plus the rest of its author's thread. Replies by other people are dropped."""
    cookies = config.X_COOKIES if os.path.exists(config.X_COOKIES) else None
    cmd = ["gallery-dl", "-j", "-o", "text-tweets=true", "-o", "conversations=true"]
    if cookies:
        cmd += ["--cookies", cookies]
    proc = subprocess.run(cmd + [item["source_url"]], capture_output=True, text=True, timeout=300)
    try:
        messages = json.loads(proc.stdout)
    except ValueError:
        messages = []
    target = re.search(r"/status/(\d+)", item["source_url"])
    target = int(target.group(1)) if target else None
    tweets, media_urls = {}, []
    for msg in messages:
        if msg[0] == 2 and msg[1].get("tweet_id"):
            tweets[msg[1]["tweet_id"]] = msg[1]
        elif msg[0] == 3 and isinstance(msg[1], str):
            tweets.setdefault(msg[2].get("tweet_id"), msg[2])
            media_urls.append((msg[2].get("tweet_id"), msg[1]))
    main = tweets.get(target)
    if not main:
        raise NeedsCapture(f"X download failed: {proc.stderr.strip()[-400:] or 'the post was not returned'}")
    handle = (main.get("author") or {}).get("name")
    # The thread is the author's posts that start it or reply to the author;
    # the author's replies to other people are conversation, not the thread.
    thread = sorted((t for t in tweets.values()
                     if (t.get("author") or {}).get("name") == handle
                     and (t["tweet_id"] == target or t.get("reply_to") in (None, handle))),
                    key=lambda t: t["tweet_id"])
    keep = {t["tweet_id"] for t in thread}
    # One row per post, so a point can say which post of the thread it came from.
    posts = [t["content"].strip() for t in thread if (t.get("content") or "").strip()]
    for n, text in enumerate(posts, 1):
        add_content(item["id"], "body", f"POST {n}" if len(posts) > 1 else "POST TEXT", text, position=n)
    with tempfile.TemporaryDirectory() as tmp:
        files = []
        for n, (tweet_id, url) in enumerate(media_urls, 1):
            if tweet_id not in keep or not url.startswith("http"):
                continue
            try:
                r = httpx.get(url, follow_redirects=True, timeout=120)
                r.raise_for_status()
                ext = mimetypes.guess_extension(r.headers.get("content-type", "").split(";")[0]) or ".jpg"
                path = Path(tmp) / f"media_{n:02d}{ext}"
                path.write_bytes(r.content)
                files.append((path, {}))
            except Exception as e:
                print(f"[x] media skipped: {e}", flush=True)
        assets = _store_media(item["id"], files)
    media.extract(item["id"], assets, noun="ATTACHMENT")
    author = main.get("author") or {}
    name = author.get("nick") or handle
    return {"author": f"{name} (@{handle})" if handle else None, "published_at": main.get("date")}
