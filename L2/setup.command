#!/bin/zsh
# 準備（1 回だけ）: Mac を確かめ、llama.cpp（モデルを動かすプログラム）を L2/_work/ に作る（L2U などと共用する）。
#   zsh setup.command          … 途中で聞かれたら y / n で答える
#   zsh setup.command --yes    … 聞かずに進める（AI に頼むとき）
# モデル（約 35GB）は落とさない。モデルは download-model.command。
set -u
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
L2="${0:A:h}"; BASE="${L2_HOME:-$L2}"; WORK="${L2_WORK:-$L2/_work}"   # BASE は、どのモデルか（L2 か L2U）。_work は L2/_work に 1 つ
NAME=$(python3 "$L2/manager/modelinfo.py" "$BASE" name)
# Qwen4 を読める llama.cpp（公式。Qwen4 の対応 ggml-org/llama.cpp#33626 を含む）。この版で確かめた
LLAMA_COMMIT="59b716523f1ba73be12a9f0f51eb4c072b7fa523"
YES=0; [ "${1:-}" = "--yes" ] && YES=1
ask() { [ $YES = 1 ] && return 0; printf "%s [y/N] " "$1"; read -r a; [[ "$a" == [yY]* ]]; }
fail() { echo "✖ $1" >&2; exit 1; }

echo "━━ ローカルLLM管理ウィンドウ（$NAME）の準備 ━━"
[ "$(uname -s)" = "Darwin" ] || fail "Mac 専用です（$(uname -s) では動きません）"
[ "$(uname -m)" = "arm64" ] || fail "Apple シリコン（M1 以降）の Mac が要ります（この Mac は $(uname -m)）"
MEM=$(( $(sysctl -n hw.memsize) / 1073741824 ))
echo "✔ Mac（Apple シリコン）・メモリ ${MEM}GB・macOS $(sw_vers -productVersion)"
if [ $MEM -lt 48 ]; then
  echo "⚠ メモリが 48GB より少ない Mac です。このモデルは動かすと約 29GB を使います（96GB の Mac で実測）。"
  echo "  36GB 以下では、ほかのアプリを閉じても足りない見込みです。"
  ask "それでも続けますか？" || exit 1
fi

xcode-select -p >/dev/null 2>&1 || fail "コマンドライン・デベロッパツールがありません。ターミナルで「xcode-select --install」を実行し、入れ終えてからもう一度実行してください"
echo "✔ コマンドライン・デベロッパツール（$(xcode-select -p)）"
# 入れられるのは L2 か L2U のどちらか 1 つ。ここで「このフォルダのモデルを入れる」と記録する（もう片方を入れてあれば、ここで止まる）
zsh "$L2/manager/guard.zsh" "$BASE" "$WORK" claim || exit 1
echo "✔ この Mac に入れるモデル: $NAME（${BASE:t}）"
command -v git >/dev/null || fail "git がありません"
if ! command -v cmake >/dev/null; then
  if command -v brew >/dev/null; then
    ask "cmake（ビルドの道具）がありません。Homebrew で入れますか？（brew install cmake）" || fail "cmake が要ります"
    brew install cmake || fail "cmake を入れられませんでした"
  else
    fail "cmake がありません。Homebrew（https://brew.sh）を入れてから「brew install cmake」を実行し、もう一度実行してください"
  fi
fi
echo "✔ cmake（$(cmake --version | head -1)）"

BUILD="$WORK"
SRC="$BUILD/llama.cpp"; BIN="$SRC/build/bin/llama-server"
mkdir -p "$WORK" "$BUILD"
if [ -x "$BIN" ] && [ "$(git -C "$SRC" rev-parse HEAD 2>/dev/null)" = "$LLAMA_COMMIT" ]; then
  echo "✔ llama-server は作ってあります"
else
  echo "→ llama.cpp を取ってきて作ります（数分かかります。場所: $SRC）"
  if [ ! -d "$SRC/.git" ]; then
    git clone --filter=blob:none https://github.com/ggml-org/llama.cpp "$SRC" || fail "llama.cpp を取れませんでした"
  fi
  git -C "$SRC" fetch --filter=blob:none origin "$LLAMA_COMMIT" 2>/dev/null
  git -C "$SRC" checkout -q "$LLAMA_COMMIT" || fail "llama.cpp の版（$LLAMA_COMMIT）に切り替えられませんでした"
  cmake -S "$SRC" -B "$SRC/build" -DGGML_METAL=ON -DLLAMA_CURL=OFF -DCMAKE_BUILD_TYPE=Release >"$BUILD/cmake-configure.log" 2>&1 || { tail -20 "$BUILD/cmake-configure.log" >&2; fail "cmake の設定に失敗しました（$BUILD/cmake-configure.log）"; }
  cmake --build "$SRC/build" --config Release -j --target llama-server >"$BUILD/cmake-build.log" 2>&1 || { tail -30 "$BUILD/cmake-build.log" >&2; fail "ビルドに失敗しました（$BUILD/cmake-build.log）"; }
  [ -x "$BIN" ] || fail "llama-server ができていません（$BUILD/cmake-build.log）"
fi
echo "✔ llama-server: $("$BIN" --version 2>&1 | grep -m1 -i -E 'version|commit' || echo "$BIN")"

# 専用ウィンドウ（無くても、ブラウザーで開ける）
if zsh "$L2/manager/build-window.zsh" "$BASE" "$WORK" >/dev/null; then
  echo "✔ 専用ウィンドウを作りました"
else
  echo "⚠ 専用ウィンドウを作れませんでした（$WORK/swiftc.log）。管理ウィンドウはブラウザーで開きます"
fi

echo
echo "準備ができました。次は、モデル（約 35GB）を置きます:"
echo "  zsh \"$BASE/download-model.command\""
