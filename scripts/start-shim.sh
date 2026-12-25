#!/bin/sh
# Starts the AI bridge (llm-shim) with the keys from .env. Used by the login
# service dev.saveforlater.shim; can also be run by hand.
cd "$(dirname "$0")/.." || exit 1
set -a; . ./.env; set +a
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
exec /usr/bin/python3 llm-shim/server.py
