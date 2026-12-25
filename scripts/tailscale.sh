#!/bin/sh
# Starts Tailscale for the save-for-later server without admin rights
# (userspace networking: connections to this machine's tailnet address on
# port 8000 are handed to localhost:8000, where the API listens).
#
#   scripts/tailscale.sh          start if not running, then print the address
#   scripts/tailscale.sh status   show the tailnet
#   scripts/tailscale.sh stop     stop it
#
# Normally the login service dev.saveforlater.tailscale keeps it running (see
# README); this script is for the first sign-in and for checking.
#
# The sign-in is remembered in the state folder, so this needs no login after
# the first time.
D="$HOME/Library/Application Support/save-for-later-tailscale"
S="$D/tailscaled.sock"
ts() { tailscale --socket="$S" "$@"; }

case "${1:-start}" in
  status) ts status ;;
  stop)   launchctl bootout "gui/$(id -u)/dev.saveforlater.tailscale" 2>/dev/null
          pkill -f "tailscaled .*save-for-later-tailscale"; echo stopped ;;
  start)
    mkdir -p "$D" && chmod 700 "$D"
    if ! ts status >/dev/null 2>&1 && ! pgrep -f "tailscaled .*save-for-later-tailscale" >/dev/null; then
      nohup tailscaled --tun=userspace-networking --statedir="$D" --socket="$S" \
        >"$D/tailscaled.log" 2>&1 &
      sleep 3
    fi
    ts up --hostname=save-for-later
    echo "Server address for the app: http://$(ts ip -4):8000"
    ;;
  *) echo "usage: $0 [start|status|stop]"; exit 1 ;;
esac
