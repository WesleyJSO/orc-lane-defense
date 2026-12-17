#!/usr/bin/env python3
"""Run an APK on a Firebase Test Lab device (Robo test, free Spark quota) and fetch logcat.

Usage: testlab_robo.py APK [--model ID --version N --timeout 120s] [--list]
Env: FIREBASE_SA_JSON (service account with Editor role). Output: ./testlab-out/
"""
import argparse, json, os, sys, time, urllib.parse, urllib.request
sys.path.insert(0, os.path.dirname(__file__))
from firebase_distribute import token, call

PROJECT = os.environ.get("FIREBASE_PROJECT", "orc-lane-defense")
TR = "https://toolresults.googleapis.com/toolresults/v1beta3/projects/" + PROJECT


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("apk", nargs="?")
    ap.add_argument("--model", default="")
    ap.add_argument("--version", default="")
    ap.add_argument("--timeout", default="120s")
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args()
    tok = token(os.environ["FIREBASE_SA_JSON"])
    cat = call(tok, "GET", f"https://testing.googleapis.com/v1/testEnvironmentCatalog/ANDROID?projectId={PROJECT}")
    models = [m for m in cat["androidDeviceCatalog"]["models"]
              if "arm64-v8a" in m.get("supportedAbis", []) and m.get("supportedVersionIds")]
    if a.list or not a.model:
        for m in models:
            print(m["id"], m.get("form"), m.get("name"), m["supportedVersionIds"][-3:], m.get("tags", []))
        if a.list:
            return
        sys.exit("pick --model and --version")

    bucket = call(tok, "POST", TR + ":initializeSettings")["defaultBucket"]
    run = time.strftime("run-%Y%m%d-%H%M%S")
    obj = f"{run}/{os.path.basename(a.apk)}"
    print("uploading to gs://%s/%s" % (bucket, obj))
    call(tok, "POST", "https://storage.googleapis.com/upload/storage/v1/b/%s/o?uploadType=media&name=%s"
         % (bucket, urllib.parse.quote(obj, safe="")), open(a.apk, "rb").read(),
         {"Content-Type": "application/vnd.android.package-archive"})
    body = {
        "testSpecification": {"testTimeout": a.timeout,
                              "androidRoboTest": {"appApk": {"gcsPath": f"gs://{bucket}/{obj}"}}},
        "environmentMatrix": {"androidDeviceList": {"androidDevices": [
            {"androidModelId": a.model, "androidVersionId": a.version, "locale": "en", "orientation": "portrait"}]}},
        "resultStorage": {"googleCloudStorage": {"gcsPath": f"gs://{bucket}/{run}/results/"}},
    }
    m = call(tok, "POST", f"https://testing.googleapis.com/v1/projects/{PROJECT}/testMatrices", body)
    mid = m["testMatrixId"]
    print("matrix", mid)
    while m.get("state") not in ("FINISHED", "ERROR", "INVALID"):
        time.sleep(20)
        tok = token(os.environ["FIREBASE_SA_JSON"])
        m = call(tok, "GET", f"https://testing.googleapis.com/v1/projects/{PROJECT}/testMatrices/{mid}")
        print(m.get("state"), [e.get("state") for e in m.get("testExecutions", [])])
    print(json.dumps({k: m.get(k) for k in ("state", "outcomeSummary", "invalidMatrixDetails")}))
    if m.get("state") != "FINISHED":
        # e.g. TEST_QUOTA_EXCEEDED: no test ran, so this is NOT a pass
        print("TESTLAB_NOT_RUN", m.get("invalidMatrixDetails") or m.get("state"))
        sys.exit(3)
    for e in m.get("testExecutions", []):
        print("execution", e.get("state"), e.get("testDetails", {}))
    # download every result file (logcat, crash reports)
    out = "testlab-out"; os.makedirs(out, exist_ok=True)
    lst = call(tok, "GET", "https://storage.googleapis.com/storage/v1/b/%s/o?prefix=%s" % (bucket, urllib.parse.quote(run + "/results/")))
    for it in lst.get("items", []):
        n = it["name"]
        shots = [i["name"] for i in lst.get("items", []) if i["name"].endswith(".png")]
        if any(n.endswith(s) for s in ("logcat", ".txt", ".json", ".xml")) or "crash" in n.lower() or n in shots[:3]:
            req = urllib.request.Request("https://storage.googleapis.com/storage/v1/b/%s/o/%s?alt=media"
                                         % (bucket, urllib.parse.quote(n, safe="")),
                                         headers={"Authorization": "Bearer " + tok})
            dst = os.path.join(out, n.replace("/", "__"))
            open(dst, "wb").write(urllib.request.urlopen(req).read())
            print("saved", dst)
    crashes = [f for f in os.listdir(out) if f.startswith(run) and "crash" in f]
    if crashes:
        for f in crashes:
            print(open(os.path.join(out, f)).read()[:3000])
        sys.exit("APP CRASHED on Test Lab device - do not distribute")
    print("no crash on device")


if __name__ == "__main__":
    main()
