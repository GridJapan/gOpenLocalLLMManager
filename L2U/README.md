# L2U：Qwen4 Uncensored 版

[L2](../L2/README.md) と同じローカルLLM管理ウィンドウの、Qwen4-35B-A3B Uncensored 版（拒否する振る舞いを減らした版）です。

**入れられるのは L2 か L2U のどちらか 1 つ**で、入れるときに決めます（[比べる表](../README.md#最初にどちらを入れるかを決める)）。このフォルダの `setup.command` を実行すると、この Mac は「L2U を入れた」ことになり、管理ウィンドウは Uncensored 版だけを動かします（窓に赤い「Uncensored」の印が出ます）。L2 を入れてある Mac では、先に入れ直しの準備（`zsh uninstall.command`）が要ります。

<img src="docs/manager-window-l2u.png" width="380" alt="管理ウィンドウで Uncensored 版を選んだところ">

- 確かめた PC: MacBook Pro M2 Max・メモリ 96GB・macOS 27.2（2026-12-04）。ほかの Mac では確かめていません
- 速さ（上の Mac）: 書く 約 59〜62 トークン/秒、読む 約 715 トークン/秒
- メモリ: コンテキスト 256K（既定）で 約 25GB。1M にすると 約 35GB

## 使う前に読んでください

- **配布元は第三者です。** 重みは Hugging Face の [kitaniai/Qwen4-35B-A3B-Uncensored-GGUF](https://huggingface.co/kitaniai/Qwen4-35B-A3B-Uncensored-GGUF)（Qwen4-35B-A3B の拒否を Heretic 2.1.0 で減らしたもの）。2026-12-04 にできたばかりの、Hugging Face の認証を受けていないアカウントです。`download-model.command` は、私たちが確かめたファイルと同じ中身か（SHA-256）を照らし合わせます。合わなければ使いません
- **私たちが確かめたこと**: 落とした GGUF の SHA-256 が Hugging Face の表示と同じ・最後のテンソルの後ろに余分なデータが無い・チャットテンプレートに危ない命令が無い（L2 の unsloth 版とは、過去の答えの `<think>` の付け方が 8 行違うだけ）・文字と画像の依頼に答える
- **確かめていないこと**: 拒否がどれだけ減ったか・ツールの呼び出し・長いコンテキスト
- **Uncensored 版は、ふつうの版なら断る依頼にも答えることがあります。** 出てきた答えをどう使うかは、使う人の責任です。法律と、モデルのライセンス（元の Qwen4-35B-A3B は Apache-2.0。配布元のページで確かめてください）を守って使ってください。迷ったら、L2（ふつうの版）を使ってください
- 画像用のファイル（mmproj）は、配布元に無いので、L2 と同じ unsloth 版のものを使います（配布元は画像を確かめていませんが、上の Mac では読めました）

## 入れ方

L2 と同じ手順です。コマンドを **`L2U` フォルダで**実行します（中身は L2 のスクリプトで、落とすモデルだけが違います）。

1. リポジトリを手元に置く

   ```bash
   git clone https://github.com/GridJapan/gOpenLocalLLMManager.git
   ```

   ```bash
   cd gOpenLocalLLMManager/L2U
   ```

2. 準備する（Mac を確かめ、llama.cpp を作り、「L2U を入れる」と記録する。1〜5 分）

   ```bash
   zsh setup.command
   ```

   確かめ方: `✔ この Mac に入れるモデル: Qwen4-35B-A3B Uncensored Q4_K_M（L2U）` と出て、最後に「準備ができました」。「もう L2 を入れてあります」と出たら、`zsh uninstall.command` を実行してから、もう一度

3. モデルを落とす（2 つ・約 34.4GiB。Uncensored 版の本体 33.6GiB ＋ 画像用 0.84GiB）

   ```bash
   zsh download-model.command
   ```

   確かめ方: 2 つのファイルに `✔` が付き、「モデルを置けました」と出る

4. 管理ウィンドウを開く

   ```bash
   zsh LocalLLMManager.command
   ```

   確かめ方: 窓の題が「ローカルLLM管理ウィンドウ L2U（Qwen4 Uncensored）」で、モデルの名前の横に赤い「Uncensored」の印が出ている

5. 窓の「起動」を押す（ターミナルからなら `zsh l2ctl.command start` と `zsh l2ctl.command wait`）。確かめ方: 「読み込み済み（すぐ答えます）」・メモリ 約 25GB

6. 確かめる

   ```bash
   zsh verify.command
   ```

   確かめ方: 「文字: 「2」」「画像: 「赤」」「✔ 文字も画像も答えました」

## 使い方

| 項目 | 値 |
|---|---|
| API 接続先 | `http://127.0.0.1:8250/v1`（L2 の Qwen4 は `:8240`。別のポートです） |
| モデル名 | `qwen4unc` |
| OpenCode | [opencode/opencode.example.jsonc](opencode/opencode.example.jsonc) の `"l2uqwen4"` を `~/.config/opencode/opencode.jsonc` の `"provider"` に足す |
| コンテキストを変える（既定は 256K） | [L2 の README の「コンテキストの長さを変える（1M にする）」](../L2/README.md#コンテキストの長さを変える1m-にする)と同じ手順を、`L2U` フォルダで（`zsh l2ctl.command context 1048576`）。L2U は 1M で 約 35GB（256K より 約 10GB 多い）。短い依頼の速さは変わりませんでした。長い文書を読ませる試しはしていません |
| 別の PC の OpenCode から使う | [L2 の README の「同じネットワークの別の PC から使う」](../L2/README.md#同じネットワークの別の-pc-から使う)と同じ手順を、`L2U` フォルダで。ポートは `8250`、設定例は [opencode/opencode.remote.example.jsonc](opencode/opencode.remote.example.jsonc) |
| OpenCode で遅くしない設定 | [../L2/opencode/README.md](../L2/opencode/README.md)（L2 と同じ。接続先だけ `:8250`） |
| L2（ふつうの版）に入れ替える | `zsh uninstall.command` のあとで、`L2` フォルダで `zsh setup.command` から |

設定（⚙）・寝る／起きる・別の PC から使う方法・うまくいかないときは、[L2 の README](../L2/README.md) と同じです。

モデルは `~/models/Qwen4-35B-A3B-Uncensored-kitani-Q4_K_M/` に置きます。片付けるときは、このフォルダを消します（約 34.4GiB）。
