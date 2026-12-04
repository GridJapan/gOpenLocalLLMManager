#!/usr/bin/env python3
"""管理サーバーの試験。モデルも llama.cpp も要らない（偽の llama-server を使う）。
実行: python3 -m unittest discover -s tests -v   （L2 フォルダで）"""
import importlib.util
import json
import os
import socket
import stat
import sys
import tempfile
import threading
import time
import unittest
from http.server import ThreadingHTTPServer
from pathlib import Path
from urllib.error import HTTPError
from urllib.request import ProxyHandler, Request, build_opener

HERE = Path(__file__).resolve().parent
opener = build_opener(ProxyHandler({}))


def free_port() -> int:
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]


def load_manager(work: Path, models: Path):
    os.environ.update({"L2_WORK": str(work), "L2_MODEL_DIR": str(models)})
    spec = importlib.util.spec_from_file_location("l2_manager", HERE.parent / "manager" / "manager.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class ManagerTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = Path(self.tmp.name)
        self.work, self.models = root / "work", root / "models"
        self.models.mkdir()
        self.m = load_manager(self.work, self.models)
        # 小さいファイルを「モデル」にする（大きさだけ合わせる）。L2 と L2U の両方を置く
        for model in self.m.MODELS.values():
            for item in model["files"]:
                item["bytes"] = 16
                (self.models / item["name"]).write_bytes(b"0" * 16)
        self.first, self.second = list(self.m.MODELS)[:2]
        # 偽の llama-server（名前に llama-server を含む実行ファイル）
        fake = root / "llama-server"
        fake.write_text(f"#!/bin/sh\nexec {sys.executable} {HERE / 'fake-llama-server.py'} \"$@\"\n")
        fake.chmod(fake.stat().st_mode | stat.S_IXUSR)
        os.environ["LLAMA_SERVER"] = str(fake)
        self.api_port, self.ui_port = free_port(), free_port()
        self.m.save_settings(self.m.validate_settings({"apiPort": self.api_port, "uiPort": self.ui_port}))

    def tearDown(self):
        self.m.stop_server()
        for name in ("L2_WORK", "L2_MODEL_DIR", "LLAMA_SERVER"):
            os.environ.pop(name, None)
        self.tmp.cleanup()

    def wait_state(self, wanted: str) -> dict:
        for _ in range(50):
            data = self.m.probe()
            if data["state"] == wanted:
                return data
            time.sleep(0.2)
        self.fail(f"{wanted} になりません: {data}")

    def test_settings_validation(self):
        self.assertEqual(self.m.validate_settings({})["context"], 262144)
        for bad in ({"apiPort": 80}, {"apiPort": True}, {"context": 1000}, {"idleMinutes": -1}, {"allowLan": "yes"}, {"apiPort": 5000, "uiPort": 5000}):
            with self.assertRaises(ValueError):
                self.m.validate_settings(bad)

    def test_setup_check_reports_missing_file(self):
        self.assertTrue(self.m.setup_check()["ready"])
        (self.models / self.m.MODELS[self.first]["files"][0]["name"]).unlink()
        check = self.m.setup_check()
        self.assertFalse(check["ready"])
        self.assertFalse(self.m.start_server()["ok"])

    def test_start_status_stop(self):
        self.assertEqual(self.m.probe()["state"], "stopped")
        self.assertTrue(self.m.start_server()["ok"])
        data = self.wait_state("loaded")
        self.assertGreater(data["pid"], 0)
        self.assertTrue(self.m.load_settings()["standby"])
        self.assertTrue(self.m.stop_server()["ok"])
        self.assertEqual(self.m.probe()["state"], "stopped")
        self.assertFalse(self.m.port_in_use(self.api_port))
        self.assertFalse(self.m.load_settings()["standby"])

    def test_only_one_model_runs_at_a_time(self):
        self.assertEqual(self.m.load_settings()["selected"], self.first)
        self.assertTrue(self.m.start_server()["ok"])
        first = self.wait_state("loaded")
        self.assertEqual(first["runningId"], self.first)
        first_port = self.m.load_settings()["apiPort"]
        # 動いている間に選び直すと、前のモデルを止めてから、選んだほうを起動する
        other_port = free_port()
        settings = self.m.load_settings()
        settings["apiPorts"][self.second] = other_port
        self.m.save_settings(settings)
        result = self.m.select_model(self.second)
        self.assertTrue(result["ok"], result)
        second = self.wait_state("loaded")
        self.assertEqual(second["runningId"], self.second)
        self.assertNotEqual(second["pid"], first["pid"])
        self.assertFalse(self.m.is_our_server(first["pid"]))
        self.assertFalse(self.m.port_in_use(first_port))
        self.assertEqual(self.m.load_settings()["apiPort"], other_port)
        status = self.m.status()
        self.assertEqual([m["selected"] for m in status["models"]].count(True), 1)
        self.assertEqual(status["badge"], self.m.MODELS[self.second].get("badge", ""))
        self.assertFalse(self.m.select_model("no-such-model")["ok"])

    def test_select_while_stopped_does_not_start(self):
        self.assertTrue(self.m.select_model(self.second)["ok"])
        self.assertEqual(self.m.load_settings()["selected"], self.second)
        self.assertEqual(self.m.probe()["state"], "stopped")

    def test_port_taken_by_another_process_is_not_touched(self):
        with socket.socket() as other:
            other.bind(("127.0.0.1", self.api_port))
            other.listen(1)
            result = self.m.start_server()
            self.assertFalse(result["ok"])
            self.assertIn("別のプロセス", result["message"])

    def test_lan_uses_key_and_local_bind_does_not(self):
        args = self.m.server_args(self.m.load_settings(), Path("/x/llama-server"))
        self.assertIn("127.0.0.1", args)
        self.assertNotIn("--api-key-file", args)
        self.m.apply_settings({"allowLan": True})
        args = self.m.server_args(self.m.load_settings(), Path("/x/llama-server"))
        self.assertIn("0.0.0.0", args)
        self.assertIn("--api-key-file", args)
        self.assertEqual(stat.S_IMODE(self.m.KEY_FILE.stat().st_mode), 0o600)
        # キーありで起動しても、管理サーバーは状態を見られる
        self.assertTrue(self.m.start_server()["ok"])
        self.wait_state("loaded")

    def test_http_requires_token_and_host(self):
        httpd = ThreadingHTTPServer(("127.0.0.1", self.ui_port), self.m.Handler)
        threading.Thread(target=httpd.serve_forever, daemon=True).start()
        base = f"http://127.0.0.1:{self.ui_port}"
        try:
            with opener.open(base + "/") as response:
                self.assertIn(self.m.UI_TOKEN, response.read().decode())
            with self.assertRaises(HTTPError) as caught:
                opener.open(base + "/api/status")
            self.assertEqual(caught.exception.code, 403)
            with self.assertRaises(HTTPError) as caught:
                opener.open(Request(base + "/api/start", data=b"{}", headers={"X-L2-Token": "wrong"}))
            self.assertEqual(caught.exception.code, 403)
            with self.assertRaises(HTTPError) as caught:
                opener.open(Request(base + "/api/status", headers={"X-L2-Token": self.m.UI_TOKEN, "Host": "evil.example"}))
            self.assertEqual(caught.exception.code, 403)
            with opener.open(Request(base + "/api/status", headers={"X-L2-Token": self.m.UI_TOKEN})) as response:
                self.assertEqual(json.load(response)["modelId"], "qwen4")
        finally:
            httpd.shutdown()
            httpd.server_close()


if __name__ == "__main__":
    unittest.main()
