#!/bin/zsh
# 専用ウィンドウのアプリ（_work/ローカルLLM管理ウィンドウL2.app）を作る。もう新しいものがあれば何もしない。
#   zsh manager/build-window.zsh <_work の場所>   … できたアプリの場所を出力する。作れなければ終わりの値 1
M="${0:A:h}"; WORK="$1"
APP="$WORK/ローカルLLM管理ウィンドウL2.app"; BIN="$APP/Contents/MacOS/l2-window"
if [ ! -x "$BIN" ] || [ "$M/window.swift" -nt "$BIN" ] || [ "$0" -nt "$BIN" ]; then
  command -v swiftc >/dev/null || exit 1
  rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS"
  cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>jp.gridjapan.l2manager</string>
  <key>CFBundleName</key><string>ローカルLLM管理ウィンドウ L2</string>
  <key>CFBundleDisplayName</key><string>ローカルLLM管理ウィンドウ L2</string>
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
