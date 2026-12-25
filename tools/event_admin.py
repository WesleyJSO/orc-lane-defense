#!/usr/bin/env python3
"""Event admin (Firebase Realtime Database, project orc-lane-defense). Same key as tools/chat_admin.py.
The database rules only accept scores while ev/<id>/meta/play_end is in the future, and cap how fast a
score can grow (meta/rate per second, meta/burst), so every event needs its meta written ahead of time.

  tools/event_admin.py schedule [weeks]     write meta for the events of the next `weeks` (default 26)
  tools/event_admin.py show [event_id]      rooms and standings (default: the event running now)
  tools/event_admin.py ban NAME [hours]     same as chat_admin ban (blocks chat and event scores)
Schedule, types and rates come from game/data/balance.json "events" (keep Remote Config in step).
"""
import json, sys, time, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import chat_admin as ca

B = json.loads((pathlib.Path(__file__).resolve().parent.parent / "game/data/balance.json").read_text())
C = B["events"]


def info_at(t):
    """Same as EventSchedule.info_at in the game."""
    c = dict(C)
    if "legacy" in c and t < c["legacy"]["until"]:
        c.update(c.pop("legacy"))
    h0 = c["start_utc_hour"] * 3600
    day = (t - h0) // 86400
    wk = (day + 3) // 7
    slots = c["slots"]
    for k in range(2):
        ws = ((wk + k) * 7 - 3) * 86400 + h0
        for i, s in enumerate(slots):
            s0 = ws + s["day"] * 86400 + s.get("hour", 0) * 3600
            pe = s0 + s["hours"] * 3600 if "hours" in s else s0 + s["days"] * 86400 - c["results_s"]
            e = pe + c["results_s"]
            if t < e:
                n = (wk + k) * len(slots) + i
                return {"id": f"{c['id_prefix']}{n}", "n": n, "type": c["types"][(n + c["rotation_offset"]) % len(c["types"])],
                        "start": s0, "play_end": pe, "end": e}


def main(a):
    if not a:
        sys.exit(__doc__)
    if a[0] == "schedule":
        weeks = int(a[1]) if len(a) > 1 else 26
        t = int(time.time())
        out = {}
        while True:
            i = info_at(t)
            if i["start"] > time.time() + weeks * 7 * 86400:
                break
            c = C[i["type"]]
            out[f"{i['id']}/meta"] = {"type": i["type"], "start": i["start"] * 1000, "play_end": i["play_end"] * 1000,
                                      "end": i["end"] * 1000, "rate": c["rate"], "burst": c["burst"]}
            t = i["end"] + 1
        ca.call("PATCH", "ev", out)
        for k, v in out.items():
            print(k, v["type"], time.strftime("%a %Y-%m-%d %H:%M", time.gmtime(v["start"] / 1000)), "UTC")
    elif a[0] == "show":
        eid = a[1] if len(a) > 1 else info_at(int(time.time()))["id"]
        print("meta", ca.call("GET", f"ev/{eid}/meta"))
        print("seats", ca.call("GET", f"ev/{eid}/seats"))
        for room, rows in (ca.call("GET", f"ev/{eid}/rooms") or {}).items():
            print("room", room)
            for uid, r in sorted(rows.items(), key=lambda x: (-x[1].get("s", 0), x[1].get("t", 0))):
                print("  ", r.get("s"), r.get("n"), r.get("g"), uid)
    elif a[0] == "ban":
        ca.main(a)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
