#!/usr/bin/env python3
"""List player-facing texts missing from data/i18n.json. Run from /game: python3 tools/i18n_check.py
Texts: every tr("...") literal in scripts/, the TIPS in main.gd, and names in data/balance.json."""
import json, re, sys, pathlib

root = pathlib.Path(__file__).resolve().parent.parent
texts = set()
for f in (root / "scripts").glob("*.gd"):
    src = f.read_text(encoding="utf-8")
    texts |= set(re.findall(r'tr\("((?:[^"\\]|\\.)*)"\)', src))
    m = re.search(r"const TIPS := \[(.*?)\n\]", src, re.S)
    if m:
        texts |= set(re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(1)))
    m = re.search(r'\{"m": "melee", "r": "ranged", "s": "support"\}', src)
    if m:
        texts |= {"melee", "ranged", "support"}
B = json.loads((root / "data/balance.json").read_text(encoding="utf-8"))
for k in ("troops", "heroes", "towers", "shop"):
    texts |= {x["name"] for x in B[k]}
texts |= {x["name"] for x in B["events"]["shop"] if "name" in x}
texts |= {x["name"] for x in B["events"]["hunt"].get("hunt", {}).get("bosses", [])}
# I18n.coin_tr: each text about Crests also exists with the money of the Hunt and of the Horde
coin = {t for f in (root / "scripts").glob("*.gd") for t in re.findall(r'coin_tr\("([^"]*)"\)', f.read_text(encoding="utf-8"))}
coin |= {x["name"] for x in B["events"]["shop"] if "Crest" in x.get("name", "")}
texts |= {t.replace("Crests", w + "s").replace("Crest", w) for t in coin for w in ("Soul", "Ear")}
texts |= {"Dodged!"}  # HuntView translates it without tr()
texts = {t.encode().decode("unicode_escape") if "\\" in t else t for t in texts}
d = json.loads((root / "data/i18n.json").read_text(encoding="utf-8")) if (root / "data/i18n.json").exists() else {}
missing = sorted(t for t in texts if t not in d)
langs = ["pt", "es", "ja", "ko", "zh_TW"]
partial = sorted(k for k, v in d.items() if k != "_comment" and any(not v.get(l) for l in langs))
for t in missing:
    print("missing:", json.dumps(t, ensure_ascii=False))
for t in partial:
    print("partial:", json.dumps(t, ensure_ascii=False))
if "--list" in sys.argv:
    print(json.dumps(sorted(texts), ensure_ascii=False, indent=0))
sys.exit(1 if missing or partial else 0)
