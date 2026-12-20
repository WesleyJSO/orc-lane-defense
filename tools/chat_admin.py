#!/usr/bin/env python3
"""Chat admin for the global chat (Firebase Realtime Database, project orc-lane-defense).
Uses the service account key (FIREBASE_SA_JSON, default /mnt/project-files/orc-lane-build/firebase/service-account.json).

  tools/chat_admin.py rules                 deploy tools/database.rules.json
  tools/chat_admin.py reports [room]        messages with reports (default: every room)
  tools/chat_admin.py ban NAME [hours]      block a player from posting (no hours = forever)
  tools/chat_admin.py unban NAME
  tools/chat_admin.py hide ROOM MSG_ID      hide one message for everyone
  tools/chat_admin.py prune [keep]          keep only the last `keep` (100) messages per room
"""
import json, os, sys, time, pathlib, urllib.request, urllib.parse
import jwt

DB = "https://orc-lane-defense-default-rtdb.firebaseio.com"
SA = os.environ.get("FIREBASE_SA_JSON", "/mnt/project-files/orc-lane-build/firebase/service-account.json")
RULES = pathlib.Path(__file__).resolve().parent / "database.rules.json"


def token():
    sa = json.load(open(SA))
    now = int(time.time())
    a = jwt.encode({"iss": sa["client_email"], "aud": sa["token_uri"], "iat": now, "exp": now + 3600,
                    "scope": "https://www.googleapis.com/auth/firebase.database https://www.googleapis.com/auth/userinfo.email"},
                   sa["private_key"], algorithm="RS256")
    body = urllib.parse.urlencode({"grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer", "assertion": a}).encode()
    with urllib.request.urlopen(urllib.request.Request(sa["token_uri"], body)) as r:
        return json.load(r)["access_token"]


TOK = None


def call(method, path, body=None, query=""):
    global TOK
    TOK = TOK or token()
    url = f"{DB}/{path}.json?access_token={TOK}{query}"
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(url, data, method=method, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req) as r:
        return json.load(r)


def uid_of(name):
    u = call("GET", f"names/{name.lower()}")
    if not u:
        sys.exit(f"no player named {name}")
    return u


def main(a):
    if not a:
        sys.exit(__doc__)
    cmd = a[0]
    if cmd == "rules":
        print(call("PUT", ".settings/rules", json.loads(RULES.read_text())))
    elif cmd == "reports":
        rooms = [a[1]] if len(a) > 1 else list((call("GET", "rooms", query="&shallow=true") or {}).keys())
        for room in rooms:
            for mid, m in (call("GET", f"rooms/{room}/msgs") or {}).items():
                if m.get("r"):
                    print(room, mid, m.get("n"), repr(m.get("t")), "reports:", m["r"], "(hidden)" if m.get("x") else "")
    elif cmd == "ban":
        until = int((time.time() + float(a[2]) * 3600) * 1000) if len(a) > 2 else 4102444800000
        call("PUT", f"bans/{uid_of(a[1])}", until)
        print("banned", a[1], "until", time.strftime("%Y-%m-%d %H:%M", time.gmtime(until / 1000)), "UTC")
    elif cmd == "unban":
        call("DELETE", f"bans/{uid_of(a[1])}")
        print("unbanned", a[1])
    elif cmd == "hide":
        call("PUT", f"rooms/{a[1]}/msgs/{a[2]}/x", True)
        print("hidden")
    elif cmd == "prune":
        keep = int(a[1]) if len(a) > 1 else 100
        for room in (call("GET", "rooms", query="&shallow=true") or {}):
            ids = sorted((call("GET", f"rooms/{room}/msgs", query="&shallow=true") or {}).keys())
            old = ids[:-keep] if len(ids) > keep else []
            if old:
                call("PATCH", f"rooms/{room}/msgs", {i: None for i in old})
            print(room, "removed", len(old))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
