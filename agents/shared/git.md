## Git

- 明示したパスをステージし、インデックスからコミットする。`git add -A` / `.` / `--all` / `-u` や `git commit -a` は使わない。作業ツリーにはコミットしてはいけないローカルや私的な変更が含まれていることがある。
- `home-manager switch --flake` のためのステージ（flake は追跡済みファイルしか見ない）は、コミットのためのステージではない。コミット前に `git diff --cached --stat` を確認し、そのタスクが触っていないものはステージから外す。
- 現在のディレクトリが既にリンクされた worktree 内なら、そこに留まる。worktree のライフサイクルと PR のチェックアウトには、生の `git worktree` や `gh pr checkout` ではなく `worktree` スキルを使う。
