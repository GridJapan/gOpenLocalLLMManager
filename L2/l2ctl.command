#!/bin/zsh
# 管理ウィンドウのボタンを、ターミナル（や AI）から押すためのコマンド。管理ウィンドウを開いてあるときに使う。
#   zsh l2ctl.command status    … 状態を 1 行で出す（stopped / loading / loaded / sleeping と、メモリ）
#   zsh l2ctl.command start     … 「起動」を押す
#   zsh l2ctl.command stop      … 「停止」を押す
#   zsh l2ctl.command restart   … 「再起動」を押す
#   zsh l2ctl.command wait      … 使える状態（loaded か sleeping）になるまで待つ（最大 5 分）
#   zsh l2ctl.command context 1048576 … コンテキストの長さを変える（32768・65536・131072・262144・524288・1048576。モデルを起動し直す）
#   zsh l2ctl.command lan-on    … 同じネットワークの別の PC から使えるようにする（API キー必須。モデルを起動し直す）
#   zsh l2ctl.command lan-off   … この Mac の中からだけ使える形に戻す
#   zsh l2ctl.command connection            … 接続先・モデル名を出す（API キーは、置いてあるファイルの場所だけ）
#   zsh l2ctl.command connection --show-key … API キーそのものも出す（人に見せない。別の PC に写すときだけ）
#   zsh l2ctl.command quit      … 「終了」を押す（モデルも止まる）
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
L2="${0:A:h}"; BASE="${L2_HOME:-$L2}"; WORK="${L2_WORK:-$L2/_work}"   # BASE は、どのモデルか（L2 か L2U）。_work は L2/_work に 1 つ
zsh "$L2/manager/guard.zsh" "$BASE" "$WORK" check || exit 1   # 入れてあるのが、このフォルダのモデルかを確かめる（L2 と L2U は、どちらか 1 つ）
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
    print("✖ 管理ウィンドウが開いていません。先に「zsh LocalLLMManager.command」を実行してください")
    sys.exit(1)

def call(path, post=False, body=None):
    request = Request(base + path, data=json.dumps(body or {}).encode() if post else None, headers={"X-L2-Token": token, "Content-Type": "application/json"})
    return json.load(opener.open(request, timeout=60))

def show():
    data = call("/api/status")
    line = f"{data['state']}  {data['model']}  メモリ {data.get('memoryGB', 0):.1f}GB  コンテキスト {data['settings']['context']:,}  準備 {'OK' if data['setup']['ready'] else '未完了'}"
    if data.get("lastError"):
        line += "\n" + data["lastError"]
    print(line)
    return data

if action == "status":
    show()
elif action == "context":
    choices = call("/api/status")["contexts"]
    if not sys.argv[5].isdigit() or int(sys.argv[5]) not in choices:
        print("使い方: zsh l2ctl.command context <長さ>   選べる長さ: " + "・".join(str(c) for c in choices))
        sys.exit(2)
    result = call("/api/settings", post=True, body={"context": int(sys.argv[5])})
    print(("✔ " if result.get("ok") else "✖ ") + result.get("message", ""))
    if result.get("ok"):
        print(f"  コンテキスト: {int(sys.argv[5]):,}。OpenCode の設定の limit.context も同じ値にしてください")
    sys.exit(0 if result.get("ok") else 1)
elif action in ("lan-on", "lan-off"):
    result = call("/api/settings", post=True, body={"allowLan": action == "lan-on"})
    print(("✔ " if result.get("ok") else "✖ ") + result.get("message", ""))
    if result.get("ok") and action == "lan-on":
        print("  別の PC からの接続先と API キーは: zsh l2ctl.command connection")
    sys.exit(0 if result.get("ok") else 1)
elif action == "connection":
    info = call("/api/connection")
    print("この Mac の中から: " + info["baseUrl"])
    print("モデル名: " + info["model"])
    if info["allowLan"]:
        print("別の PC から: " + (info["lanBaseUrl"] or "（この Mac の LAN のアドレスが分かりません。Wi-Fi か LAN につながっていますか）"))
        if sys.argv[5] == "--show-key":
            print("API キー: " + info["apiKey"])
        else:
            print("API キー: " + str(work / "run" / "api-key") + " にあります（中身を出すには --show-key）")
        print("この Mac の中からつなぐときも、API キーが要ります")
    else:
        print("別の PC からは使えません（使えるようにするには: zsh l2ctl.command lan-on）")
        print("API キー: 不要")
elif action in ("start", "stop", "restart", "quit"):
    result = call("/api/" + action, post=True)
    print(("✔ " if result.get("ok") else "✖ ") + result.get("message", ""))
    sys.exit(0 if result.get("ok") else 1)
elif action == "wait":
    deadline = time.time() + 300
    while time.time() < deadline:
        data = call("/api/status")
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
    print("使い方: zsh l2ctl.command status|start|stop|restart|wait|context <長さ>|lan-on|lan-off|connection|quit")
    sys.exit(2)
PY
