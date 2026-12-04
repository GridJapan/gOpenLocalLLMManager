#!/bin/zsh
# ローカルLLM管理ウィンドウを開く。窓は 1 つで、動かすモデル（L2 の Qwen4 か、L2U の Uncensored 版）を窓の中で選ぶ。Finder でダブルクリックしても、ターミナルで zsh で実行してもよい。
# 管理サーバー（manager/manager.py）を起動し、専用ウィンドウ（無ければブラウザー）で画面を開く。
# ウィンドウを閉じるか「終了」を押すと、モデルも止めてメモリを返す。
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
L2="${0:A:h}"; BASE="${L2_HOME:-$L2}"; WORK="${L2_WORK:-$L2/_work}"   # BASE は、どのモデルか（L2 か L2U）。_work は L2/_work に 1 つ
TITLE=$(python3 "$L2/manager/modelinfo.py" "$L2" title)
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
  L2_SELECT=$(python3 "$L2/manager/modelinfo.py" "$BASE" id) nohup python3 "$L2/manager/manager.py" >>"$WORK/logs/manager.log" 2>&1 &
  MANAGER_PID=$!; STARTED=1
  for i in {1..50}; do up && break; kill -0 $MANAGER_PID 2>/dev/null || break; sleep 0.2; done
  up || { echo "✖ 管理サーバーを起動できませんでした。ログ: $WORK/logs/manager.log" >&2; tail -5 "$WORK/logs/manager.log" >&2; exit 1; }
fi

# このフォルダ（L2 か L2U）のモデルを選ぶ。別のモデルが動いていたら、止めて切り替える（同時に 2 つは動かさない）
L2_HOME="$BASE" zsh "$L2/l2ctl.command" select

APP=$(zsh "$L2/manager/build-window.zsh" "$L2" "$WORK")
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
