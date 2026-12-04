#!/usr/bin/env python3
"""ローカルLLM管理ウィンドウ L2 の管理サーバー。動かせるモデルは model.json で決まる（L2 は Qwen4-35B-A3B、L2U はその Uncensored 版）。
一度に動かすモデルは 1 つだけ。

することは 3 つだけ: llama-server を起動する・止める・状態を見る。
依頼（チャット）の通り道には入らない。OpenCode などは llama-server（既定 :8240）に直接つなぐ。
標準ライブラリだけで動く（Python 3.9 以上）。
"""
from __future__ import annotations

import ctypes
import json
import os
import re
import secrets
import signal
import socket
import struct
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import ProxyHandler, Request, build_opener

CODE = Path(__file__).resolve().parent.parent          # スクリプトの置き場（L2/）
WORK = Path(os.environ.get("L2_WORK") or (CODE / "_work"))   # この Mac で作るもの（設定・ログ・llama.cpp）。モデルが増えても 1 つ
RUN = WORK / "run"
LOGS = WORK / "logs"
UI = Path(__file__).resolve().parent / "ui"
SETTINGS_FILE = WORK / "settings.json"
PID_FILE = RUN / "server.pid"
KEY_FILE = RUN / "api-key"


def discover_models() -> dict:
    """動かせるモデルの一覧。L2/model.json と、隣のフォルダ（L2U など）の model.json を読む。
    名前・ファイル・大きさ・既定のポートは model.json に書いてある。"""
    found = {}
    folders = [CODE] + sorted(d for d in CODE.parent.iterdir() if d.is_dir() and d != CODE and (d / "model.json").is_file())
    for folder in folders:
        try:
            item = json.loads((folder / "model.json").read_text(encoding="utf-8"))
            item["_dir"] = folder.name
            found[item["id"]] = item
        except (OSError, ValueError, KeyError):
            continue
    return found


MODELS = discover_models()
DEFAULT_ID = next(iter(MODELS))   # L2 のモデル


def main_file(model: dict) -> str:
    return next(f["name"] for f in model["files"] if f["role"] == "model")


def mmproj_file(model: dict) -> str:
    return next((f["name"] for f in model["files"] if f["role"] == "mmproj"), "")


CONTEXTS = [32768, 65536, 131072, 262144, 524288, 1048576]   # 1M（1,048,576）は 96GB の Mac で約 38GB
DEFAULTS = {"uiPort": int(MODELS[DEFAULT_ID].get("uiPort", 49300)), "context": 262144, "idleMinutes": 5, "allowLan": False, "standby": False}

_opener = build_opener(ProxyHandler({}))   # 127.0.0.1 への確認にプロキシの設定を使わない
_lock = threading.RLock()
_state = {"expected": False, "lastError": "", "startedAt": 0.0}
_snapshot: dict = {}
_tokens: dict = {}
_shutdown = threading.Event()
UI_TOKEN = secrets.token_urlsafe(24)


# ---------- 設定 ----------
def _int_env(name: str) -> int | None:
    try:
        return int(os.environ[name])
    except (KeyError, ValueError):
        return None


def _port(value: object, label: str) -> int:
    if isinstance(value, bool) or not isinstance(value, int) or not 1024 <= value <= 65535:
        raise ValueError(f"{label} は 1024〜65535 の整数にしてください")
    return value


def validate_settings(data: dict) -> dict:
    """設定を確かめて、足りないものを既定値で埋める。おかしな値は ValueError。
    selected は選んであるモデル。API のポートはモデルごと（apiPorts）で、apiPort は「選んであるモデルのポート」。"""
    out = dict(DEFAULTS)
    selected = data.get("selected", DEFAULT_ID)
    if selected not in MODELS:
        raise ValueError("selected は " + "・".join(MODELS) + " のどれかにしてください")
    out["selected"] = selected
    ports = {}
    raw = data.get("apiPorts", {})
    if not isinstance(raw, dict):
        raise ValueError("apiPorts の形が違います")
    for model_id, value in raw.items():
        if model_id in MODELS:
            ports[model_id] = _port(value, "API のポート")
    if "apiPort" in data:
        ports[selected] = _port(data["apiPort"], "API のポート")
    if "uiPort" in data:
        out["uiPort"] = _port(data["uiPort"], "管理ウィンドウのポート")
    out["apiPorts"] = ports
    out["apiPort"] = ports.get(selected, int(MODELS[selected].get("apiPort", 8240)))
    if out["apiPort"] == out["uiPort"]:
        raise ValueError("API のポートと管理ウィンドウのポートは別にしてください")
    if "context" in data:
        if data["context"] not in CONTEXTS:
            raise ValueError("context は " + "・".join(str(c) for c in CONTEXTS) + " のどれかにしてください")
        out["context"] = data["context"]
    if "idleMinutes" in data:
        value = data["idleMinutes"]
        if isinstance(value, bool) or not isinstance(value, int) or not 0 <= value <= 1440:
            raise ValueError("idleMinutes は 0〜1440 の整数にしてください（0 は寝ない）")
        out["idleMinutes"] = value
    for key in ("allowLan", "standby"):
        if key in data:
            if not isinstance(data[key], bool):
                raise ValueError(f"{key} は true か false にしてください")
            out[key] = data[key]
    return out


