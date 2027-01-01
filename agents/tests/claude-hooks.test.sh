#!/usr/bin/env bash
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
export XDG_STATE_HOME="$tmp/state"

git init -q "$tmp/repo"
cd "$tmp/repo"
git commit -q --allow-empty -m init

# auto-dev-loop: 進行中の計画がある会話だけ差し戻す
mkdir .auto-dev
printf 'セッション: s1\n状態: 進行中\n- [ ] A\n' >.auto-dev/p.md
loop() { jq -n --arg s "$1" --arg c "$PWD" '{session_id:$s,cwd:$c}' | bash "$root/agents/hooks/auto-dev-loop.sh"; }
if [ "$(loop s1 | jq -r .decision)" = block ]; then ok; else ng "進行中なのに差し戻さない"; fi
if [ -z "$(loop other)" ]; then ok; else ng "別の会話に反応した"; fi
loop s1 >/dev/null
loop s1 >/dev/null
if [ "$(loop s1 | jq -r '.decision // "stop"')" = stop ]; then ok; else ng "進みが無いのに差し戻し続ける"; fi
printf 'セッション: s2\n状態: 完了\n- [x] A\n' >.auto-dev/q.md
if [ -z "$(loop s2)" ]; then ok; else ng "完了した計画を差し戻した"; fi

# eval-reminder: 設定を変えたコミットに eval: が無ければ知らせる
remind() { jq -n --arg c "$PWD" '{cwd:$c,tool_input:{command:"git commit -m x # dotfiles"}}' |
  bash "$tmp/dot/agents/hooks/eval-reminder.sh"; }
git init -q "$tmp/dot"
mkdir -p "$tmp/dot/agents/hooks"
cp "$root/agents/hooks/eval-reminder.sh" "$tmp/dot/agents/hooks/"
cd "$tmp/dot"
git add agents
git commit -qm 'change'
if [ -n "$(remind)" ]; then ok; else ng "eval: が無いのに知らせない"; fi
git commit -q --amend -m $'change\n\neval: 該当なし'
if [ -z "$(remind)" ]; then ok; else ng "eval: があるのに知らせた"; fi

finish
