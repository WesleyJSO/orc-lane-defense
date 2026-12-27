#!/usr/bin/env python3
"""Applies a balance proposal (JSON of overrides) to a balance.json, for what-if simulations only.
Lists of objects with an "id" are merged by id.  usage: apply.py proposal.json balance.json [part ...]
A proposal has named parts (troops, towers, frost, sharpshooter); no names = all of them."""
import json, sys

def merge(base, over):
    for k, v in over.items():
        cur = base.get(k)
        if isinstance(v, dict) and isinstance(cur, dict):
            merge(cur, v)
        elif isinstance(v, dict) and isinstance(cur, list):
            for item_id, fields in v.items():
                merge(next(d for d in cur if d["id"] == item_id), fields)
        else:
            base[k] = v

prop = json.load(open(sys.argv[1]))
bal = json.load(open(sys.argv[2]))
for part in sys.argv[3:] or prop.keys():
    merge(bal, prop[part])
json.dump(bal, open(sys.argv[2], "w"), indent=2, ensure_ascii=False)
