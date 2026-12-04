#!/bin/zsh
# このフォルダのモデル（model.json に書いてあるファイル）を Hugging Face から落として、中身（SHA-256）を確かめる。
#   zsh download-model.command           … 落としてよいかを聞いてから落とす
#   zsh download-model.command --yes     … 聞かずに落とす
#   zsh download-model.command --check   … 落とさず、置いてあるファイルを確かめるだけ
# 途中で止めても、もう一度実行すれば続きから落とす。
set -u
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
L2="${0:A:h}"; BASE="${L2_HOME:-$L2}"
WORK="${L2_WORK:-$L2/_work}"
zsh "$L2/manager/guard.zsh" "$BASE" "$WORK" check || exit 1   # 入れてあるのが、このフォルダのモデルかを確かめる（L2 と L2U は、どちらか 1 つ）
NAME=$(python3 "$L2/manager/modelinfo.py" "$BASE" name)
SOURCE=$(python3 "$L2/manager/modelinfo.py" "$BASE" source)
DIR="${L2_MODEL_DIR:-$HOME/models/$(python3 "$L2/manager/modelinfo.py" "$BASE" folder)}"
# 名前 | URL | 大きさ（バイト） | SHA-256 （model.json から読む）
FILES=("${(@f)$(python3 "$L2/manager/modelinfo.py" "$BASE" files)}")
MODE="${1:-}"
size_of() { stat -f %z "$1" 2>/dev/null || echo 0; }

echo "━━ $NAME（置き場所: $DIR） ━━"
NEED=0
for row in $FILES; do
  parts=("${(@s:|:)row}")
  have=$(size_of "$DIR/${parts[1]}")
  [ "$have" -lt "${parts[3]}" ] && NEED=$(( NEED + parts[3] - have ))
done

if [ "$MODE" != "--check" ] && [ $NEED -gt 0 ]; then
  mkdir -p "$DIR"
  FREE=$(( $(df -k "$DIR" | awk 'NR==2 {print $4}') * 1024 ))
  printf "これから落とす量: %.1fGiB（空き: %.1fGiB）\n" $(( NEED / 1073741824.0 )) $(( FREE / 1073741824.0 ))
  [ $FREE -gt $(( NEED + 2147483648 )) ] || { echo "✖ ディスクの空きが足りません" >&2; exit 1; }
  if [ "$MODE" != "--yes" ]; then
    printf "%s から落としますか？ [y/N] " "$SOURCE"; read -r a
    [[ "$a" == [yY]* ]] || { echo "やめました"; exit 1; }
  fi
  for row in $FILES; do
    parts=("${(@s:|:)row}")
    [ "$(size_of "$DIR/${parts[1]}")" -ge "${parts[3]}" ] && continue
    echo "→ ${parts[1]}"
    curl -L --fail -C - --retry 5 --retry-delay 5 -o "$DIR/${parts[1]}" "${parts[2]}" || { echo "✖ 落とせませんでした。もう一度実行すると、続きから落とします" >&2; exit 1; }
  done
fi

echo "→ 中身を確かめます（SHA-256。数分かかります）"
BAD=0
for row in $FILES; do
  parts=("${(@s:|:)row}")
  f="$DIR/${parts[1]}"
  if [ ! -f "$f" ]; then echo "✖ ありません: ${parts[1]}"; BAD=1; continue; fi
  if [ "$(size_of "$f")" != "${parts[3]}" ]; then echo "✖ 大きさが違います: ${parts[1]}（$(size_of "$f") バイト。正しくは ${parts[3]}）"; BAD=1; continue; fi
  got=$(shasum -a 256 "$f" | awk '{print $1}')
  if [ "$got" = "${parts[4]}" ]; then echo "✔ ${parts[1]}"; else echo "✖ SHA-256 が違います: ${parts[1]}（$got）。このファイルは使わず、消して落とし直してください"; BAD=1; fi
done
[ $BAD = 0 ] || exit 1
echo
echo "モデルを置けました。次は、管理ウィンドウを開きます:"
echo "  zsh \"$BASE/LocalLLMManager.command\""
