---
name: worktree
description: git-wt で git ワークツリーを管理する。PR のチェックアウトを含む。ユーザーがワークツリーの作成、切り替え、削除や、PR のチェックアウトを求めたときに使う。
---

# Git ワークツリー

生の `git worktree add`/`remove`/`move`/`prune` や `gh pr checkout` ではなく、`git wt` を使う。ただし、ブランチを残さなければならない場合の `git worktree remove <path>` は例外: `git wt -d` はワークツリーとブランチの両方を削除する。

## 既にワークツリーの中にいるか

```sh
git rev-parse --path-format=absolute --git-dir
git rev-parse --path-format=absolute --git-common-dir
```

パスが異なれば、現在のディレクトリは既にリンクされたワークツリーである: ユーザーが別のものを求めない限り、その中に留まる。パスが等しければメインワークツリーである。リンクされたものを作るのは、タスクに分離が必要なときだけ。

## ワークツリーでの作業

シェルの `cd` はツール呼び出しをまたいで持続しないので、常に `--nocd` を渡し、出力されたパス（stdout の最後の行）を取り、それを作業ディレクトリとして使う。編集前に、そこで `git branch --show-current` と `git status --short` を確認する。

- ブランチ: `git wt --nocd <branch> [<start-point>]`。一覧は `git wt --json | jq`。
- プルリクエスト: `git fetch origin pull/<number>/head:pr-<number>` の後、`git wt --nocd pr-<number>`。

## 削除と名前変更

まず対象のワークツリーで `git status --short` を確認する。

- 削除: `git wt -d <branch>`。強制（`-D`）は、ユーザーが求めた場合か、安全な削除が失敗して作業の破棄が確認できた場合だけ。
- 名前変更: `git wt -m [<old>] <new>`。`-M` は上書きが明示的に求められた場合だけ。

残りは `git wt --help` が扱う。
