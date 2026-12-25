#!/usr/bin/env python3
"""OpenAI-compatible chat API backed by the local `claude` CLI (your Claude subscription).

Runs on the host, not in Docker, because it needs the logged-in `claude` command.
Standard library only, so it runs with any Python 3.9+:

    SHIM_API_KEY=some-secret python3 llm-shim/server.py

Endpoints: POST /v1/chat/completions, GET /v1/models, GET /health.
Swap it out later by pointing LLM_BASE_URL at OpenRouter, Ollama or any other
OpenAI-compatible server; nothing else in the backend changes.
"""
import json
import os
import re
import subprocess
import tempfile
import threading
import time
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HOST = os.environ.get("SHIM_HOST", "127.0.0.1")
PORT = int(os.environ.get("SHIM_PORT", "8787"))
API_KEY = os.environ.get("SHIM_API_KEY", "")
CLAUDE_BIN = os.environ.get("CLAUDE_BIN", "claude")
DEFAULT_MODEL = os.environ.get("SHIM_DEFAULT_MODEL", "sonnet")
TIMEOUT_S = int(os.environ.get("SHIM_TIMEOUT_S", "300"))
# The CLI is heavy to start; cap how many run at once.
_slots = threading.Semaphore(int(os.environ.get("SHIM_CONCURRENCY", "3")))
# An empty working directory with no project settings keeps user hooks, plugins
# and CLAUDE.md files out of these calls.
WORKDIR = tempfile.mkdtemp(prefix="llm-shim-")

DATA_URL = re.compile(r"^data:(?P<mime>[\w/+.-]+);base64,(?P<data>.+)$", re.S)


class BadRequest(Exception):
    pass


def _blocks(content):
    """OpenAI message content -> list of Claude content blocks."""
    if isinstance(content, str):
        return [{"type": "text", "text": content}]
    out = []
    for part in content or []:
        kind = part.get("type")
        if kind == "text":
            out.append({"type": "text", "text": part.get("text", "")})
        elif kind == "image_url":
            url = part.get("image_url", {})
            url = url.get("url") if isinstance(url, dict) else url
            m = DATA_URL.match(url or "")
            if not m:
                raise BadRequest("image_url must be a base64 data: URL")
            out.append({"type": "image", "source": {
                "type": "base64", "media_type": m.group("mime"), "data": m.group("data")}})
        else:
            raise BadRequest(f"unsupported content part: {kind}")
    return out


def to_claude(messages):
    """Collapse an OpenAI message list into (system prompt, one user turn).

    The CLI takes a single user turn, so earlier turns are folded in as labelled text.
    """
    system, blocks = [], []
    turns = [m for m in messages if m.get("role") != "system"]
    for m in messages:
        if m.get("role") == "system":
            system.append(m["content"] if isinstance(m["content"], str)
                          else "".join(p.get("text", "") for p in m["content"]))
    for i, m in enumerate(turns):
        last = i == len(turns) - 1
        if len(turns) > 1:
            label = "Assistant" if m.get("role") == "assistant" else "User"
            blocks.append({"type": "text", "text": f"[{label}]"})
        blocks.extend(_blocks(m.get("content")))
        if last and m.get("role") == "assistant":
            blocks.append({"type": "text", "text": "[User]\nContinue."})
    if not blocks:
        raise BadRequest("no messages")
    return "\n\n".join(system), blocks


def run_claude(model, system, blocks):
    cmd = [CLAUDE_BIN, "-p", "--input-format", "stream-json", "--output-format", "stream-json",
           "--verbose", "--tools", "", "--strict-mcp-config", "--disable-slash-commands",
           "--no-session-persistence", "--setting-sources", "project", "--model", model,
           "--system-prompt", system or "You are a helpful assistant."]
    turn = json.dumps({"type": "user", "message": {"role": "user", "content": blocks}}) + "\n"
    with _slots:
        proc = subprocess.run(cmd, input=turn, capture_output=True, text=True,
                              timeout=TIMEOUT_S, cwd=WORKDIR)
    result = None
    for line in proc.stdout.splitlines():
        try:
            event = json.loads(line)
        except ValueError:
            continue
        if event.get("type") == "result":
            result = event
    if result is None:
        raise RuntimeError(f"claude exited {proc.returncode}: {(proc.stderr or proc.stdout)[-500:]}")
    if result.get("is_error"):
        raise RuntimeError(f"claude error: {str(result.get('result'))[:500]}")
    return result


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def _send(self, status, body):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def _error(self, status, message):
        self._send(status, {"error": {"message": message, "type": "shim_error"}})

    def _authorized(self):
        return not API_KEY or self.headers.get("Authorization", "") == f"Bearer {API_KEY}"

    def do_GET(self):
        if self.path == "/health":
            return self._send(200, {"ok": True})
        if not self._authorized():
            return self._error(401, "bad api key")
        if self.path == "/v1/models":
            return self._send(200, {"object": "list", "data": [
                {"id": m, "object": "model"} for m in ("haiku", "sonnet", "opus")]})
        self._error(404, "not found")

    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", "0")))
        if not self._authorized():
            return self._error(401, "bad api key")
        if self.path != "/v1/chat/completions":
            return self._error(404, "not found")
        try:
            req = json.loads(body)
            if req.get("stream"):
                raise BadRequest("streaming is not supported")
            system, blocks = to_claude(req.get("messages") or [])
        except (ValueError, KeyError, BadRequest) as e:
            return self._error(400, str(e))
        model = req.get("model") or DEFAULT_MODEL
        try:
            result = run_claude(model, system, blocks)
        except subprocess.TimeoutExpired:
            return self._error(504, "claude timed out")
        except Exception as e:  # surfaced to the caller, which retries
            return self._error(502, str(e))
        usage = result.get("usage") or {}
        prompt = (usage.get("input_tokens", 0) + usage.get("cache_read_input_tokens", 0)
                  + usage.get("cache_creation_input_tokens", 0))
        completion = usage.get("output_tokens", 0)
        self._send(200, {
            "id": f"chatcmpl-{uuid.uuid4().hex}",
            "object": "chat.completion",
            "created": int(time.time()),
            "model": next(iter(result.get("modelUsage") or {}), model),
            "choices": [{"index": 0, "finish_reason": "stop",
                         "message": {"role": "assistant", "content": result.get("result") or ""}}],
            "usage": {"prompt_tokens": prompt, "completion_tokens": completion,
                      "total_tokens": prompt + completion,
                      "cost": result.get("total_cost_usd")},
        })

    def log_message(self, fmt, *args):
        print(f"[llm-shim] {self.address_string()} {fmt % args}", flush=True)


if __name__ == "__main__":
    if not API_KEY:
        print("[llm-shim] warning: SHIM_API_KEY is not set; anyone who can reach this port can use it",
              flush=True)
    print(f"[llm-shim] listening on http://{HOST}:{PORT} (default model: {DEFAULT_MODEL})", flush=True)
    ThreadingHTTPServer((HOST, PORT), Handler).serve_forever()
