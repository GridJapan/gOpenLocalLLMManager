# L2：Qwen4 専用のローカルLLM管理ウィンドウ

Mac で Qwen4-35B-A3B（unsloth の UD-Q4_K_XL。画像も読める）を動かすための、小さな管理ウィンドウです。Uncensored 版は [L2U](../L2U/README.md) です。**入れられるのは L2 か L2U のどちらか 1 つ**で、入れるときに決めます（[比べる表](../README.md#最初にどちらを入れるかを決める)）。モデルの起動・停止と、状態（メモリ・CPU・読む速さ・書く速さ）を見ることだけを行います。チャットの画面は付いていません。OpenCode など、OpenAI 互換 API につなげるアプリから使います。

<img src="docs/manager-window.png" width="380" alt="管理ウィンドウ">

OpenCode（左）から 10 個の質問を続けて送ったところです（右が管理ウィンドウ）。答えは 1 つ 0.4〜1.4 秒で返りました（最後の俳句だけ 約 3.4 秒）。動画は [docs/demo-opencode-10qa.mp4](docs/demo-opencode-10qa.mp4)（62 秒・等速）。

![OpenCode と管理ウィンドウ](docs/demo-opencode.png)

- 確かめた PC: MacBook Pro M2 Max・メモリ 96GB・macOS 27.2（2026-12-04）。ほかの Mac では確かめていません
- 速さ（上の Mac）: 書く 約 42〜50 トークン/秒、読む 約 700 トークン/秒。寝ている状態から最初の文字まで 約 2 秒
- メモリ: コンテキスト 256K で 約 28〜31GB。1M（1,048,576）にしても 約 38GB

## 要るもの

| 要るもの | 説明 |
|---|---|
| Apple シリコンの Mac | M1 以降。Intel の Mac では動きません |
| メモリ 48GB 以上を勧めます | モデルが 約 29GB を使います。確かめたのは 96GB の Mac だけです。36GB 以下では足りない見込みです |
| ディスクの空き 約 40GB | モデルが 約 34.6GiB、llama.cpp が 約 1GB |
| コマンドライン・デベロッパツール | 無ければ、ターミナルで `xcode-select --install` |
| cmake | 無ければ、[Homebrew](https://brew.sh) を入れて `brew install cmake`（`setup.command` が聞いてから入れます） |

Python は、Mac に入っている `python3`（3.9 以上）をそのまま使います。ほかに入れる Python の部品はありません。

## 入れ方（AI に頼む）

Claude Code・Codex・OpenCode などの AI が使えるなら、次のように頼むだけで、下の手順を AI が 1 段ずつ実行して確かめます（AI 向けの手順は、リポジトリの [AGENTS.md](../AGENTS.md) にあります）。

```text
https://github.com/GridJapan/gOpenLocalLLMManager を clone して、AGENTS.md のとおりに L2 を入れて。Qwen4 が動くところまで確かめて
```

モデル（約 34.6GiB）を落とす前と、Homebrew で cmake を入れる前に、AI が「よいですか」と聞きます。

## 入れ方（自分で）

ターミナルを開きます（Finder の「アプリケーション」→「ユーティリティ」→「ターミナル」）。下のコマンドを、上から順に 1 行ずつ貼り付けて、return キーを押します。前のコマンドが終わってから、次を実行します。

かかる時間の目安: 準備（手順 2）が 1〜5 分、モデルのダウンロード（手順 3）は回線しだいで 30 分〜数時間、最初の起動が 1 分ほどです。

1. リポジトリを手元に置く

   ```bash
   git clone https://github.com/GridJapan/gOpenLocalLLMManager.git
   ```

   ```bash
   cd gOpenLocalLLMManager/L2
   ```

2. 準備する（Mac を確かめ、モデルを動かすプログラム llama.cpp を `_work/` に作る。数分かかる）

   ```bash
   zsh setup.command
   ```

   確かめ方: 最後に「準備ができました」と出る。途中の行に `✔ llama-server: version: … commit 59b716523` が出る

3. モデルを落とす（Hugging Face の [unsloth/Qwen4-35B-A3B-GGUF](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF) から 3 つ・約 34.6GiB。落としてよいかを聞かれるので `y`）

   ```bash
   zsh download-model.command
   ```

   確かめ方: 3 つのファイルに `✔` が付き、「モデルを置けました」と出る（SHA-256 を照らし合わせています）。途中で止まったら、同じコマンドをもう一度実行すると続きから落とします

4. 管理ウィンドウを開く（Finder で `LocalLLMManager.command` をダブルクリックしてもよい）

   ```bash
   zsh LocalLLMManager.command
   ```

   確かめ方: 「ローカルLLM管理ウィンドウ L2（Qwen4）」の窓が開く。黄色い枠（「まだ準備が終わっていません」）が出ていない

5. 窓の「起動」を押す。確かめ方: 丸が青（読み込み中）から緑になり、「読み込み済み（すぐ答えます）」・メモリ 約 28GB と出る（最初は、モデルをディスクから読むので 1 分ほどかかることがあります）

   ターミナルから押すこともできます（管理ウィンドウを開いたまま、別のターミナルで。メニューの「シェル」→「新規ウインドウ」で開き、`cd gOpenLocalLLMManager/L2` で同じフォルダに移ります）

   ```bash
   zsh l2ctl.command start
   ```

   ```bash
   zsh l2ctl.command wait
   ```

6. 文字と画像の依頼を 1 つずつ送って確かめる（別のターミナルで）

   ```bash
   zsh verify.command
   ```

   確かめ方: 「文字: 「2」」「画像: 「赤」」と出て、最後に「✔ 文字も画像も答えました」

## 使い方

| すること | 方法 |
|---|---|
| 動かす | 「起動」。モデルを読み込んで待ちます |
| 止める | 「停止」。メモリを返します |
| 終える | 窓を閉じるか「終了」。モデルも止まります。次に開くと、前に起動していたなら自動で起動します |
| つなぐ | API 接続先 `http://127.0.0.1:8240/v1`・モデル名 `qwen4`（OpenAI 互換）。「接続情報をコピー」で写せます |
| 設定（⚙） | コンテキストの長さ（32K〜1M）・寝るまでの分・ポート・別の PC から使うか |

使わないまま 5 分たつと、モデルは自分で寝て、メモリを 1GB 未満まで空けます（丸が橙）。依頼が来ると自分で起きます（約 2 秒）。寝ると、それまで読んだ会話の記憶（キャッシュ）は消えるので、起きたあとの最初の依頼は、会話を読み直すぶん遅くなります。

### まず 1 つ聞いてみる（アプリなしで）

ターミナルから、そのまま質問を送れます。

```bash
curl -s http://127.0.0.1:8240/v1/chat/completions -H 'Content-Type: application/json' -d '{"model":"qwen4","max_tokens":300,"messages":[{"role":"user","content":"日本でいちばん高い山は？"}]}'
```

答えは、返ってきた JSON の `content` に入っています（考えた内容は `reasoning_content`）。OpenAI 互換の API につなげるアプリなら、同じ接続先とモデル名で使えます。

### OpenCode から使う

[OpenCode](https://opencode.ai) は、AI にファイルの読み書きやコマンドの実行をさせられるアプリです（デスクトップ版とコマンド版があります）。入れ方は OpenCode のサイトを見てください。

[opencode/opencode.example.jsonc](opencode/opencode.example.jsonc) の `"l2qwen4"` を、`~/.config/opencode/opencode.jsonc` の `"provider"` に入れます。OpenCode を開き直すと、モデルの一覧に「Qwen4-35B-A3B UD-Q4_K_XL」が出ます。

**速さを落とさないための設定と使い方は、[opencode/README.md](opencode/README.md) にまとめてあります**（同じセッションで続ける・思考を Low に・作業中は寝かせない・使わない MCP を付けない、など。数字つき）。

### 同じネットワークの別の PC から使う

モデルは 1 台の Mac に置いたままにして、同じネットワーク（家や会社の Wi-Fi・LAN）にいる別の PC の OpenCode から使えます。モデルを動かす Mac には管理ウィンドウとモデルだけ、作業する PC には OpenCode だけ、という分け方です。

```text
OpenCode を使う PC ──（同じネットワーク・API キー）──▶ モデルを動かす Mac（管理ウィンドウ ＋ llama-server）
```

**モデルを動かす Mac ですること**

1. 別の PC から使える形にする（モデルが、API キーを確かめる形で起動し直します）。窓の設定（⚙）で「同じネットワークの別の PC から使う」にチェックを入れて「適用」でも同じです

   ```bash
   zsh l2ctl.command lan-on
   ```

2. 接続先と API キーを見る

   ```bash
   zsh l2ctl.command connection --show-key
   ```

   確かめ方: 「別の PC から: http://192.168.x.x:8240/v1」のような行と、「API キー: …」の行が出る。この 2 つを、OpenCode を使う PC に写します。**API キーは合言葉です。人に見せたり、チャットや Git に貼ったりしないでください**

**OpenCode を使う PC ですること**

3. API キーを、キーだけを 1 行書いたファイルにして置く（`<API キー>` を、手順 2 で出たキーに置き換えます）

   ```bash
   mkdir -p ~/.config/opencode/credentials && printf '%s\n' '<API キー>' > ~/.config/opencode/credentials/l2-api-key && chmod 600 ~/.config/opencode/credentials/l2-api-key
   ```

4. [opencode/opencode.remote.example.jsonc](opencode/opencode.remote.example.jsonc) の中身を `~/.config/opencode/opencode.jsonc` に書き、`<モデルを動かしている Mac のアドレス>` を、手順 2 で出たアドレス（`192.168.x.x`）に置き換える

5. つながるかを確かめる（`<アドレス>` を置き換えます）

   ```bash
   curl -s -H "Authorization: Bearer $(cat ~/.config/opencode/credentials/l2-api-key)" http://<アドレス>:8240/v1/models
   ```

   確かめ方: `"id":"qwen4"` を含む JSON が返る。そのあと OpenCode を開き直すと、モデルの一覧に出ます

**知っておくこと**

- API キーなし・違うキーの依頼は断られます（`401`）。確かめた結果は、キーなし 401・違うキー 401・正しいキー 200 でした（モデルを動かす Mac の LAN のアドレスあてに試しました。別の実機からの接続は、この版では試していません）
- 別の PC から使える形にしている間は、**モデルを動かす Mac の中からつなぐときも API キーが要ります**（`verify.command` と管理ウィンドウは、自分でキーを付けます）
- つながらないとき
  - モデルを動かす Mac のファイアウォール（「システム設定」→「ネットワーク」→「ファイアウォール」）が入っていると、最初に「llama-server への外からの接続を許可しますか」と聞かれます。許可します
  - モデルを動かす Mac が眠る（画面を閉じる・スリープする）と、届きません。使う間は起こしておきます
  - Mac のアドレス（`192.168.x.x`）は、ネットワークをつなぎ直すと変わることがあります。変わったら、手順 2 をもう一度実行して、OpenCode の設定を直します
  - 2 台が同じネットワークにいるかを確かめます（来客用の Wi-Fi などは、機器どうしの通信を止めていることがあります）
- 使えるのは同じネットワークの中だけです。**ルーターの設定で、このポートをインターネットに出さないでください**（API キーだけが守りで、通信は暗号化されていません）
- 一度に処理するのは 1 つです。2 人が同時に頼むと、2 人目は 1 人目が終わるまで待ちます
- この Mac の中からだけ使える形に戻すには

  ```bash
  zsh l2ctl.command lan-off
  ```

### コンテキストの長さを変える（1M にする）

既定は 256K（262,144 トークン）です。32K・64K・128K・256K・512K・1M（1,048,576）から選べます。変えると、モデルを起動し直します（読んだ会話の記憶は消えます）。

1. 管理ウィンドウで変える: 設定（⚙）→「コンテキスト」で選ぶ →「適用」。ターミナルからなら

   ```bash
   zsh l2ctl.command context 1048576
   ```

   ```bash
   zsh l2ctl.command wait
   ```

2. 確かめる

   ```bash
   zsh l2ctl.command status
   ```

   確かめ方: 行の中に「コンテキスト 1,048,576」と出て、状態が `loaded`

3. **OpenCode の設定も同じ値にする。** `~/.config/opencode/opencode.jsonc` の、このモデルの `"limit"` を `{ "context": 1048576, "output": 16384 }` にして、OpenCode を開き直します（違う値のままだと、OpenCode が 256K のつもりで早めに会話を縮めます）

256K に戻すときは、同じ手順で `262144` にします。

**増やすと重くなる点は 2 つです。**

| | 256K（既定） | 1M | 違い |
|---|---|---|---|
| メモリ（L2 の Qwen4） | 約 28〜31GB | 約 38GB | 約 9GB 多い |
| メモリ（L2U） | 約 25GB | 約 35GB | 約 10GB 多い |
| 短い依頼の書く速さ（L2U） | 59.4〜59.9 トークン/秒 | 58.9〜59.1 トークン/秒 | ほぼ同じ |

- **メモリ**: 起動しただけで、上の分が増えます（M2 Max 96GB で実測）
- **速さ**: 上限を 1M にしただけでは、遅くなりません。遅くなるのは、**実際に長い入力を読ませたとき**です。読む速さは約 700 トークン/秒なので、長いほど待ちます（下の表）。書く速さも、会話が長いほど落ちます

| 読ませた長さ（L2 の Qwen4・1M） | 読むのにかかった時間 | そのあとの書く速さ |
|---|---|---|
| 約 3 万トークン | 43 秒 | 47.7 トークン/秒 |
| 約 40 万トークン | 680 秒（約 11 分） | 30.6 トークン/秒 |

- 1M では、約 40 万トークンの文書の 3 か所に埋めた合言葉を全部答えました。ただし読むのに 約 11 分かかりました（1M 全部は 30 分前後の見込みで、試していません）。ふだんは 256K を勧めます
- 512K と、32K〜128K のメモリは測っていません。L2U では、1M で起動してメモリと短い依頼の速さを測りましたが、長い文書を読ませる試しはしていません
- メモリが足りないと、起動に失敗します（丸が赤になり、下にログが出ます）。そのときは、同じ手順で小さい値に戻します

## 仕組み

```text
OpenCode など ───────────▶ llama-server（:8240。Qwen4 を読んでいる）
管理ウィンドウ ┄ 見るだけ ┄▶ /health・/props・/metrics と、プロセスのメモリ・CPU
```

- 管理ウィンドウは、依頼（チャット）の通り道に入りません。アプリは llama-server に直接つなぎます。なので、管理ウィンドウを通すことで遅くなることがありません
- 管理ウィンドウが 1 秒ごとに見ているのは、llama-server の `/health`・`/metrics`（寝ているかを見る `/props` は、答えている最中は見ません）と、プロセスのメモリ・CPU です
- 見ることで遅くならないかを測りました（M2 Max 96GB・同じサーバーで、監視あり／管理ウィンドウを一時停止、を交互に）。ほかの負荷が無かった回では、書く速さは 監視あり 52.1〜53.0・監視なし 51.9〜52.7 トークン/秒、読む速さは どちらも 約 750〜759 トークン/秒で、差は測定のばらつきの中でした
- 寝る・起きる・API キーの確認は、llama-server 自身の機能（`--sleep-idle-seconds`・`--api-key-file`）を使っています
- 管理サーバー（`manager/manager.py`）は Python の標準ライブラリだけ。`127.0.0.1` でだけ待ち受け、画面からの操作には毎回の合言葉（トークン）を求めます
- 専用の窓（`manager/window.swift`）は、管理サーバーの画面を 1 枚の窓に出すだけの小さなアプリです。作れない Mac では、ブラウザーで開きます

| ファイル | 役目 |
|---|---|
| `setup.command` | Mac を確かめ、llama.cpp を `_work/llama.cpp` に作る |
| `download-model.command` | モデルを落とし、SHA-256 を確かめる（`--check` で確かめるだけ） |
| `LocalLLMManager.command` | 管理サーバーと窓を開く |
| `verify.command` | 文字と画像の依頼を送って確かめる |
| `uninstall.command` | 入れ直しの準備（「どちらを入れたか」の記録と設定を消す。L2U に入れ替えるとき・入れ直すとき） |
| `l2ctl.command` | 管理ウィンドウのボタン（起動・停止・再起動・終了）を、ターミナルや AI から押す。`status` で状態、`context <長さ>` でコンテキストの長さ、`lan-on`／`lan-off` で別の PC から使う・やめる、`connection` で接続先を見る |
| `model.json` | 動かすモデルの定義（名前・ファイルの URL・大きさ・SHA-256・ポート）。L2U は `../L2U/model.json` |
| `manager/` | 管理サーバー・画面・専用の窓 |
| `opencode/` | OpenCode の設定の例（同じ Mac から・別の PC から）と、遅くしないための設定 |
| `tests/` | 管理サーバーの試験（モデル無しで動く。`python3 -m unittest discover -s tests`） |
| `_work/` | この Mac で作るもの（llama.cpp・設定・ログ・API キー）。L2U と共用。Git には入りません |

モデルは `~/models/Qwen4-35B-A3B-UD-Q4_K_XL/` に置きます。別の場所に置くときは、環境変数 `L2_MODEL_DIR` にその場所を入れて、`download-model.command` と `LocalLLMManager.command` を実行します。

## うまくいかないとき

| 出ること | すること |
|---|---|
| 「ポート 8240 は別のプロセスが使っています」 | 設定（⚙）で API のポートを変える（OpenCode の設定も同じ値に） |
| 丸が赤・下に「llama-server が止まりました」 | 下に出るログの終わりを読む。メモリが足りないときは、ほかのアプリを閉じるか、設定でコンテキストを小さくする |
| 黄色い枠が出る | 枠に書いてあるコマンド（`zsh setup.command`・`zsh download-model.command`）を実行する |
| `SHA-256 が違います` | そのファイルは使わない。消して、`download-model.command` で落とし直す |
| `.command` をダブルクリックすると「開発元を確認できない」と出る | ターミナルで `zsh ファイル名.command` と実行する（ZIP で落としたときに出ます。`git clone` なら出ません） |
| `xcode-select: error` や「git がありません」 | ターミナルで `xcode-select --install` を実行し、出てきた窓で「インストール」を押す。終わってから、もう一度 `zsh setup.command` |
| ダウンロードが遅い・止まる | 止めてよい（control キーを押しながら C）。同じコマンドで続きから再開します |
| 窓が開かず、ブラウザーで開く | そのまま使えます。止めるときは、画面の「終了」を押す |
| brew の llama.cpp で動かしたい | 動きません。Qwen4 は、2026-12-03 に公式の llama.cpp に入った対応（[#33626](https://github.com/ggml-org/llama.cpp/pull/33626)）が要ります。`setup.command` は、確かめた版（59b716523）を作ります |

## L2U（Uncensored 版）に入れ替える

1. 入れ直しの準備をする（管理ウィンドウとモデルを止め、「L2 を入れた」という記録と設定を消します。モデルのファイルを消すかは聞かれます。llama.cpp は残ります）

   ```bash
   zsh uninstall.command
   ```

2. [L2U の README](../L2U/README.md) の「入れ方」を、手順 2 から実行する

## 片付け方

1. 窓の「終了」を押す
2. `gOpenLocalLLMManager` のフォルダを消す（llama.cpp・設定・ログも一緒に消えます）
3. モデルを消す: `~/models/Qwen4-35B-A3B-UD-Q4_K_XL/`（約 34.6GiB）

## ライセンスと配布元

- このリポジトリのコード: MIT
- モデル: [Qwen/Qwen4-35B-A3B](https://huggingface.co/Qwen/Qwen4-35B-A3B)（Apache-2.0）を unsloth が量子化した [unsloth/Qwen4-35B-A3B-GGUF](https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF)。このリポジトリには入っていません。使う前に、配布元のページで条件を確かめてください
- llama.cpp: [ggml-org/llama.cpp](https://github.com/ggml-org/llama.cpp)（MIT）。このリポジトリには入っていません
