#!/usr/bin/env bash
# Rebuild the small CJK fonts in game/fonts/ after changing data/i18n.json.
# Needs: pip install fonttools; Noto Sans CJK OTFs (SIL OFL) in $NOTO_DIR (default /tmp/cjk):
#   https://raw.githubusercontent.com/notofonts/noto-cjk/main/Sans/SubsetOTF/{JP,KR,TC}/NotoSans{JP,KR,TC}-Regular.otf
# Each font keeps only the characters that language's texts use (+ ASCII), so it stays tiny.
# Other characters (e.g. other players' chat) fall back to the phone's system fonts.
set -euo pipefail
cd "$(dirname "$0")/../game"
NOTO_DIR=${NOTO_DIR:-/tmp/cjk}
for pair in ja:JP ko:KR zh_TW:TC; do
  lang=${pair%%:*}; reg=${pair##*:}
  python3 - "$lang" > /tmp/cjk_chars_$lang.txt <<'PY'
import json, sys
lang = sys.argv[1]
d = json.load(open("data/i18n.json", encoding="utf-8"))
chars = set(chr(c) for c in range(32, 127)) | set("…·／（）：！？、。「」『』〜％＋◆★¥₩€")
for k, v in d.items():
    if k != "_comment":
        chars |= set(v.get(lang, ""))
names = "日本語한국어繁體中文"
chars |= set(names)
print("".join(sorted(chars)))
PY
  pyftsubset "$NOTO_DIR/NotoSans$reg-Regular.otf" --text-file=/tmp/cjk_chars_$lang.txt \
    --output-file=fonts/cjk_$lang.otf --layout-features='*' --no-hinting --desubroutinize
done
ls -la fonts/
