#!/usr/bin/env python3
"""model.json の値を、シェルのスクリプトから読むための小さなコマンド。
  modelinfo.py <model.json のあるフォルダ> <キー>     … id・name・title・bundleId・folder・apiPort・uiPort・source
  modelinfo.py <model.json のあるフォルダ> files      … 1 行に「名前|URL|バイト数|SHA-256」"""
import json
import sys
from pathlib import Path

model = json.loads((Path(sys.argv[1]) / "model.json").read_text(encoding="utf-8"))
key = sys.argv[2]
if key == "files":
    for item in model["files"]:
        print("|".join([item["name"], item["url"], str(item["bytes"]), item["sha256"]]))
else:
    print(model.get(key, ""))
