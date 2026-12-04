# gOpenLocalLLMManager

Mac でローカル LLM を動かすための「ローカルLLM管理ウィンドウ」を、そのまま使える形で公開するリポジトリです。ブログの記事ごとにフォルダを分けています。

| フォルダ | 中身 |
|---|---|
| [L2](L2/README.md) | Qwen4-35B-A3B 専用の管理ウィンドウ。モデルを落とす方法・入れ方・OpenCode からの使い方まで |
| [L2U](L2U/README.md) | 同じ管理ウィンドウで動かす、Qwen4 の Uncensored 版（第三者の配布。使う前の注意つき）。窓の中で L2 か L2U のどちらかを選ぶ。同時に動くのは 1 つ |

## いちばん短い入れ方

AI（Claude Code・Codex・OpenCode など）に、こう頼みます。

```text
https://github.com/GridJapan/gOpenLocalLLMManager を clone して、AGENTS.md のとおりに L2 を入れて。Qwen4 が動くところまで確かめて
```

自分で入れるときは、[L2 の README](L2/README.md) の「入れ方（自分で）」を、上から順に実行します（コマンドは 5 つ）。

## 仕組み

管理ウィンドウは、モデルの起動・停止と、状態を見ることだけを行います。チャットのアプリ（OpenCode など）とは分けてあり、依頼の通り道にも入りません。

- Mac（Apple シリコン）専用です
- 確かめたのは、作者の Mac（M2 Max・96GB）だけです。ほかの Mac での結果を、Issue で教えてもらえると助かります
- コードは MIT ライセンスです。モデルと llama.cpp は、このリポジトリに入っていません（それぞれの配布元から落とします）
