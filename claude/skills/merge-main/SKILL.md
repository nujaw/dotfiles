---
name: merge-main
description: 最新の main を現在のブランチにマージする。ユーザーが main のマージや main との同期を求めた場合に使う。
---

**現在のブランチ:** `!`git branch --show-current``
**upstream:** `!`git rev-parse --abbrev-ref --symbolic-full-name @{u} 2>/dev/null || echo "No upstream configured"``
**origin/main との behind/ahead:** `!`git rev-list --left-right --count origin/main...HEAD 2>/dev/null || echo "Unable to compare"``

1. `main` にいる場合は、先にフィーチャーブランチへ切り替える。
2. `main` を所有するリモート（`origin`、フォークなら `upstream`）を fetch し、その `main` をマージする（`git merge origin/main` または `git merge upstream/main`）。
3. コンフリクトは、ハンクごとにどちら側を取るかで決めるのではなく、両側が何を意図していたかを理解して解決する。解決内容はそれぞれ説明する。
4. 解決したパスをステージし、コンフリクトしたマージは `git merge --continue` で完了させる。関連するチェックを実行する。push は明示の許可があるときだけ行い、許可がなければ push せずに完了を報告する。
