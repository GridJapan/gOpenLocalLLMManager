#!/bin/zsh
# 入れられるのは L2 か L2U のどちらか 1 つ。どちらを入れたかは L2/_work/installed.json にある（setup.command が書く）。
#   zsh manager/guard.zsh <このフォルダ> <_work の場所> check   … このフォルダのモデルを入れてあれば 0。違えば理由を出して 1
#   zsh manager/guard.zsh <このフォルダ> <_work の場所> claim   … まだ何も入れていなければ、このフォルダのモデルを「入れた」と記録する
M="${0:A:h}"; BASE="$1"; WORK="$2"; MODE="$3"
ID=$(python3 "$M/modelinfo.py" "$BASE" id); NAME=$(python3 "$M/modelinfo.py" "$BASE" name)
HAVE=$(python3 - "$WORK/installed.json" <<'PY'
import json, sys
try:
    data = json.load(open(sys.argv[1]))
    print(data.get("id", "") + "|" + data.get("name", "") + "|" + data.get("dir", ""))
except Exception:
    print("||")
PY
)
HAVE_ID="${HAVE%%|*}"; REST="${HAVE#*|}"; HAVE_NAME="${REST%%|*}"; HAVE_DIR="${REST#*|}"
if [ -n "$HAVE_ID" ] && [ "$HAVE_ID" != "$ID" ]; then
  echo "✖ この Mac には、もう $HAVE_DIR（$HAVE_NAME）を入れてあります。L2 と L2U は、どちらか 1 つだけです。" >&2
  echo "  $NAME に入れ替えるには、先に入れ直しの準備をします: zsh \"${M:h}/uninstall.command\"" >&2
  exit 1
fi
if [ "$MODE" = "claim" ]; then
  mkdir -p "$WORK"
  python3 - "$WORK/installed.json" "$ID" "$NAME" "${BASE:t}" <<'PY'
import json, sys
json.dump({"id": sys.argv[2], "name": sys.argv[3], "dir": sys.argv[4]}, open(sys.argv[1], "w"), ensure_ascii=False, indent=2)
PY
  exit 0
fi
if [ -z "$HAVE_ID" ]; then
  echo "✖ まだ準備をしていません。先に、このフォルダで実行してください: zsh setup.command" >&2
  exit 1
fi
