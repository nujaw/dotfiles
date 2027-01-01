#!/usr/bin/env bash
# Claude Code の PostToolUse フック(Bash)。dotfiles のスキルや設定を変えたコミットに
# 「eval:」の行が無ければ知らせる。コミットは止めない。
PATH="$PATH:$HOME/.nix-profile/bin:$HOME/.local/state/nix/profile/bin:/nix/var/nix/profiles/default/bin"
command -v jq >/dev/null || exit 0
in=$(cat)
cmd=$(jq -r '.tool_input.command // empty' <<<"$in")
grep -qE 'git\b.*\bcommit\b' <<<"$cmd" || exit 0

common() { git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null; }
dot=$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd -P)
cwd=$(jq -r '.cwd // "."' <<<"$in")
if [ -n "$(common "$dot")" ] && [ "$(common "$cwd")" = "$(common "$dot")" ]; then repo=$cwd
elif [[ "$cmd" == *dotfiles* ]]; then repo=$dot
else exit 0; fi

# 失敗したコミットや昔のコミットには反応しない
at=$(git -C "$repo" log -1 --format=%ct 2>/dev/null) || exit 0
[ $(($(date +%s) - at)) -le 120 ] || exit 0
git -C "$repo" show --pretty= --name-only HEAD | grep -qE '^(claude|agents|personal)/' || exit 0
git -C "$repo" log -1 --format=%B | grep -qiE '^[[:space:]-]*eval[:：]' && exit 0
jq -n --arg c "$(git -C "$repo" log -1 --format='%h %s')" '{hookSpecificOutput:{hookEventName:"PostToolUse",
  additionalContext:("注意: スキルか設定を変えたコミットに「eval:」の行がありません(" + $c + ")。agents/evals/README.md の関係する項目を確かめ、未 push なら本文に結果を足してください。無ければ「eval: 該当なし」と書きます。")}}'
