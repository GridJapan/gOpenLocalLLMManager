#!/bin/zsh
# L2U（Qwen4 Uncensored 版）。中身は L2 の同じ名前のスクリプトで、動かすモデルだけがこのフォルダの model.json で決まる。
export L2_HOME="${0:A:h}"
exec zsh "$L2_HOME/../L2/LocalLLMManager.command" "$@"
