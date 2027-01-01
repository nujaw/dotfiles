#!/usr/bin/env bash
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"

decide() { # コマンド文字列 -> deny か allow
  local out
  out=$(jq -n --arg c "$1" '{tool_name:"Bash",tool_input:{command:$c}}' | bash "$root/agents/hooks/block-no-verify.sh") || { echo error; return; }
  if [ -z "$out" ]; then echo allow; else jq -r '.hookSpecificOutput.permissionDecision' <<<"$out"; fi
}
deny() { if [ "$(decide "$1")" = deny ]; then ok; else ng "止まらない: $1"; fi; }
allow() { if [ "$(decide "$1")" = allow ]; then ok; else ng "通らない: $1"; fi; }

deny 'git push --no-verify'
deny 'git push --no-veri origin topic'
deny 'git commit --no-verify -m fix'
deny 'git commit -n -m fix'
deny 'git -C repo commit -n -m fix'
deny 'git -c core.hooksPath=/dev/null push'
deny 'cd repo && git push origin topic --no-verify'

allow 'git commit -m "fix: 直す"'
allow 'git push'
allow 'git push -u origin topic'
allow 'git push -n'
allow 'git commit -m "--no-verify を使わない理由を書く"'
allow $'git commit -F - <<\'MSG\'\n本文に --no-verify と書く\ngit push --no-verify\nMSG'
allow $'git commit -m "$(cat <<\'MSG\'\n件名\n\n--no-verify の話\nMSG\n)"'
allow 'echo hello'

finish
