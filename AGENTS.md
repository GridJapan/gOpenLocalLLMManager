# このリポジトリで作業する AI へ

利用者に「入れて」「セットアップして」「Qwen4 を動かして」と頼まれたら、下の手順を上から 1 段ずつ実行し、各段の「確かめ方」が通ってから次へ進む。利用者への説明は日本語で行う。人向けの説明は [L2/README.md](L2/README.md)。

## 手順（L2: Qwen4-35B-A3B 専用の管理ウィンドウ）

コマンドは、どれも `L2/` フォルダで実行する。

| 段 | 実行すること | 確かめ方（こうなれば次へ） |
|---|---|---|
| 0 | `uname -s` と `uname -m` | `Darwin` と `arm64`。違えば「Apple シリコンの Mac でしか動かない」と伝えて止める |
| 1 | `zsh setup.command --yes`（1〜5 分。llama.cpp を `L2/_work/llama.cpp` に作る） | 最後に「準備ができました」。途中に `✔ llama-server: version: … commit 59b716523` |
| 2 | `zsh download-model.command --check`（置いてあるかを見る） | 3 つとも `✔` なら段 4 へ。`✖ ありません` なら段 3 |
| 3 | **利用者に聞く**（「Hugging Face から約 34.6GiB を落とします。よいですか」）。よければ `zsh download-model.command --yes`（長い。裏で実行し、終わりを待つ） | 3 つのファイルに `✔`、最後に「モデルを置けました」 |
| 4 | 管理ウィンドウを開く: `nohup zsh LocalLLMManager.command >/dev/null 2>&1 &`（窓が開いている間、このコマンドは終わらない。裏で実行する） | `zsh l2ctl.command status` が `stopped … 準備 OK`（か `loading`・`loaded`） |
| 5 | `zsh l2ctl.command start`、続けて `zsh l2ctl.command wait`（最初は 1 分ほど） | `✔ 読み込み済み（メモリ 約 28GB）` |
| 6 | `zsh verify.command` | 「文字: 「2」」「画像: 「赤」」「✔ 文字も画像も答えました」 |
| 7 | 利用者に伝える: API 接続先 `http://127.0.0.1:8240/v1`・モデル名 `qwen4`。OpenCode を使うなら `L2/opencode/opencode.example.jsonc` の `"l2qwen4"` を `~/.config/opencode/opencode.jsonc` の `"provider"` に足す（もう設定がある人のファイルは、上書きせず、足すだけにする）。`"compaction"` も設定例のとおりに入れ（もう書いてあれば変えない）、[L2/opencode/README.md](L2/opencode/README.md) の「使い方で効くこと」を利用者に伝える | 利用者が OpenCode を開き直し、モデルの一覧に「Qwen4-35B-A3B UD-Q4_K_XL」が出る |

## L2 と L2U は、どちらか 1 つ

入れられるのは L2（Qwen4）か L2U（Qwen4 Uncensored 版）のどちらか 1 つ。**どちらを入れるかは、入れる前に利用者が決める。** 利用者が言っていなければ L2 を入れる（頼まれていないのに L2U を入れない）。比べる表は [README.md](README.md)。

- L2U を頼まれたら、入れる前に [L2U/README.md](L2U/README.md) の「使う前に読んでください」を利用者に伝える（第三者の配布であること・確かめたことと確かめていないこと・使い方の責任）
- L2U の手順は上の表と同じで、**コマンドを `L2U/` フォルダで実行する**。段 3 で落とすのは 2 つ・約 34.4GiB。段 5 の確かめ方は「メモリ 約 25GB」。接続先は `http://127.0.0.1:8250/v1`・モデル名 `qwen4unc`・OpenCode は `L2U/opencode/opencode.example.jsonc` の `"l2uqwen4"`
- どちらを入れたかは、段 1 の `setup.command` が `L2/_work/installed.json` に記録する（段 1 の出力に `✔ この Mac に入れるモデル: …（L2 か L2U）`）。もう片方のフォルダのコマンドは「もう L2（L2U）を入れてあります」と出て終わりの値 1 で止まる。**その記録を手で書き換えたり消したりして通さない**
- 入れ替えを頼まれたら、利用者に確かめてから `zsh uninstall.command --yes`（記録と設定を消す。モデルのファイルは残る。消すなら利用者に聞いてから `--delete-model`）を実行し、入れたいほうのフォルダで段 1 からやり直す

