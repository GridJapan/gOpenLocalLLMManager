#!/bin/zsh
# 専用ウィンドウのアプリ（_work/ローカルLLM管理ウィンドウ.app）を作る。名前と識別子は model.json から。もう新しいものがあれば何もしない。
#   zsh manager/build-window.zsh <model.json のあるフォルダ> <_work の場所>   … できたアプリの場所を出力する。作れなければ終わりの値 1
M="${0:A:h}"; BASE="$1"; WORK="$2"
TITLE=$(python3 "$M/modelinfo.py" "$BASE" title); BUNDLE=$(python3 "$M/modelinfo.py" "$BASE" bundleId)
APP="$WORK/ローカルLLM管理ウィンドウ.app"; BIN="$APP/Contents/MacOS/l2-window"
if [ ! -x "$BIN" ] || [ "$M/window.swift" -nt "$BIN" ] || [ "$0" -nt "$BIN" ] || [ "$BASE/model.json" -nt "$BIN" ]; then
  command -v swiftc >/dev/null || exit 1
  rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS"
  cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>$BUNDLE</string>
  <key>CFBundleName</key><string>$TITLE</string>
  <key>CFBundleDisplayName</key><string>$TITLE</string>
  <key>CFBundleExecutable</key><string>l2-window</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
</dict></plist>
PLIST
  swiftc -O -target arm64-apple-macos12.0 "$M/window.swift" -o "$BIN" 2>"$WORK/swiftc.log" || { rm -rf "$APP"; exit 1; }
  codesign --force --sign - "$APP" 2>>"$WORK/swiftc.log"   # この Mac の中だけの署名（アプリとして開くため）
fi
print -r -- "$APP"
