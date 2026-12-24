---
name: review-loop
description: 変更を別のモデルにレビューさせ、承認されるまでループする。ユーザーがレビューやコードレビューを求めたときに使う。
---

# レビューループ

[t3dotgg/tstack](https://github.com/t3dotgg/tstack) の `sol-loop` から改作
（MIT、`LICENSE` 参照）。

変更を書いた会話によるレビューではほとんど何も捕まらないので、会話を共有しない
レビュアーに送り、承認されるまでループする。別のベンダーが使えるならそちらが良い。レビュアーに応える
最小限の変更だけを行う。スコープの膨張に注意し、指摘が間違っているときは
押し返す。

## レビュアー

1. ユーザーが名指ししたモデル
2. 使える別ベンダー（Claude からは Codex、Codex からは Claude `opus`）
3. 別ベンダーの契約や認証が無ければ、Claude `opus` の新しいサブエージェント。
   同じベンダーでレビューしたことを報告に書く

別ベンダーに送るときは、T3 Code 内では [references/inside-t3.md](references/inside-t3.md)、
そうでなければ [references/outside-t3.md](references/outside-t3.md) に従う。

## 予算

- 既定：3 ラウンド。ラウンド 1 は全体；以降のラウンドは変更されたコードと
  未解決の指摘だけを確認する。
- 5 ラウンドまで延ばすのは、セキュリティ、権限、認証、データ損失、または
  状態/並行性の問題で、根拠とともに blocker か should が開いたままのとき、
  あるいはユーザーが求めたときだけ。
- ラウンドが nit だけを返したら早期に止める。却下した nit と、コメント・
  ドキュメント・整形だけの修正には新しいラウンドは要らない。
- レビュアーは 1 つだけ。レビュアーはサブエージェントやレビュアーを
  始めてはならない。
- 台帳を保つ：id、severity、outcome。推測で書かない。

## 1. 対象範囲

`git status --short` を実行する。関係ない変更を stash したり、捨てたり、
含めたりしない。変更のパスがきれいに分かれるならレビューをそのパスに
絞り；そうでなければ聞く。

`git fetch origin` の後に base を見つける：

- PR：`gh pr view <n> --json baseRefName,headRefOid`。`HEAD` が PR の head
  であること、またはこの変更分だけ先行していることを確認する。Base：
  `git merge-base HEAD origin/<baseRefName>`。
- ローカル：`git merge-base HEAD origin/<default-branch>`。リモートが無い
  場合：ユーザーが名指しする base、または未コミットの変更だけに対する `HEAD`。

変更は、それらのパスにおける base から作業ツリーまでで、未追跡ファイルを
含む。すべてのラウンドで 1 つの diff コマンドを使う。意図と対象外のものを
1〜2 文で述べる。対象のチェックを実行する；この変更が壊すコードは送らず、
不足しているチェックや既に失敗しているチェックはブリーフに記す。

## 2. ブリーフ

レビューの実行中は、対象ファイルを編集しない。結果を待つ；タイムアウト、
エラー、無応答は承認ではない。

ラウンド 1 のブリーフ（委譲されたレビュアーには履歴が見えない）：

```
Review only. Do not edit, commit, push, comment on PRs, or start subagents.
Repo: <abs path> Base: <sha> Intent: <intent> Out of scope: <scope> Checks: <results>
See: git diff <base> [-- <paths>]; git status --short (read untracked).
Read surrounding code. Find bugs, broken callers, fixes that treat a symptom
instead of its cause, and mismatch with intent. Skip style unless it hides a
bug. Hold to the smallest change. Flag code, tests, or guards the intent does
not need. Other paths, rare cases, small perf, extra compat: nits.
blocker = intended case wrong. should = real bug callers will hit, in intent. nit = rest.
Reply:
VERDICT: APPROVE or CHANGES
S1 [blocker|should|nit] <file>:<line> <claim>. Fix: <suggestion> (stable ids)
```

## 3. 指摘への回答

各指摘とその severity を自分で確認する。別のパス、まれなケース、小さい
コストは、どんなラベルで来ても nit である。

- 同意：最小の修正。新しいロック、キャッシュ、ヘルパー、オプションより、
  削除や絞り込みを優先する。意図が必要とするなら、修正なしでは失敗する
  焦点の定まったテストを 1 つ足す。
- 不同意：根拠（file:line、テスト、出力）とともに理由を言う。
- 対象外または nit：1 行で却下し、フォローアップとして挙げる。

台帳を更新し、チェックと `git diff --shortstat <base>` を再実行する。
レビューで diff が育ったなら、まず削る。ループを終わらせるためだけに
同意しない。

## 4. 次のラウンド

予算が残っていて、blocker か should が開いている、振る舞いのコードが
変わった、または承認が現在の diff をカバーしない場合にだけ始める。
ラウンド 1 のブリーフ、台帳（根拠つきの `fixed:` / `disagree:` /
`declined:`）、同じ base の diff、前回ラウンド以降の変更を送る。
開いている id と変更されたコードについてだけ聞き、古い id にはそれぞれ
`resolved` か `still open: <reason>` の印を付ける。

## 5. 停止

- 合意：現在の diff への APPROVE、blocker も should も開いておらず、
  自分自身の懸念も無い。
- 行き詰まり：ある項目が 2 回の応答の後も争われたまま、または予算が
  尽きた。両側をそれぞれ 2〜3 行で示す；ユーザーが決める。予算の終了は
  承認ではない。

ループの間は push しない。後で push するのは、ユーザーが push、ship、
PR の更新を求めた場合だけ。作業が PR に行き着いたら、その説明に
`Reviewed with review-loop: <N> rounds with <model>. Verdict: <verdict>.`
を足す。

報告：ラウンド数、モデル、レビューが変えたもの、前後の diff サイズ、
修正した指摘と却下した指摘（理由つき）、push したかどうか。