## コンテキストを変えたい（1M にしたい）と頼まれたら

既定は 256K（262,144）。[L2/README.md](L2/README.md) の「コンテキストの長さを変える（1M にする）」のとおりに行う。

- `zsh l2ctl.command context <長さ>`（選べるのは 32768・65536・131072・262144・524288・1048576）→ `zsh l2ctl.command wait` → `zsh l2ctl.command status` で「コンテキスト」の値を確かめる
- 利用者の OpenCode の設定の `limit.context` も同じ値にする（書き換える前に利用者に確かめる）
- 変えるとモデルを起動し直すので、利用者が使っている最中に行わない。1M はメモリが約 38GB 要り、長い入力は読むのに時間がかかることを先に伝える
- 起動に失敗したら（`status` が `stopped` でログが出る）、元の値に戻す

## 別の PC の OpenCode から使いたいと頼まれたら

[L2/README.md](L2/README.md) の「同じネットワークの別の PC から使う」のとおりに行う。モデルを動かす Mac と、OpenCode を使う PC の、どちらで作業しているかを最初に確かめる。

- モデルを動かす Mac: `zsh l2ctl.command lan-on` → `zsh l2ctl.command wait` → `zsh l2ctl.command connection`（アドレスとキーのファイルの場所が出る）。**`--show-key` は AI が実行しない。** 利用者に自分で実行してもらい、キーをチャットに貼らないように伝える
- OpenCode を使う PC: キーのファイル（`~/.config/opencode/credentials/l2-api-key`）は、利用者に作ってもらう（AI はキーを受け取らない）。設定ファイルは `opencode.remote.example.jsonc` を元に、アドレスを置き換えて足す。確かめは、README の手順 5 の `curl`
- インターネットに出す設定（ルーターのポート開放など）は行わない。頼まれても、暗号化されていないことと、キーだけが守りであることを伝えて止める

## 決まり

- **聞いてから行うこと**: モデル（約 34.6GiB）を落とす・Homebrew で cmake を入れる（`setup.command --yes` は cmake が無いと聞かずに `brew install cmake` を行うので、先に `command -v cmake` を見て、無ければ利用者に聞く）・利用者の OpenCode の設定ファイルを書き換える
- **止まったとき**
  - `setup.command` が「コマンドライン・デベロッパツールがありません」→ 利用者に、ターミナルで `xcode-select --install` を実行してもらう（窓が出るので、AI には押せない）
  - `l2ctl.command start` が「ポート 8240 は別のプロセスが使っています」→ `lsof -nP -iTCP:8240 -sTCP:LISTEN` で何が使っているかを利用者に見せる。勝手に止めない。空いているポートに変えるなら、`L2/_work/settings.json` の `apiPort` を書き換えて（無ければ `{"apiPort": 8260}` で作る）、管理ウィンドウを開き直す
  - 状態が `stopped` に戻り、`l2ctl.command status` にログの終わりが出る → その文を利用者に見せる。メモリ不足（`out of memory`・`Insufficient Memory`）なら、ほかのアプリを閉じてもらう
  - `SHA-256 が違います` → そのファイルは使わない。利用者に伝え、消して落とし直すかを聞く
- メモリが 48GB より少ない Mac では、動かない見込みであることを最初に伝える（`sysctl -n hw.memsize`）。確かめてあるのは 96GB の Mac だけ
- API キー（`L2/_work/run/api-key`）を、チャット・Git・ログに書かない
- `L2/_work/` は、その Mac で作るもの。Git に入れない
- 管理ウィンドウの窓を閉じる・`zsh l2ctl.command quit` で、モデルも止まる。利用者が使っている最中に止めない
- コードを直したら、`L2/` で `python3 -m unittest discover -s tests` を通す

## 片付け方を頼まれたら

1. `zsh l2ctl.command quit`
2. 利用者に聞いてから、リポジトリのフォルダと、モデル `~/models/Qwen4-35B-A3B-UD-Q4_K_XL/`（約 34.6GiB）を消す
