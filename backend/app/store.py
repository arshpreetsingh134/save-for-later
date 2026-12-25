"""Helpers for writing assets and extracted text for an item."""
import mimetypes
import shutil
from pathlib import Path

from . import config
from .db import q, q1


class NeedsCapture(Exception):
    """The source could not be downloaded; the user can finish the item with screenshots.

    retry_at is set when the cause ends by itself (a pause, the daily cap): the worker tries again then.
    """

    def __init__(self, message, retry_at=None):
        super().__init__(message)
        self.retry_at = retry_at


class Gone(Exception):
    """The source no longer exists. Trying again or adding screenshots cannot help."""


def item_dir(item_id):
    d = Path(config.MEDIA_DIR) / str(item_id)
    d.mkdir(parents=True, exist_ok=True)
    return d


def abs_path(asset):
    return Path(config.MEDIA_DIR) / asset["path"]


def kind_for(mime):
    mime = mime or ""
    if mime.startswith("image/"):
        return "image"
    if mime.startswith("video/"):
        return "video"
    if mime.startswith("audio/"):
        return "audio"
    if mime == "application/pdf":
        return "pdf"
    return None


def add_asset(item_id, src, kind=None, origin="fetch", position=0, move=True, mime=None):
    """Register a file under the item's media directory and return the asset row."""
    src = Path(src)
    dest_dir = item_dir(item_id)
    dest = src
    if src.parent != dest_dir:
        dest = dest_dir / src.name
        n = 1
        while dest.exists():
            dest = dest_dir / f"{src.stem}_{n}{src.suffix}"
            n += 1
        (shutil.move if move else shutil.copy)(str(src), str(dest))
    mime = mime or mimetypes.guess_type(dest.name)[0] or "application/octet-stream"
    kind = kind or kind_for(mime) or "image"
    return q1("""INSERT INTO assets (item_id, kind, origin, path, position, mime, bytes)
                 VALUES (%s,%s,%s,%s,%s,%s,%s) RETURNING *""",
              (item_id, kind, origin, str(dest.relative_to(config.MEDIA_DIR)), position, mime,
               dest.stat().st_size))


def add_content(item_id, kind, label, text, position=0, start_ms=None):
    text = (text or "").strip()
    if not text:
        return
    q("INSERT INTO contents (item_id, kind, label, text, position, start_ms) VALUES (%s,%s,%s,%s,%s,%s)",
      (item_id, kind, label, text, position, start_ms))


def reset_derived(item_id):
    """Drop everything a pipeline run produced, keeping files the user shared."""
    for a in q("SELECT * FROM assets WHERE item_id=%s AND origin<>'upload'", (item_id,)):
        abs_path(a).unlink(missing_ok=True)
    q("DELETE FROM assets WHERE item_id=%s AND origin<>'upload'", (item_id,))
    q("DELETE FROM contents WHERE item_id=%s", (item_id,))
    q("DELETE FROM chunks WHERE item_id=%s", (item_id,))


def mmss(seconds):
    seconds = int(seconds)
    return f"{seconds // 60:02d}:{seconds % 60:02d}"
