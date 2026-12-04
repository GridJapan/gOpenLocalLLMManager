#!/bin/zsh
# 管理ウィンドウのボタンを、ターミナル（や AI）から押すためのコマンド。管理ウィンドウを開いてあるときに使う。
#   zsh l2ctl.command status    … 状態を 1 行で出す（stopped / loading / loaded / sleeping と、メモリ）
#   zsh l2ctl.command start     … 「起動」を押す
#   zsh l2ctl.command stop      … 「停止」を押す
#   zsh l2ctl.command restart   … 「再起動」を押す
#   zsh l2ctl.command wait      … 使える状態（loaded か sleeping）になるまで待つ（最大 5 分）
#   zsh l2ctl.command select    … このフォルダのモデルを選ぶ（L2 なら Qwen4、L2U なら Uncensored 版。動いていたら切り替える）
#   zsh l2ctl.command quit      … 「終了」を押す（モデルも止まる）
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
L2="${0:A:h}"; BASE="${L2_HOME:-$L2}"; WORK="${L2_WORK:-$L2/_work}"   # BASE は、どのモデルか（L2 か L2U）。_work は L2/_work に 1 つ
exec python3 - "$WORK" "${1:-status}" "$L2/model.json" "$BASE/model.json" "${2:-}" <<'PY'
import json, os, re, sys, time
from pathlib import Path
from urllib.request import ProxyHandler, Request, build_opener

work, action = Path(sys.argv[1]), sys.argv[2]
port = int(json.loads(Path(sys.argv[3]).read_text(encoding="utf-8")).get("uiPort", 49300))
try:
    port = int(json.loads((work / "settings.json").read_text()).get("uiPort", port))
except Exception:
    pass
port = int(os.environ.get("L2_UI_PORT") or port)
base = f"http://127.0.0.1:{port}"
opener = build_opener(ProxyHandler({}))
try:
    page = opener.open(base + "/", timeout=5).read().decode()
    token = re.search(r'name="l2-token" content="([^"]+)"', page).group(1)
except Exception:
    print("✖ 管理ウィンドウが開いていません。先に「zsh ローカルLLM管理ウィンドウ.command」を実行してください")
    sys.exit(1)

here = json.loads(Path(sys.argv[4]).read_text(encoding="utf-8"))["id"]   # このフォルダのモデル

def call(path, post=False, body=None):
    request = Request(base + path, data=json.dumps(body or {}).encode() if post else None, headers={"X-L2-Token": token, "Content-Type": "application/json"})
    return json.load(opener.open(request, timeout=60))

def show():
    data = call("/api/status")
    line = f"{data['state']}  {data['model']}  メモリ {data.get('memoryGB', 0):.1f}GB  準備 {'OK' if data['setup']['ready'] else '未完了'}"
    if data.get("lastError"):
        line += "\n" + data["lastError"]
    print(line)
    return data

if action == "status":
    show()
elif action == "select":
    result = call("/api/select", post=True, body={"id": sys.argv[5] or here})
    print(("✔ " if result.get("ok") else "✖ ") + result.get("message", ""))
    sys.exit(0 if result.get("ok") else 1)
elif action in ("start", "stop", "restart", "quit"):
    if action in ("start", "restart") and call("/api/status")["modelId"] != here:
        call("/api/select", post=True, body={"id": here})   # このフォルダのモデルを選んでから起動する
    result = call("/api/" + action, post=True)
    print(("✔ " if result.get("ok") else "✖ ") + result.get("message", ""))
    sys.exit(0 if result.get("ok") else 1)
elif action == "wait":
    deadline = time.time() + 300
    while time.time() < deadline:
        data = call("/api/status")
        if data["modelId"] != here:
            print(f"✖ 選んであるのは {data['model']} です。このフォルダのモデルを使うには、先に start を実行してください")
            sys.exit(1)
        if data["state"] in ("loaded", "sleeping"):   # 寝ていても、依頼が来れば自分で起きるので使える
            label = "読み込み済み" if data["state"] == "loaded" else "寝ています（依頼が来ると起きます）"
            print(f"✔ {label}（メモリ {data.get('memoryGB', 0):.1f}GB）")
            sys.exit(0)
        if data["state"] == "stopped":
            print("✖ 止まっています。" + (data.get("lastError") or "先に start を実行してください"))
            sys.exit(1)
        time.sleep(2)
    print("✖ 5 分待っても読み込みが終わりません")
    sys.exit(1)
else:
    print("使い方: zsh l2ctl.command status|select|start|stop|restart|wait|quit")
    sys.exit(2)
PY
