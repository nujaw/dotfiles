#!/usr/bin/env bash
# Claude Code の PreToolUse フック(Bash / Write / Edit)。検証フックを飛ばす・壊す操作を止める。
# うっかりを防ぐもので、bash -c や別スクリプト経由までは見ない。最後の砦は CI とブランチ保護。
PATH="$PATH:$HOME/.nix-profile/bin:$HOME/.local/state/nix/profile/bin:/nix/var/nix/profiles/default/bin"
command -v jq >/dev/null && command -v perl >/dev/null || exit 0
in=$(cat)

deny() {
  jq -n --arg r "検証フックは飛ばせません($1)。落ちた原因を直してください。検証自体がおかしいと思うときは、変更せずにユーザーへ報告してください。" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'
  exit 0
}

file=$(jq -r '.tool_input.file_path // empty' <<<"$in")
if [ -n "$file" ]; then
  case "$file" in
    */.git/hooks/pre-push) deny "pre-push の書き換え" ;;
    */.git/config)
      # すでに hooksPath がある config は、値だけの置き換えもできるので丸ごと止める
      { jq -r '.tool_input | .content, .old_string, .new_string | strings' <<<"$in"; cat "$file" 2>/dev/null; } |
        grep -i hookspath >/dev/null && deny "core.hooksPath の変更" ;;
  esac
  exit 0
fi

cmd=$(jq -r '.tool_input.command // empty' <<<"$in")
case "$cmd" in *git* | *hooks* | *pre-push*) ;; *) exit 0 ;; esac

# 判定が落ちたときに素通りさせない
hit=$(perl "$(dirname "$(readlink -f "$0")")/block-no-verify.pl" <<<"$cmd") || deny "判定に失敗しました"
[ -z "$hit" ] || deny "$hit"
