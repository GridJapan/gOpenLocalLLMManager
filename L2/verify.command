#!/bin/zsh
# 起動したモデルに、文字の依頼と画像の依頼を 1 つずつ送って確かめる（管理ウィンドウで「起動」を押したあとに実行する）。
#   zsh verify.command
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
L2="${0:A:h}"; WORK="${L2_WORK:-$L2/_work}"
exec python3 - "$WORK" <<'PY'
import base64, json, os, struct, sys, time, zlib
from pathlib import Path
from urllib.request import ProxyHandler, Request, build_opener

work = Path(sys.argv[1])
port = 8240
try:
    port = int(json.loads((work / "settings.json").read_text()).get("apiPort", port))
except Exception:
    pass
port = int(os.environ.get("L2_API_PORT") or port)
try:
    key = (work / "run" / "api-key").read_text().strip()
except OSError:
    key = ""
opener = build_opener(ProxyHandler({}))

def png(width=96, height=96, rgb=(220, 30, 30)):
    """赤 1 色の PNG を作る（リポジトリに画像を置かないため）。"""
    row = b"\x00" + bytes(rgb) * width
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(row * height)) + chunk(b"IEND", b"")

def ask(content, label):
    body = {"model": "qwen4", "stream": False, "max_tokens": 400, "messages": [{"role": "user", "content": content}]}
    request = Request(f"http://127.0.0.1:{port}/v1/chat/completions", data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
    if key:
        request.add_header("Authorization", "Bearer " + key)
    start = time.time()
    try:
        with opener.open(request, timeout=600) as response:
            data = json.load(response)
    except Exception as error:
        print(f"✖ {label}: つながりません（{error}）。管理ウィンドウで「起動」を押してありますか？")
        sys.exit(1)
    answer = (data["choices"][0]["message"].get("content") or "").strip()
    usage, timings = data.get("usage", {}), data.get("timings", {})
    speed = timings.get("predicted_per_second")
    print(f"{label}: 「{answer}」（{time.time() - start:.1f} 秒・書いた {usage.get('completion_tokens', '?')} トークン" + (f"・毎秒 {speed:.0f} トークン" if speed else "") + "）")
    return answer

ok = True
answer = ask("1+1は？数字だけ答えて。", "文字")
if "2" not in answer:
    ok = False
    print("  ✖ 「2」が返りませんでした")
image = "data:image/png;base64," + base64.b64encode(png()).decode()
answer = ask([{"type": "text", "text": "この画像は何色ですか？色の名前だけ日本語で答えて。"}, {"type": "image_url", "image_url": {"url": image}}], "画像")
if "赤" not in answer:
    ok = False
    print("  ✖ 「赤」が返りませんでした")
print("✔ 文字も画像も答えました" if ok else "✖ 期待した答えになりませんでした")
sys.exit(0 if ok else 1)
PY
