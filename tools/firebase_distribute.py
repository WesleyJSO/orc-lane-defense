#!/usr/bin/env python3
"""Upload a signed APK to Firebase App Distribution and send it to testers.

Usage: firebase_distribute.py APK NOTES_FILE [--groups owner]
Env: FIREBASE_SA_JSON (service account json path), FIREBASE_APP_ID.
Needs: PyJWT + cryptography (stdlib urllib for HTTP). Never commit the key.
"""
import argparse, json, os, sys, time, urllib.request, urllib.error
import jwt

API = "https://firebaseappdistribution.googleapis.com"


def token(sa_path):
    sa = json.load(open(sa_path))
    now = int(time.time())
    assertion = jwt.encode(
        {"iss": sa["client_email"], "scope": "https://www.googleapis.com/auth/cloud-platform",
         "aud": sa["token_uri"], "iat": now, "exp": now + 3600},
        sa["private_key"], algorithm="RS256", headers={"kid": sa["private_key_id"]})
    body = urllib.parse.urlencode({"grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
                                   "assertion": assertion}).encode()
    with urllib.request.urlopen(urllib.request.Request(sa["token_uri"], body)) as r:
        return json.load(r)["access_token"]


def call(tok, method, url, data=None, headers=None):
    h = {"Authorization": "Bearer " + tok}
    if isinstance(data, (dict, list)):
        data = json.dumps(data).encode()
        h["Content-Type"] = "application/json"
    h.update(headers or {})
    req = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(req, timeout=600) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        sys.exit(f"{method} {url} -> {e.code}: {e.read().decode()[:2000]}")


def main():
    import urllib.parse  # noqa: F401
    ap = argparse.ArgumentParser()
    ap.add_argument("apk")
    ap.add_argument("notes")
    ap.add_argument("--groups", default="owner")
    a = ap.parse_args()
    app_id = os.environ["FIREBASE_APP_ID"]
    project_num = app_id.split(":")[1]
    tok = token(os.environ["FIREBASE_SA_JSON"])
    app = f"projects/{project_num}/apps/{app_id}"

    print("uploading", a.apk, os.path.getsize(a.apk) // 1_000_000, "MB")
    op = call(tok, "POST", f"{API}/upload/v1/{app}/releases:upload", open(a.apk, "rb").read(),
              {"X-Goog-Upload-Protocol": "raw",
               "X-Goog-Upload-File-Name": os.path.basename(a.apk),
               "Content-Type": "application/octet-stream"})
    for _ in range(120):
        if op.get("done"):
            break
        time.sleep(5)
        op = call(tok, "GET", f"{API}/v1/{op['name']}")
    if "error" in op:
        sys.exit(f"upload failed: {op['error']}")
    rel = op["response"]["release"]
    print(op["response"].get("result"), rel["name"], rel.get("displayVersion"), rel.get("buildVersion"))

    notes = open(a.notes).read()[:16000]
    call(tok, "PATCH", f"{API}/v1/{rel['name']}?updateMask=release_notes.text",
         {"name": rel["name"], "releaseNotes": {"text": notes}})
    call(tok, "POST", f"{API}/v1/{rel['name']}:distribute",
         {"groupAliases": [g for g in a.groups.split(",") if g]})
    print("distributed to", a.groups)
    print("console:", rel.get("firebaseConsoleUri", ""))


if __name__ == "__main__":
    import urllib.parse
    main()
