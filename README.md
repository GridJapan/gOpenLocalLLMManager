# gOpenLocalLLMManager

Mac でローカル LLM を動かすための「ローカルLLM管理ウィンドウ」を、そのまま使える形で公開するリポジトリです。ブログの記事ごとにフォルダを分けています。

| フォルダ | 中身 |
|---|---|
| [L2](L2/README.md) | Qwen4-35B-A3B 専用の管理ウィンドウ。モデルを落とす方法・入れ方・OpenCode からの使い方まで |
| [L2U](L2U/README.md) | 同じ管理ウィンドウの、Qwen4 Uncensored 版（第三者の配布。使う前の注意つき） |
| [WindowsRemoteQwen4](WindowsRemoteQwen4/README.md) | 別の PC から AWS 経由で、Windows PC の Qwen4 を使う仕組みの説明と図（コードは入っていない） |

## 最初に、どちらを入れるかを決める

<img src="L2/docs/icons.png" width="256" alt="アイコン。左が L2（茶色の猫）、右が L2U（黒っぽい猫・赤い目）">

アイコンは、左が L2、右が L2U です。入れたほうのアイコンが、アプリ（`LocalLLMManager-L2`／`LocalLLMManager-L2U`）と Dock に出ます。

入れられるのは、**L2 か L2U のどちらか 1 つ**です。入れるときに決め、あとから変えるには入れ直します。

| | [L2](L2/README.md) | [L2U](L2U/README.md) |
|---|---|---|
| モデル | Qwen4-35B-A3B（unsloth の UD-Q4_K_XL） | Qwen4-35B-A3B の Uncensored 版（kitaniai の Q4_K_M） |
| 向いている人 | ふつうはこちら | ふつうの版が断る依頼にも答えるモデルが要る人。第三者の配布で、[使う前の注意](L2U/README.md#使う前に読んでください)があります |
| 落とす量 | 約 34.6GiB | 約 34.4GiB |
| コンテキスト | 既定は 256K。設定で 1M まで（[変え方と、重くなる点](L2/README.md#コンテキストの長さを変える1m-にする)） | 同じ |
| メモリ（256K） | 約 28〜31GB | 約 25GB |
| メモリ（1M） | 約 38GB | 約 35GB |
| 接続先・モデル名 | `http://127.0.0.1:8240/v1`・`qwen4` | `http://127.0.0.1:8250/v1`・`qwen4unc` |

- どちらを入れたかは、最初に実行した `setup.command`（`L2/` のものか `L2U/` のものか）で決まります
- 入れたあとは、もう片方のコマンドは「もう L2（または L2U）を入れてあります」と出て止まります。2 つが同時に動くことはありません
- 入れ替えるには、`zsh uninstall.command`（入れ直しの準備）のあとで、入れたいほうの `setup.command` を実行します

## いちばん短い入れ方

AI（Claude Code・Codex・OpenCode など）に、こう頼みます。

```text
https://github.com/GridJapan/gOpenLocalLLMManager を clone して、AGENTS.md のとおりに L2 を入れて。Qwen4 が動くところまで確かめて
```

Uncensored 版にするなら、「L2 を入れて」を「L2U を入れて」に変えます。

自分で入れるときは、[L2 の README](L2/README.md)（Uncensored 版は [L2U の README](L2U/README.md)）の「入れ方」を、上から順に実行します（コマンドは 5 つ）。

## 仕組み

管理ウィンドウは、モデルの起動・停止と、状態を見ることだけを行います。チャットのアプリ（OpenCode など）とは分けてあり、依頼の通り道にも入りません。

- Mac（Apple シリコン）専用です
- 確かめたのは、作者の Mac（M2 Max・96GB）だけです。ほかの Mac での結果を、Issue で教えてもらえると助かります
- コードは MIT ライセンスです。モデルと llama.cpp は、このリポジトリに入っていません（それぞれの配布元から落とします）
