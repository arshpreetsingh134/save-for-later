"""Turn images and videos into text: slide OCR, reel frames, speech transcript."""
import re
import subprocess
import threading
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import imagehash
from PIL import Image

from .. import config, llm
from ..store import abs_path, add_asset, add_content, item_dir, mmss

MAX_FRAMES = 12

SLIDE_SYSTEM = (
    "You read images saved from social posts, screenshots and documents. "
    "Reply with one JSON object and nothing else: "
    '{"text": "<every piece of text in the image, verbatim, in reading order, with line breaks>", '
    '"description": "<one line on anything meaningful that is shown but not written, else empty>"}. '
    "Do not summarise, translate or correct the text. Ignore app chrome such as like counts, "
    "the status bar and navigation buttons."
)
FRAMES_SYSTEM = (
    "You are given frames from one short video, in time order, each preceded by its timestamp. "
    "Reply with one JSON object and nothing else: "
    '{"frames": [{"t": "<mm:ss>", "text": "<on-screen text in that frame, verbatim>"}], '
    '"visual_summary": "<two sentences at most on what the video shows>"}. '
    "Leave out a frame whose text only repeats the previous frame, and leave out app chrome, "
    "watermarks and usernames. Do not summarise or translate the on-screen text."
)


def ocr_image(item_id, asset, label):
    data = llm.parse_json(llm.vision(SLIDE_SYSTEM, [abs_path(asset), f"This is {label.lower()}."]))
    text = (data.get("text") or "").strip()
    desc = (data.get("description") or "").strip()
    if desc:
        text = f"{text}\n[Shown: {desc}]" if text else f"[Shown: {desc}]"
    add_content(item_id, "ocr", label, text, position=asset["position"])


def extract_frames(video, out_dir, stem):
    """One frame per scene change, with one every 5 seconds as a floor. Returns [(path, seconds)]."""
    pattern = str(out_dir / f"{stem}_f%03d.jpg")
    vf = ("select='gt(scene,0.3)+isnan(prev_selected_t)+gte(t-prev_selected_t,5)',"
          "scale='min(1024,iw)':-2,showinfo")
    proc = subprocess.run(["ffmpeg", "-hide_banner", "-y", "-i", str(video), "-vf", vf,
                           "-fps_mode", "vfr", "-q:v", "3", pattern],
                          capture_output=True, text=True, timeout=600)
    times = [float(t) for t in re.findall(r"pts_time:([\d.]+)", proc.stderr)]
    files = sorted(out_dir.glob(f"{stem}_f*.jpg"))
    frames = list(zip(files, times))
    # Drop near-identical frames, then thin evenly down to the cap.
    kept, last = [], None
    for path, t in frames:
        h = imagehash.phash(Image.open(path))
        if last is not None and h - last <= 6:
            path.unlink()
            continue
        kept.append((path, t))
        last = h
    if len(kept) > MAX_FRAMES:
        step = len(kept) / MAX_FRAMES
        chosen = {int(i * step) for i in range(MAX_FRAMES)}
        for i, (path, _) in enumerate(kept):
            if i not in chosen:
                path.unlink()
        kept = [f for i, f in enumerate(kept) if i in chosen]
    return kept


def duration_s(path):
    """Length of a media file in whole seconds, or None."""
    try:
        out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration",
                              "-of", "default=nw=1:nk=1", str(path)], capture_output=True, text=True, timeout=60)
        return round(float(out.stdout.strip())) or None
    except Exception:
        return None


_whisper = None
_whisper_lock = threading.Lock()


def _load_audio(path):
    """Decode any media file to 16 kHz mono float samples with ffmpeg. None if it has no audio."""
    import numpy as np
    proc = subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-i", str(path), "-vn",
                           "-ac", "1", "-ar", "16000", "-f", "s16le", "-"],
                          capture_output=True, timeout=900)
    if proc.returncode != 0 or len(proc.stdout) < 16000:  # under half a second
        return None
    return np.frombuffer(proc.stdout, np.int16).astype(np.float32) / 32768.0


def transcribe(path):
    """Speech to text with timestamps. Returns '' when there is no usable audio."""
    global _whisper
    audio = _load_audio(path)
    if audio is None:
        return ""
    with _whisper_lock:  # one transcription at a time; the model is CPU bound
        if _whisper is None:
            from faster_whisper import WhisperModel
            _whisper = WhisperModel(config.WHISPER_MODEL, device="cpu", compute_type="int8")
        segments, _info = _whisper.transcribe(audio, vad_filter=True)
        lines = [f"[{mmss(s.start)}] {s.text.strip()}" for s in segments if s.text.strip()]
    return "\n".join(lines)


def process_video(item_id, asset, label):
    video = abs_path(asset)
    stem = Path(asset["path"]).stem
    frames = extract_frames(video, item_dir(item_id), stem)
    frame_assets = [add_asset(item_id, p, kind="frame", origin="derived", position=asset["position"] * 100 + i)
                    for i, (p, _) in enumerate(frames)]
    if frames:
        parts = []
        for (path, t), _a in zip(frames, frame_assets):
            parts += [f"Frame at {mmss(t)}:", path]
        data = llm.parse_json(llm.vision(FRAMES_SYSTEM, parts))
        for i, f in enumerate(data.get("frames") or []):
            t = str(f.get("t") or "")
            m = re.match(r"(\d+):(\d+)", t)
            start_ms = (int(m.group(1)) * 60 + int(m.group(2))) * 1000 if m else None
            add_content(item_id, "ocr", f"{label} ON-SCREEN TEXT at {t}", f.get("text"),
                        position=asset["position"] * 100 + i, start_ms=start_ms)
        if data.get("visual_summary"):
            add_content(item_id, "ocr", f"{label} VISUALS", data["visual_summary"],
                        position=asset["position"] * 100 + 99)
    add_content(item_id, "transcript", f"{label} SPEECH (timestamps are mm:ss)", transcribe(video),
                position=asset["position"])


def extract(item_id, assets, noun="SLIDE"):
    """Run every image and video asset (already in order) through vision and speech."""
    assets = [a for a in assets if a["kind"] in ("image", "video")]
    many = len(assets) > 1
    images, videos = [], []
    for n, a in enumerate(assets, 1):
        label = f"{noun} {n}" if many else ("IMAGE" if a["kind"] == "image" else "VIDEO")
        (images if a["kind"] == "image" else videos).append((a, label))
    with ThreadPoolExecutor(3) as pool:
        list(pool.map(lambda x: ocr_image(item_id, *x), images))
    for a, label in videos:
        process_video(item_id, a, label)
