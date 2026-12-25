"""Thin client for any OpenAI-compatible chat endpoint (the local claude shim by default)."""
import base64
import io
import json
import re
import time

import httpx
from PIL import Image

from . import config

_client = httpx.Client(timeout=320)


class AIDown(RuntimeError):
    """The model endpoint did not answer. Nothing is wrong with the item being processed."""


def chat(messages, model=None, retries=2):
    last = None
    for attempt in range(retries + 1):
        try:
            r = _client.post(f"{config.LLM_BASE_URL}/chat/completions",
                             headers={"Authorization": f"Bearer {config.LLM_API_KEY}"},
                             json={"model": model or config.LLM_MODEL_CARD, "messages": messages})
            if r.status_code >= 500 or r.status_code == 429:
                raise RuntimeError(f"LLM HTTP {r.status_code}: {r.text[:300]}")
            r.raise_for_status()
            return r.json()["choices"][0]["message"]["content"]
        except (httpx.TransportError, RuntimeError) as e:
            last = e
            time.sleep(3 * (attempt + 1))
    raise AIDown(f"LLM call failed: {last}")  # the app recognises these three words


def _data_url(path, max_side=1568):
    im = Image.open(path)
    im = im.convert("RGB")
    im.thumbnail((max_side, max_side))
    buf = io.BytesIO()
    im.save(buf, "JPEG", quality=88)
    return "data:image/jpeg;base64," + base64.b64encode(buf.getvalue()).decode()


def vision(system, parts, model=None):
    """parts is a list of str (text) and pathlib.Path / ('image', path) entries, in order."""
    content = []
    for p in parts:
        if isinstance(p, str):
            content.append({"type": "text", "text": p})
        else:
            content.append({"type": "image_url", "image_url": {"url": _data_url(p)}})
    return chat([{"role": "system", "content": system}, {"role": "user", "content": content}],
                model=model or config.LLM_MODEL_VISION)


def parse_json(text):
    """Pull the JSON object out of a model reply that may be fenced or have stray prose."""
    text = re.sub(r"^```(?:json)?\s*|\s*```$", "", text.strip())
    start, end = text.find("{"), text.rfind("}")
    if start == -1 or end <= start:
        raise ValueError(f"no JSON object in model reply: {text[:200]!r}")
    return json.loads(text[start:end + 1])


def chat_json(messages, model=None):
    reply = chat(messages, model=model)
    try:
        return parse_json(reply)
    except ValueError:
        # One repair round: models occasionally emit an unescaped quote or trailing prose.
        reply = chat(messages + [{"role": "assistant", "content": reply},
                                 {"role": "user", "content": "That was not valid JSON. Reply with the corrected JSON object only."}],
                     model=model)
        return parse_json(reply)