def load_settings() -> dict:
    try:
        data = json.loads(SETTINGS_FILE.read_text(encoding="utf-8"))
        settings = validate_settings(data if isinstance(data, dict) else {})
    except (OSError, ValueError):
        settings = validate_settings({})
    for env, key in (("L2_API_PORT", "apiPort"), ("L2_UI_PORT", "uiPort")):
        value = _int_env(env)
        if value:
            settings[key] = value
    return settings


def selected_model() -> dict:
    return MODELS[load_settings()["selected"]]


def save_settings(settings: dict) -> None:
    WORK.mkdir(parents=True, exist_ok=True)
    tmp = SETTINGS_FILE.with_suffix(".tmp")
    stored = {key: value for key, value in settings.items() if key != "apiPort"}   # apiPort は apiPorts から決まるので書かない
    tmp.write_text(json.dumps(stored, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    tmp.replace(SETTINGS_FILE)


# ---------- 置き場所 ----------
def model_dir(model: dict | None = None) -> Path:
    model = model or selected_model()
    return Path(os.environ.get("L2_MODEL_DIR") or (Path.home() / "models" / model["folder"])).expanduser()


def llama_server_path() -> Path | None:
    built = Path("llama.cpp") / "build" / "bin" / "llama-server"
    candidates = [os.environ.get("LLAMA_SERVER"), str(WORK / built), str(CODE / "_work" / built)]
    for item in candidates:
        if item and os.access(item, os.X_OK):
            return Path(item)
    return None


def setup_check(model: dict | None = None) -> dict:
    """入れ終わっているかを見る。足りないものを画面に出すため。"""
    model = model or selected_model()
    files = []
    for item in model["files"]:
        name, size = item["name"], item["bytes"]
        path = model_dir(model) / name
        try:
            actual = path.stat().st_size
        except OSError:
            actual = -1
        files.append({"name": name, "present": actual >= 0, "sizeOk": actual == size, "expectedBytes": size, "actualBytes": max(actual, 0)})
    binary = llama_server_path()
    return {
        "llamaServer": str(binary) if binary else "",
        "modelDir": str(model_dir(model)),
        "files": files,
        "ready": bool(binary) and all(f["sizeOk"] for f in files),
    }


def total_memory_gb() -> float:
    try:
        return int(subprocess.run(["/usr/sbin/sysctl", "-n", "hw.memsize"], capture_output=True, text=True, timeout=3).stdout) / 1024 ** 3
    except (OSError, ValueError, subprocess.SubprocessError):
        return 0.0


def lan_address() -> str:
    """この Mac の LAN のアドレス。パケットは送らない（UDP の宛先を決めるだけ）。"""
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
            sock.connect(("192.0.2.1", 9))
            return sock.getsockname()[0]
    except OSError:
        return ""


def api_key(create: bool = False) -> str:
    try:
        return KEY_FILE.read_text(encoding="utf-8").strip()
    except OSError:
        if not create:
            return ""
    RUN.mkdir(parents=True, exist_ok=True)
    os.chmod(RUN, 0o700)
    key = secrets.token_urlsafe(32)
    fd = os.open(str(KEY_FILE), os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as handle:
        handle.write(key + "\n")
    return key


# ---------- プロセス ----------
def _command_of(pid: int) -> str:
    try:
        return subprocess.run(["/bin/ps", "-p", str(pid), "-o", "command="], capture_output=True, text=True, timeout=3).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ""


def running_model_id(pid: int) -> str:
    """この PID が、ここのモデルのどれかを読んでいる llama-server なら、そのモデルの id。違えば空。ほかのプロセスを止めないための確認。"""
    command = _command_of(pid)
    if "llama-server" not in command:
        return ""
    for model_id, model in MODELS.items():
        if str(model_dir(model) / main_file(model)) in command:
            return model_id
    return ""


def is_our_server(pid: int) -> bool:
    return bool(running_model_id(pid))


def server_pid() -> int:
    try:
        pid = int(PID_FILE.read_text().strip())
    except (OSError, ValueError):
        return 0
    return pid if is_our_server(pid) else 0


def port_in_use(port: int) -> bool:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.settimeout(0.5)
        return sock.connect_ex(("127.0.0.1", port)) == 0


def server_args(settings: dict, binary: Path) -> list[str]:
    model = MODELS[settings["selected"]]
    folder = model_dir(model)
    mmproj = mmproj_file(model)
    args = [
        str(binary), "-m", str(folder / main_file(model)), *(["--mmproj", str(folder / mmproj)] if mmproj else []),
        "-c", str(settings["context"]), "-ctk", "q8_0", "-ctv", "q8_0", "-b", "2048", "-ub", "512",
        "-np", "1", "-ngl", "99", "-fa", "on", "--jinja", "-n", "16384",
        "--alias", model["id"], "--port", str(settings["apiPort"]), "--metrics",
    ]
    if settings["idleMinutes"] > 0:
        args += ["--sleep-idle-seconds", str(settings["idleMinutes"] * 60)]
    if settings["allowLan"]:
        api_key(create=True)
        args += ["--host", "0.0.0.0", "--api-key-file", str(KEY_FILE)]   # LAN に出すときは必ずキーを求める
    else:
        args += ["--host", "127.0.0.1"]
    return args


def log_tail(lines: int = 12) -> str:
    try:
        newest = max(LOGS.glob("server-*.log"), key=lambda p: p.stat().st_mtime)
        return "\n".join(newest.read_text(encoding="utf-8", errors="replace").splitlines()[-lines:])
    except (OSError, ValueError):
        return ""


def start_server() -> dict:
    with _lock:
        settings = load_settings()
        model = MODELS[settings["selected"]]
        pid = server_pid()
        if pid and running_model_id(pid) == model["id"]:
            _state["expected"] = True
            return {"ok": True, "message": "すでに起動しています"}
        if pid:
            stop_server(remember=False)   # 別のモデルが動いていたら止める。同時に 2 つは動かさない
        check = setup_check(model)
        if not check["llamaServer"]:
            return {"ok": False, "message": "llama-server がありません。L2 フォルダで setup.command を実行してください"}
        missing = [f["name"] for f in check["files"] if not f["sizeOk"]]
        if missing:
            return {"ok": False, "message": "モデルのファイルが足りません（" + "・".join(missing) + "）。" + model["_dir"] + " フォルダで download-model.command を実行してください"}
        if port_in_use(settings["apiPort"]):
            return {"ok": False, "message": f"ポート {settings['apiPort']} は別のプロセスが使っています。設定でポートを変えるか、そのプロセスを止めてください"}
        RUN.mkdir(parents=True, exist_ok=True)
        os.chmod(RUN, 0o700)
        LOGS.mkdir(parents=True, exist_ok=True)
        log_path = LOGS / time.strftime("server-%Y%m%d-%H%M%S.log")
        for old in sorted(LOGS.glob("server-*.log"))[:-9]:
            old.unlink(missing_ok=True)
        with open(log_path, "ab") as log:
            process = subprocess.Popen(server_args(settings, Path(check["llamaServer"])), stdin=subprocess.DEVNULL, stdout=log, stderr=log, start_new_session=True)
        PID_FILE.write_text(str(process.pid))
        _state.update({"expected": True, "lastError": "", "startedAt": time.time()})
        _tokens.clear()
        settings["standby"] = True
        save_settings(settings)
        return {"ok": True, "message": model["name"] + " を起動しました。モデルを読み込んでいます"}


def stop_server(remember: bool = True) -> dict:
    with _lock:
        _state["expected"] = False
        pid = server_pid()
        if remember:
            settings = load_settings()
            settings["standby"] = False
            save_settings(settings)
        if not pid:
            PID_FILE.unlink(missing_ok=True)
            return {"ok": True, "message": "止まっています"}
        try:
            os.kill(pid, signal.SIGTERM)
        except OSError:
            pass
        deadline = time.time() + 15
        while time.time() < deadline and is_our_server(pid):
            try:
                os.waitpid(pid, os.WNOHANG)   # 自分の子なら片付ける
            except OSError:
                pass
            time.sleep(0.2)
        if is_our_server(pid):
            try:
                os.kill(pid, signal.SIGKILL)
            except OSError:
                pass
        PID_FILE.unlink(missing_ok=True)
        return {"ok": True, "message": "止めました。メモリを返しました"}


# ---------- 見るだけ ----------
def server_get(path: str, port: int, limit: int = 262144, timeout: float = 0.8) -> tuple[int, str]:
    request = Request(f"http://127.0.0.1:{port}{path}")
    key = api_key()
    if key:
        request.add_header("Authorization", "Bearer " + key)
    try:
        with _opener.open(request, timeout=timeout) as response:
            return response.status, response.read(limit).decode("utf-8", "replace")
    except HTTPError as error:
        return error.code, ""
    except (OSError, ValueError):
        return 0, ""


_libproc = None


def footprint_gb(pid: int) -> float:
    """アクティビティモニタの「メモリ」と同じ値（phys_footprint）。取れなければ 0。"""
    global _libproc
    try:
        if _libproc is None:
            _libproc = ctypes.CDLL("/usr/lib/libproc.dylib")
        buffer = ctypes.create_string_buffer(512)
        if _libproc.proc_pid_rusage(int(pid), 2, buffer) != 0:
            return 0.0
        return struct.unpack_from("Q", buffer, 72)[0] / 1024 ** 3
    except (OSError, ValueError, AttributeError, struct.error):
        return 0.0


def process_usage(pid: int) -> tuple[float, float]:
    """(CPU %, メモリ GB)。メモリは phys_footprint と RSS の大きいほう。
    llama.cpp は重みをファイルのまま割り当てる（mmap）ので、phys_footprint だけでは重みが入らず小さく出る。"""
    try:
        out = subprocess.run(["/bin/ps", "-p", str(pid), "-o", "%cpu=,rss="], capture_output=True, text=True, timeout=3).stdout.split()
        cpu, rss_gb = float(out[0]), float(out[1]) / 1024 ** 2
    except (OSError, ValueError, IndexError, subprocess.SubprocessError):
        return 0.0, 0.0
    return cpu, max(rss_gb, footprint_gb(pid))


def token_rates(port: int) -> tuple[float, float, bool]:
    """(読む速さ, 書く速さ, 答えている最中か)。速さはトークン/秒。llama-server の /metrics を見るだけ。
    数字は依頼が 1 つ終わるたびに進むので、進んだ分を「かかった秒数」で割って速さにし、5 秒のあいだ出しておく。"""
    code, text = server_get("/metrics", port, limit=65536)
    now = time.monotonic()
    found = {m.group(1): float(m.group(2)) for m in re.finditer(r"^llamacpp:(\w+)\s+([0-9.eE+-]+)\s*$", text, re.M)}
    names = ("prompt_tokens_total", "prompt_seconds_total", "tokens_predicted_total", "tokens_predicted_seconds_total")
    if code != 200 or any(name not in found for name in names):
        _tokens.clear()
        return 0.0, 0.0, False
    busy = found.get("requests_processing", 0) > 0
    current = [found[name] for name in names]
    previous = _tokens.get("counters")
    if previous and all(c >= p for c, p in zip(current, previous)):
        d_in, d_in_s, d_out, d_out_s = (c - p for c, p in zip(current, previous))
        if d_in > 0 and d_in_s > 0:
            _tokens.update({"inRate": d_in / d_in_s, "inAt": now})
        if d_out > 0 and d_out_s > 0:
            _tokens.update({"outRate": d_out / d_out_s, "outAt": now})
    _tokens["counters"] = current
    rate_in = _tokens.get("inRate", 0.0) if now - _tokens.get("inAt", -99.0) < 5 else 0.0
    rate_out = _tokens.get("outRate", 0.0) if now - _tokens.get("outAt", -99.0) < 5 else 0.0
    return rate_in, rate_out, busy


def probe() -> dict:
    settings = load_settings()
    port = settings["apiPort"]
    pid = server_pid()
    result = {"state": "stopped", "pid": pid, "runningId": running_model_id(pid) if pid else "", "cpu": 0.0, "memoryGB": 0.0, "tokInPerSec": 0.0, "tokOutPerSec": 0.0, "busy": False}
    if not pid:
        if _state["expected"]:
            _state["expected"] = False
            _state["lastError"] = "llama-server が止まりました。ログの終わり:\n" + log_tail()
        return result
    result["cpu"], result["memoryGB"] = process_usage(pid)
    code, _ = server_get("/health", port, limit=2048)
    if code != 200:
        result["state"] = "loading"
        return result
    code, props = server_get("/props", port)
    sleeping = code == 200 and re.search(r'"is_sleeping"\s*:\s*true', props) is not None
    result["state"] = "sleeping" if sleeping else "loaded"
    result["tokInPerSec"], result["tokOutPerSec"], result["busy"] = token_rates(port)
    return result


def refresh() -> None:
    """状態を見直して、画面に返す値（_snapshot）を新しくする。起動・停止・切り替えの直後にも呼ぶ（前のモデルの値を返さないため）。"""
    global _snapshot
    try:
        with _lock:
            data = probe()
        data["at"] = time.time()
        _snapshot = data
    except Exception as error:  # noqa: BLE001  見るだけの処理で管理サーバーを落とさない
        _snapshot = {"state": "stopped", "error": str(error), "at": time.time()}


def sampler() -> None:
    while not _shutdown.is_set():
        refresh()
        _shutdown.wait(1.0)


def status() -> dict:
    settings = load_settings()
    model = MODELS[settings["selected"]]
    data = dict(_snapshot) if _snapshot else {"state": "stopped"}
    models = [{"id": m["id"], "name": m["name"], "badge": m.get("badge", ""), "dir": m["_dir"], "selected": m["id"] == model["id"],
               "ready": setup_check(m)["ready"]} for m in MODELS.values()]
    data.update({
        "model": model["name"], "modelId": model["id"], "badge": model.get("badge", ""), "dir": model["_dir"], "models": models,
        "settings": settings, "contexts": CONTEXTS,
        "setup": setup_check(model), "lastError": _state["lastError"], "totalMemoryGB": round(total_memory_gb(), 1),
    })
    return data


def connection() -> dict:
    settings = load_settings()
    info = {"baseUrl": f"http://127.0.0.1:{settings['apiPort']}/v1", "model": settings["selected"], "allowLan": settings["allowLan"], "lanBaseUrl": "", "apiKey": ""}
    if settings["allowLan"]:
        address = lan_address()
        info["lanBaseUrl"] = f"http://{address}:{settings['apiPort']}/v1" if address else ""
        info["apiKey"] = api_key(create=True)
    return info


def apply_settings(body: dict) -> dict:
    with _lock:
        current = load_settings()
        merged = dict(current)
        for key in ("apiPort", "context", "idleMinutes", "allowLan"):
            if key in body:
                merged[key] = body[key]
        try:
            merged = validate_settings(merged)
        except ValueError as error:
            return {"ok": False, "message": str(error)}
        running = bool(server_pid())
        if running:
            stop_server(remember=False)
        save_settings(merged)
        if running:
            result = start_server()
            return {"ok": result["ok"], "message": "設定を変えて起動し直しました" if result["ok"] else result["message"]}
        return {"ok": True, "message": "設定を保存しました"}


def select_model(model_id: object) -> dict:
    """動かすモデルを選び直す。動いていたら、止めてから、選んだほうを起動する（同時に 2 つは動かさない）。"""
    with _lock:
        if model_id not in MODELS:
            return {"ok": False, "message": "そのモデルはありません（" + "・".join(MODELS) + "）"}
        settings = load_settings()
        name = MODELS[model_id]["name"]
        if settings["selected"] == model_id:
            return {"ok": True, "message": name + " を選んであります"}
        running = bool(server_pid())
        if running:
            stop_server(remember=False)
        settings.pop("apiPort", None)   # 前のモデルのポートを持ち越さない
        settings["selected"] = model_id
        save_settings(validate_settings(settings))
        _state["lastError"] = ""
        if running:
            result = start_server()
            return {"ok": result["ok"], "message": name + " に切り替えました。モデルを読み込んでいます" if result["ok"] else result["message"]}
        return {"ok": True, "message": name + " を選びました"}


# ---------- HTTP ----------
class Handler(BaseHTTPRequestHandler):
    server_version = "L2Manager"

    def log_message(self, *_args) -> None:
        return

    def _send(self, status_code: int, body: bytes, content_type: str) -> None:
        self.send_response(status_code)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        self.wfile.write(body)

    def _json(self, value: dict, status_code: int = 200) -> None:
        self._send(status_code, json.dumps(value, ensure_ascii=False).encode("utf-8"), "application/json; charset=utf-8")

    def _allowed(self, api: bool) -> bool:
        """この Mac のブラウザー・管理ウィンドウからの依頼だけを受ける。
        Host を確かめ（別のサイトからの DNS の付け替えを防ぐ）、/api/ は画面に埋めたトークンを求める（別のサイトのページからの操作を防ぐ）。"""
        port = self.server.server_address[1]
        if self.headers.get("Host", "") not in (f"127.0.0.1:{port}", f"localhost:{port}"):
            return False
        return not api or secrets.compare_digest(self.headers.get("X-L2-Token", ""), UI_TOKEN)

    def do_GET(self) -> None:  # noqa: N802
        path = self.path.split("?", 1)[0]
        if not self._allowed(path.startswith("/api/")):
            return self._json({"ok": False, "message": "forbidden"}, 403)
        if path == "/":
            html = (UI / "index.html").read_text(encoding="utf-8").replace("__L2_TOKEN__", UI_TOKEN)
            return self._send(200, html.encode("utf-8"), "text/html; charset=utf-8")
        if path in ("/style.css", "/app.js"):
            kind = "text/css" if path.endswith(".css") else "application/javascript"
            return self._send(200, (UI / path[1:]).read_bytes(), kind + "; charset=utf-8")
        if path == "/api/status":
            return self._json(status())
        if path == "/api/connection":
            return self._json(connection())
        self._json({"ok": False, "message": "not found"}, 404)

    def do_POST(self) -> None:  # noqa: N802
        path = self.path.split("?", 1)[0]
        if not self._allowed(True):
            return self._json({"ok": False, "message": "forbidden"}, 403)
        try:
            length = min(int(self.headers.get("Content-Length") or 0), 65536)
            body = json.loads(self.rfile.read(length) or b"{}")
            if not isinstance(body, dict):
                raise ValueError
        except ValueError:
            return self._json({"ok": False, "message": "JSON を読めません"}, 400)
        actions = {
            "/api/start": start_server,
            "/api/stop": stop_server,
            "/api/restart": lambda: (stop_server(remember=False), start_server())[1],
            "/api/settings": lambda: apply_settings(body),
            "/api/select": lambda: select_model(body.get("id")),
        }
        if path in actions:
            result = actions[path]()
            refresh()
            return self._json(result)
        if path == "/api/quit":
            self._json({"ok": True, "message": "終了します"})
            threading.Thread(target=shutdown, daemon=True).start()
            return
        self._json({"ok": False, "message": "not found"}, 404)


_httpd: ThreadingHTTPServer | None = None


def shutdown() -> None:
    """管理サーバーを終える。モデルも止めてメモリを返す（次に開いたときのために、待機の設定は残す）。"""
    if _shutdown.is_set():
        return
    _shutdown.set()
    stop_server(remember=False)
    if _httpd:
        _httpd.shutdown()


def main() -> None:
    global _httpd
    WORK.mkdir(parents=True, exist_ok=True)
    settings = load_settings()
    wanted = os.environ.get("L2_SELECT", "")   # 開いたフォルダ（L2 か L2U）のモデルを、起動の前に選んでおく
    if wanted in MODELS and wanted != settings["selected"] and not server_pid():
        settings.pop("apiPort", None)
        settings["selected"] = wanted
        settings = validate_settings(settings)
        save_settings(settings)
    try:
        _httpd = ThreadingHTTPServer(("127.0.0.1", settings["uiPort"]), Handler)
    except OSError as error:
        print(f"管理サーバーを起動できません（ポート {settings['uiPort']}）: {error}", file=sys.stderr)
        sys.exit(1)
    _httpd.daemon_threads = True
    for sig in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(sig, lambda *_: threading.Thread(target=shutdown, daemon=True).start())
    threading.Thread(target=sampler, daemon=True).start()
    if server_pid():
        _state["expected"] = True   # 前の管理サーバーが残した llama-server を引き継ぐ
    elif settings["standby"] and setup_check()["ready"]:
        print(start_server()["message"], flush=True)
    print(f"管理サーバー: http://127.0.0.1:{settings['uiPort']}/", flush=True)
    _httpd.serve_forever()
    _httpd.server_close()


if __name__ == "__main__":
    main()
