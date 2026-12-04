#!/bin/zsh
# 専用ウィンドウのアプリ（_work/<アプリ名>.app）を作る。アプリ名・識別子・アイコンは、入れたモデルのフォルダ（L2 か L2U）の model.json と icon.png から。
# もう新しいものがあれば何もしない。
#   zsh manager/build-window.zsh <入れたモデルのフォルダ> <_work の場所>   … できたアプリの場所を出力する。作れなければ終わりの値 1
M="${0:A:h}"; BASE="$1"; WORK="$2"
NAME=$(python3 "$M/modelinfo.py" "$BASE" appName); BUNDLE=$(python3 "$M/modelinfo.py" "$BASE" bundleId)
[ -n "$NAME" ] || NAME="LocalLLMManager"
[ -n "$BUNDLE" ] || BUNDLE="jp.gridjapan.l2manager"
APP="$WORK/$NAME.app"; BIN="$APP/Contents/MacOS/l2-window"; ICON="$BASE/icon.png"
if [ ! -x "$BIN" ] || [ "$M/window.swift" -nt "$BIN" ] || [ "$0" -nt "$BIN" ] || [ "$BASE/model.json" -nt "$BIN" ] || [ "$ICON" -nt "$BIN" ]; then
  command -v swiftc >/dev/null || exit 1
  rm -rf "$WORK"/*.app(N)
  mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
  ICONKEY=""
  if [ -f "$ICON" ]; then
    # アイコン（icon.png）から、Dock 用の .icns を作る
    SET="$WORK/icon.iconset"; rm -rf "$SET"; mkdir -p "$SET"
    for size in 16 32 128 256 512; do
      sips -z $size $size "$ICON" --out "$SET/icon_${size}x${size}.png" >/dev/null 2>&1
      sips -z $((size * 2)) $((size * 2)) "$ICON" --out "$SET/icon_${size}x${size}@2x.png" >/dev/null 2>&1
    done
    iconutil -c icns "$SET" -o "$APP/Contents/Resources/icon.icns" 2>/dev/null && ICONKEY="<key>CFBundleIconFile</key><string>icon</string>"
    cp "$ICON" "$APP/Contents/Resources/icon.png"
    rm -rf "$SET"
  fi
  cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>$BUNDLE</string>
  <key>CFBundleName</key><string>$NAME</string>
  <key>CFBundleDisplayName</key><string>$NAME</string>
  <key>CFBundleExecutable</key><string>l2-window</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  $ICONKEY
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
</dict></plist>
PLIST
  swiftc -O -target arm64-apple-macos12.0 "$M/window.swift" -o "$BIN" 2>"$WORK/swiftc.log" || { rm -rf "$APP"; exit 1; }
  codesign --force --sign - "$APP" 2>>"$WORK/swiftc.log"   # この Mac の中だけの署名（アプリとして開くため）
fi
print -r -- "$APP"
