# このリポジトリで作業する AI へ

利用者に「入れて」「セットアップして」と頼まれたら、[L2/README.md](L2/README.md) の「入れ方」を、上から 1 段ずつ実行し、各段の「確かめ方」を確かめてから次へ進む。説明は日本語で行う。

- 最初に Mac かどうかを確かめる（`uname -s` が `Darwin`、`uname -m` が `arm64`）。違えば、動かないことを伝えて止める
- `setup.command` と `download-model.command` は、AI が実行するときは `--yes` を付ける。**ただし、モデル（約 34.6GiB）を落とす前と、Homebrew で cmake を入れる前に、利用者に聞く**
- 管理ウィンドウの「起動」は、利用者に押してもらう。AI が代わりに行うときは、管理サーバーの API（画面を開いた `http://127.0.0.1:49300/` に埋めてあるトークンを `X-L2-Token` に付けて `POST /api/start`）を使う
- API キー（`L2/_work/run/api-key`）を、チャット・Git・ログに書かない
- `L2/_work/` は、その Mac で作るもの。Git に入れない
- 直したら `python3 -m unittest discover -s tests`（`L2/` で）を通す
