#!/bin/sh
# Creates or refreshes the server's login cookies for Instagram or X.
#
#   scripts/site-login.sh instagram    writes secrets/instagram_cookies.txt
#   scripts/site-login.sh x            writes secrets/x_cookies.txt
#
# Opens a separate Chrome window with an empty profile on the site's login
# page; log in there, and that window's cookies for the site are saved. The
# window and its temporary profile are removed afterwards. Needs Chrome and uv.
case "$1" in
  instagram) URL="https://www.instagram.com/accounts/login/"; OUT=instagram_cookies.txt ;;
  x)         URL="https://x.com/i/flow/login";               OUT=x_cookies.txt ;;
  *) echo "usage: $0 instagram|x"; exit 1 ;;
esac
cd "$(dirname "$0")/.." || exit 1
P="$PWD/secrets/login-profile"; mkdir -p "$P"; chmod 700 secrets "$P"
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --user-data-dir="$P" \
  --remote-debugging-port=9333 --remote-allow-origins='*' --no-first-run \
  --no-default-browser-check "$URL" >/dev/null 2>&1 &
CHROME=$!
sleep 5
echo "Log in to $1 in the window that opened (waiting up to 10 minutes)."
uvx --quiet --with websockets python scripts/login_cookies.py "$1" "$PWD/secrets/$OUT"
RC=$?
kill $CHROME 2>/dev/null; sleep 2; rm -rf "$P"
exit $RC
