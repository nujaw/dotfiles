---
name: ask-other-agent
description: Codex か Claude Code から意見をもらう、またはタスクを渡す。ユーザーが別のエージェントに聞くよう求めたときに使う。
---

<!--
Example prompts:
  /ask-other-agent Review my implementation plan
  /ask-other-agent Ask codex whether this error handling is right
-->

# 別のエージェントに聞く

ユーザーが名指ししたエージェントを使う；現在のハーネスについては、入れ子の
CLI ではなく、そのネイティブなサブエージェントを使う。そうでなければ、
自分が動いているエージェントではないものを選ぶ — Claude Code からは
Codex、Codex からは Claude Code — 同じモデルからのセカンドオピニオンでは
ほとんど得るものがないからである。日常的な検索は、代わりに自分の
サブエージェントへ行かせる。

T3 Code 内では [references/inside-t3.md](references/inside-t3.md) を読み；
そうでなければ [references/outside-t3.md](references/outside-t3.md) を読む。

## モデル

Codex はその既定のモデル、Claude Code は `fable` エイリアスを使う。バージョンを固定しない。
契約や認証が無くて使えない場合は、その旨を報告する。

## ブリーフィングと答えの使い方

相手のエージェントはこの会話を一切見られない。関連するファイル、争点と
なっている判断、制約を与え、同調ではなく独立した評価を求める。各事実には
引用（URL または `file:line`）を、正確な綴りが重要な箇所には逐語の引用を
求める。

返答は 1 つのデータ点として扱う：コードと照らして確認し、不同意をそのまま
残して両方の見方をユーザーに報告し、ユーザーに決めてもらう。
