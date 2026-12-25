"""Articles, PDFs and YouTube."""
import json
import tempfile
from pathlib import Path

import pymupdf as fitz
import httpx
import trafilatura
import yt_dlp

from .. import llm
from ..store import Gone, NeedsCapture, abs_path, add_asset, add_content, item_dir, mmss
from ..urls import youtube_id
from . import media

UA = ("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 "
      "(KHTML, like Gecko) Chrome/131.0 Safari/537.36")
MAX_VISION_PAGES = 15
MAX_WHISPER_SECONDS = 90 * 60


def article(item):
    """Returns metadata. A URL that turns out to be a PDF is handed to the PDF path."""
    r = httpx.get(item["source_url"], headers={"User-Agent": UA, "Accept-Language": "en"},
                  follow_redirects=True, timeout=30)
    if r.status_code in (404, 410):
        raise Gone(f"{r.status_code} {r.reason_phrase}")
    if r.status_code in (401, 402, 403, 451):  # three more tries won't get past a login
        raise NeedsCapture(f"Could not extract readable text from this page (HTTP {r.status_code}, it may need a login).")
    r.raise_for_status()
    ctype = r.headers.get("content-type", "")
    if "application/pdf" in ctype or r.content[:5] == b"%PDF-":
        path = item_dir(item["id"]) / "document.pdf"
        path.write_bytes(r.content)
        asset = add_asset(item["id"], path, kind="pdf", mime="application/pdf")
        return {"source_type": "pdf", **pdf(item["id"], asset)}
    html = r.text
    data = _readable(html, str(r.url))
    if len(data.get("text") or "") < 200:
        # The page probably builds its content with JavaScript: render it in a real browser.
        try:
            html = _render(str(r.url))
            data = _readable(html, str(r.url))
        except Exception as e:
            print(f"[web] browser render failed: {e}", flush=True)
    text = (data.get("text") or "").strip()
    if len(text) < 200:
        raise NeedsCapture("Could not extract readable text from this page "
                           "(it may need a login). Share screenshots instead.")
    snapshot = item_dir(item["id"]) / "snapshot.html"
    snapshot.write_text(html, errors="ignore")
    add_asset(item["id"], snapshot, kind="html", mime="text/html")
    add_content(item["id"], "body", "ARTICLE TEXT", text)
    meta = {"title": data.get("title"), "author": data.get("author"), "published_at": data.get("date")}
    if data.get("image"):
        _thumbnail(item["id"], data["image"])
    return meta


def _readable(html, url):
    doc = trafilatura.bare_extraction(html, url=url, include_comments=False,
                                      include_tables=True, with_metadata=True)
    return doc.as_dict() if hasattr(doc, "as_dict") else (doc or {})


def _render(url):
    """Load the page in headless Chromium and return the HTML after scripts have run."""
    from playwright.sync_api import sync_playwright
    with sync_playwright() as p:
        browser = p.chromium.launch(args=["--no-sandbox"])
        try:
            page = browser.new_page(user_agent=UA)
            page.goto(url, wait_until="domcontentloaded", timeout=45_000)
            try:
                page.wait_for_load_state("networkidle", timeout=10_000)
            except Exception:
                pass  # pages that never go idle still have their content by now
            return page.content()
        finally:
            browser.close()


def _thumbnail(item_id, url):
    try:
        r = httpx.get(url, headers={"User-Agent": UA}, follow_redirects=True, timeout=20)
        r.raise_for_status()
        ext = {"image/png": ".png", "image/webp": ".webp"}.get(r.headers.get("content-type", ""), ".jpg")
        path = item_dir(item_id) / f"thumbnail{ext}"
        path.write_bytes(r.content)
        add_asset(item_id, path, kind="thumbnail")
    except Exception as e:
        print(f"[web] thumbnail skipped: {e}", flush=True)


