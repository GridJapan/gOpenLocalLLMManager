#!/bin/zsh
# 入れ直しの準備: 「どちらを入れたか」の記録と設定を消す。そのあとで、入れたいほう（L2 か L2U）のフォルダで setup.command を実行する。
#   zsh uninstall.command            … 聞いてから消す。モデルのファイル（約 34GiB）を消すかも聞く
#   zsh uninstall.command --yes      … 聞かずに、記録と設定だけ消す（モデルのファイルは残す）
#   zsh uninstall.command --yes --delete-model   … モデルのファイルも消す
# llama.cpp（L2/_work/llama.cpp）は残す（L2 と L2U で同じものを使うので、作り直さなくて済む）。
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
L2="${0:A:h}"; WORK="${L2_WORK:-$L2/_work}"
YES=0; DELETE=0
for a in "$@"; do [ "$a" = "--yes" ] && YES=1; [ "$a" = "--delete-model" ] && DELETE=1; done
INFO=$(python3 - "$WORK/installed.json" <<'PY'
import json, sys
try:
    d = json.load(open(sys.argv[1])); print(d.get("dir", "") + "|" + d.get("name", ""))
except Exception:
    print("|")
PY
)
DIR_NAME="${INFO%%|*}"; NAME="${INFO#*|}"
[ -n "$DIR_NAME" ] || { echo "何も入れていません（記録がありません）。入れたいほうのフォルダで setup.command を実行してください"; exit 0; }
echo "━━ 入れ直しの準備（いま入れてあるもの: $DIR_NAME・$NAME） ━━"
if [ $YES = 0 ]; then
  printf "記録と設定を消します。よいですか？ [y/N] "; read -r a; [[ "$a" == [yY]* ]] || { echo "やめました"; exit 1; }
fi
# 動いていれば止める（管理ウィンドウとモデル）
L2_HOME="$L2/../$DIR_NAME" zsh "$L2/l2ctl.command" quit >/dev/null 2>&1 && sleep 4
MODEL_DIR="$HOME/models/$(python3 "$L2/manager/modelinfo.py" "$L2/../$DIR_NAME" folder)"
rm -f "$WORK/installed.json" "$WORK/settings.json"
rm -rf "$WORK/run" "$WORK/ローカルLLM管理ウィンドウ.app"
echo "✔ 記録と設定を消しました"
if [ $YES = 0 ] && [ -d "$MODEL_DIR" ]; then
  printf "モデルのファイルも消しますか？（%s・約 34GiB。残しておけば、同じものを入れ直すときに落とし直さなくて済みます） [y/N] " "$MODEL_DIR"; read -r a
  [[ "$a" == [yY]* ]] && DELETE=1
fi
if [ $DELETE = 1 ] && [ -d "$MODEL_DIR" ]; then rm -rf "$MODEL_DIR" && echo "✔ モデルのファイルを消しました: $MODEL_DIR"; fi
echo
echo "次は、入れたいほうのフォルダ（L2 か L2U）で実行します:"
echo "  zsh setup.command"
