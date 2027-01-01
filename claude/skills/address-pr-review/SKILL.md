---
name: address-pr-review
description: 現在の PR のレビューコメントを取得し、対応する。ユーザーがレビューコメントへの対応や修正を求めた場合に使う。
---

**PR:**

```
!`gh pr view 2>/dev/null || echo "No PR found for current branch"`
```

**会話コメントとレビュー:**

```
!`gh pr view --comments 2>/dev/null || echo "No comments found"`
```

インラインのレビューコメントは上の出力には含まれない。`gh pr view --json number --jq .number` で `<number>` を解決し、`gh api --paginate repos/{owner}/{repo}/pulls/<number>/comments` で取得する。

コメントごとに:

1. レビュアーが実際に何を心配しているか、自分が同意するかを考える。
2. 指摘が指す原因を直し、引用された行だけを直すのではなく、変更内の他の場所に同じ問題が無いか探す。
3. 修正は `commit` スキルで通常の後続コミットにする。push は許可があるときだけ。

コメントごとに、何を変えたか、あるいは同意しない理由を報告する。GitHub 上への返信は、ユーザーが求めたときだけ行い、`🤖 **<model> on behalf of <ユーザー名>**` で始める(ユーザー名は `~/.config/claude/shared/personal/rules.md` の「私の名前」)。
