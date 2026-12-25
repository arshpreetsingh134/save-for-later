"""URL extraction, canonicalisation and source-type detection."""
import re
from urllib.parse import parse_qsl, urlencode, urlsplit, urlunsplit

URL_RE = re.compile(r"https?://[^\s<>\"']+")
TRACKING = re.compile(r"^(utm_.*|fbclid|gclid|igsh|igshid|img_index|si|feature|ref|ref_src|ref_url|s|t|mc_cid|mc_eid|share_id|pp)$")
YT_ID = re.compile(r"(?:v=|youtu\.be/|/shorts/|/live/|/embed/)([\w-]{11})")


def first_url(text):
    m = URL_RE.search(text or "")
    return m.group(0).rstrip(").,;!?") if m else None


def _host(url):
    host = urlsplit(url).netloc.lower()
    for prefix in ("www.", "m.", "mobile."):
        if host.startswith(prefix):
            host = host[len(prefix):]
    return host


def detect(url):
    host, path = _host(url), urlsplit(url).path
    if host in ("youtube.com", "youtu.be", "music.youtube.com"):
        return "youtube"
    if host == "instagram.com":
        if re.search(r"/(reel|reels|tv)/", path):
            return "instagram_reel"
        if re.search(r"/(p|share)/", path):
            return "instagram_post"
    if host in ("x.com", "twitter.com") and "/status/" in path:
        return "tweet"
    if path.lower().endswith(".pdf"):
        return "pdf"
    return "article"


def canonical(url):
    parts = urlsplit(url.strip())
    host, path = _host(url), parts.path
    if host in ("youtube.com", "youtu.be"):
        m = YT_ID.search(url)
        if m:
            return f"https://www.youtube.com/watch?v={m.group(1)}"
    if host == "instagram.com":
        m = re.search(r"/(p|reel|reels|tv)/([\w-]+)", path)
        if m:
            kind = "p" if m.group(1) == "p" else "reel"
            return f"https://www.instagram.com/{kind}/{m.group(2)}/"
    if host in ("x.com", "twitter.com"):
        m = re.search(r"/([^/]+)/status/(\d+)", path)
        if m:
            return f"https://x.com/{m.group(1)}/status/{m.group(2)}"
    query = [(k, v) for k, v in parse_qsl(parts.query, keep_blank_values=True) if not TRACKING.match(k)]
    netloc = parts.netloc.lower().removeprefix("www.")  # www.site.com and site.com are one page
    return urlunsplit(("https" if parts.scheme.lower() in ("http", "https") else parts.scheme.lower(), netloc, path.rstrip("/") or "/",
                       urlencode(query), ""))


def youtube_id(url):
    m = YT_ID.search(url)
    return m.group(1) if m else None
