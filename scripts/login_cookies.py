"""Waits for a login in the Chrome window opened by site-login.sh, then saves
that site's cookies in Netscape format. Usage: login_cookies.py SITE OUT_FILE"""
import sys, os, json, time, urllib.request
from websockets.sync.client import connect

SITES = {"instagram": (("instagram.com",), "sessionid"),
         "x": (("x.com", "twitter.com"), "auth_token")}
domains, marker = SITES[sys.argv[1]]
out = sys.argv[2]
ws = json.load(urllib.request.urlopen("http://localhost:9333/json/version"))["webSocketDebuggerUrl"]


def site_cookies():
    try:
        with connect(ws, max_size=None) as c:
            c.send(json.dumps({"id": 1, "method": "Storage.getCookies"}))
            while True:  # skip anything that is not the answer to our request
                msg = json.loads(c.recv(timeout=20))
                if msg.get("id") == 1:
                    break
    except Exception as e:  # browser busy or closing: try again on the next round
        print("cookie read failed, retrying:", type(e).__name__, str(e)[:120], flush=True)
        return []
    if "result" not in msg:
        print("cookie read refused, retrying:", str(msg.get("error"))[:160], flush=True)
        return []
    cs = msg["result"]["cookies"]
    return [x for x in cs if any(x["domain"].lstrip(".") == d or x["domain"].endswith("." + d) for d in domains)]


deadline = time.time() + 570
while time.time() < deadline:
    if any(x["name"] == marker and x["value"] for x in site_cookies()):
        time.sleep(8)  # let the post-login cookies settle
        cs = site_cookies()
        with open(out, "w") as f:
            f.write("# Netscape HTTP Cookie File\n\n")
            for x in cs:
                d = x["domain"]
                f.write("\t".join([d, "TRUE" if d.startswith(".") else "FALSE", x["path"],
                                   "TRUE" if x["secure"] else "FALSE", str(max(0, int(x.get("expires", 0)))),
                                   x["name"], x["value"]]) + "\n")
        os.chmod(out, 0o600)
        exp = max(x.get("expires", 0) for x in cs if x["name"] == marker)
        print("Saved", len(cs), "cookies:", sorted({x["name"] for x in cs}), "; login expires",
              time.strftime("%Y-%m-%d", time.localtime(exp)) if exp > 0 else "with the session")
        sys.exit(0)
    time.sleep(5)
print("TIMEOUT: no login seen")
sys.exit(1)