def pdf(item_id, asset):
    doc = fitz.open(abs_path(asset))
    pdf_thumbnail(item_id, doc)
    vision_budget = MAX_VISION_PAGES
    for n, page in enumerate(doc, 1):
        text = page.get_text().strip()
        if len(text) < 50 and vision_budget > 0:
            # Scanned or image-only page: render it and let the vision model read it.
            vision_budget -= 1
            png = item_dir(item_id) / f"page_{n:03d}.png"
            page.get_pixmap(dpi=130).save(png)
            page_asset = add_asset(item_id, png, kind="frame", origin="derived", position=n)
            media.ocr_image(item_id, page_asset, f"PAGE {n}")
        else:
            add_content(item_id, "body", f"PAGE {n}", text, position=n)
    return {"title": (doc.metadata or {}).get("title") or None,
            "author": (doc.metadata or {}).get("author") or None}


def pdf_thumbnail(item_id, doc):
    """Page 1, 320 wide. Without it a PDF only shows an icon in lists."""
    try:
        page = doc[0]
        scale = 320 / page.rect.width
        jpg = item_dir(item_id) / "thumbnail.jpg"
        page.get_pixmap(matrix=fitz.Matrix(scale, scale), alpha=False).save(jpg)
        add_asset(item_id, jpg, kind="thumbnail", origin="derived")
    except Exception as e:
        print(f"[pdf] thumbnail skipped: {e}", flush=True)


def _caption_track(info):
    """Pick a json3 caption URL: manual subtitles first, then automatic, original language first."""
    lang = (info.get("language") or "en").split("-")[0]
    for source in ("subtitles", "automatic_captions"):
        tracks = info.get(source) or {}
        ordered = sorted(tracks, key=lambda k: (not k.startswith(lang), not k.startswith("en"), k))
        for key in ordered:
            if source == "automatic_captions" and not (key.startswith(lang) or key.startswith("en")):
                continue  # skip machine translations into other languages
            for fmt in tracks[key]:
                if fmt.get("ext") == "json3":
                    return fmt["url"]
    return None


def _json3_to_text(data):
    """Group caption events into roughly 30-second lines, each starting with [mm:ss]."""
    lines, current, started = [], [], None
    for ev in data.get("events", []):
        text = "".join(s.get("utf8", "") for s in ev.get("segs") or []).replace("\n", " ").strip()
        if not text:
            continue
        t = ev.get("tStartMs", 0) / 1000
        if started is None:
            started = t
        current.append(text)
        if t - started >= 30:
            lines.append(f"[{mmss(started)}] {' '.join(current)}")
            current, started = [], None
    if current:
        lines.append(f"[{mmss(started or 0)}] {' '.join(current)}")
    return "\n".join(lines)


def youtube(item):
    url = item["source_url"]
    with yt_dlp.YoutubeDL({"quiet": True, "no_warnings": True, "skip_download": True}) as ydl:
        info = ydl.extract_info(url, download=False)
    transcript = ""
    track = _caption_track(info)
    if track:
        try:
            r = httpx.get(track, headers={"User-Agent": UA}, timeout=30)
            r.raise_for_status()
            transcript = _json3_to_text(json.loads(r.text))
        except Exception as e:
            print(f"[youtube] caption download failed, falling back to speech: {e}", flush=True)
    if not transcript and (info.get("duration") or 0) <= MAX_WHISPER_SECONDS:
        with tempfile.TemporaryDirectory() as tmp:
            opts = {"quiet": True, "no_warnings": True, "format": "bestaudio[abr<=96]/bestaudio/best",
                    "outtmpl": f"{tmp}/audio.%(ext)s"}
            with yt_dlp.YoutubeDL(opts) as ydl:
                ydl.download([url])
            files = list(Path(tmp).iterdir())
            if files:
                transcript = media.transcribe(files[0])
    add_content(item["id"], "transcript", "VIDEO TRANSCRIPT (timestamps are mm:ss)", transcript)
    if info.get("description"):
        add_content(item["id"], "caption", "VIDEO DESCRIPTION", info["description"][:4000], position=1)
    if not transcript and not info.get("description"):
        raise RuntimeError("This video has no captions or description and could not be transcribed.")
    vid = youtube_id(url) or info.get("id")
    _thumbnail(item["id"], info.get("thumbnail") or f"https://i.ytimg.com/vi/{vid}/hqdefault.jpg")
    upload = info.get("upload_date")
    return {"title": info.get("title"), "author": info.get("uploader") or info.get("channel"),
            "published_at": f"{upload[:4]}-{upload[4:6]}-{upload[6:]}" if upload else None,
            "duration_s": int(info["duration"]) if info.get("duration") else None}
