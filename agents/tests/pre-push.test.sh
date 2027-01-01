#!/usr/bin/env bash
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"

git init -q --bare "$tmp/remote.git"
git init -q -b main "$tmp/work"
cd "$tmp/work"
git remote add origin "$tmp/remote.git"
mkdir scripts
echo 'exit 0' >scripts/verify.sh
git add scripts/verify.sh
git commit -qm init
ln -s "$root/agents/git-hooks/pre-push" .git/hooks/pre-push
# 端末があると確認待ちになるので、セッションを切り離して走らせる
push() { setsid -w git push -q origin "$@" >"$tmp/log" 2>&1; }

if push main; then ng "main への直接 push が通った"; else ok; fi
git switch -qc topic
if push topic; then ok; else ng "検証に合格するブランチが push できない: $(cat "$tmp/log")"; fi
git commit -q --allow-empty -m next
echo '# 未コミット' >>scripts/verify.sh
if push topic; then ng "未コミットの変更があるのに push が通った"; else ok; fi
git checkout -q scripts/verify.sh
echo 'exit 1' >scripts/verify.sh
git commit -qm break scripts/verify.sh
if push topic; then ng "検証に失敗しても push が通った"; else ok; fi

finish
