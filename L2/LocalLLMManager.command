#!/bin/zsh
# ローカルLLM管理ウィンドウを開く。動かすのは、入れたモデル 1 つ（L2 の Qwen4 か、L2U の Uncensored 版。setup.command を実行したほう）。Finder でダブルクリックしても、ターミナルで zsh で実行してもよい。
# 管理サーバー（manager/manager.py）を起動し、専用ウィンドウ（無ければブラウザー）で画面を開く。
# ウィンドウを閉じるか「終了」を押すと、モデルも止めてメモリを返す。
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
L2="${0:A:h}"; BASE="${L2_HOME:-$L2}"; WORK="${L2_WORK:-$L2/_work}"   # BASE は、どのモデルか（L2 か L2U）。_work は L2/_work に 1 つ
zsh "$L2/manager/guard.zsh" "$BASE" "$WORK" check || exit 1   # 入れてあるのが、このフォルダのモデルかを確かめる（L2 と L2U は、どちらか 1 つ）
TITLE=$(python3 "$L2/manager/modelinfo.py" "$BASE" title)
mkdir -p "$WORK/logs"
PORT=$(python3 - "$WORK/settings.json" "$L2/model.json" <<'PY'
import json, os, sys
port = int(json.load(open(sys.argv[2])).get("uiPort", 49300))
try:
    port = int(json.load(open(sys.argv[1])).get("uiPort", port))
except Exception:
    pass
print(os.environ.get("L2_UI_PORT") or port)
PY
)
URL="http://127.0.0.1:$PORT/"
up() { curl -s -o /dev/null --max-time 2 "$URL"; }

STARTED=0
if ! up; then
  nohup python3 "$L2/manager/manager.py" >>"$WORK/logs/manager.log" 2>&1 &
  MANAGER_PID=$!; STARTED=1
  for i in {1..50}; do up && break; kill -0 $MANAGER_PID 2>/dev/null || break; sleep 0.2; done
  up || { echo "✖ 管理サーバーを起動できませんでした。ログ: $WORK/logs/manager.log" >&2; tail -5 "$WORK/logs/manager.log" >&2; exit 1; }
fi

APP=$(zsh "$L2/manager/build-window.zsh" "$BASE" "$WORK")
OPENED=0
if [ $STARTED = 0 ] && [ -n "$APP" ] && pgrep -f "$APP/Contents/MacOS/l2-window" >/dev/null; then
  open "$APP"   # もう開いている窓を前に出す（2 枚目は開かない）
  exit 0
fi
if [ -n "$APP" ] && [ -d "$APP" ]; then
  echo "ローカルLLM管理ウィンドウを開きます。ウィンドウを閉じると、モデルも止まります。"
  open -W -n "$APP" --args "$URL" "$TITLE" && OPENED=1
fi
if [ $OPENED = 1 ]; then
  # ウィンドウを閉じたら、自分が起動した管理サーバー（とモデル）を止める
  [ $STARTED = 1 ] && kill -TERM $MANAGER_PID 2>/dev/null
else
  echo "専用ウィンドウを開けないので、ブラウザーで開きます: $URL"
  echo "止めるときは、画面の「終了」を押してください。"
  open "$URL"
fi
