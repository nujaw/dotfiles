#!/usr/bin/env bash
# Claude Code の Stop フック。/auto-dev の計画が「進行中」の間、終了を差し戻して続けさせる。
# 計画ファイル .auto-dev/*.md の「セッション」が自分のものだけを見る。それ以外の会話には何もしない。

# アプリから起動した Claude Code は zsh の PATH を引き継がないことがあるので、Nix の場所も探す
PATH="$PATH:$HOME/.nix-profile/bin:$HOME/.local/state/nix/profile/bin:/etc/profiles/per-user/${USER:-$(id -un)}/bin:/nix/var/nix/profiles/default/bin"
missing=
for c in jq git; do command -v "$c" >/dev/null || missing="$missing $c"; done
if [ -n "$missing" ]; then
  # 自律ループの途中かもしれないときだけ知らせる。ほかの会話では何も出さない
  if grep -qsE '^状態:[[:space:]]*進行中' "${CLAUDE_PROJECT_DIR:-$PWD}"/.auto-dev/*.md "$PWD"/.auto-dev/*.md; then
    printf '{"systemMessage":"auto-dev: 自律ループが無効です。フックから見つからないコマンド:%s"}\n' "$missing"
  fi
  exit 0
fi

in=$(cat)
sid=$(jq -r '.session_id // empty' <<<"$in"); [ -n "$sid" ] || exit 0
[ "$(jq -r '.permission_mode // empty' <<<"$in")" = plan ] && exit 0
cd "$(jq -r '.cwd // "."' <<<"$in")" 2>/dev/null || exit 0
common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || exit 0
root=$(dirname "$common")
plan=$(grep -lxF "セッション: $sid" "$root"/.auto-dev/*.md 2>/dev/null | xargs -r -d '\n' ls -t 2>/dev/null | head -1)
[ -n "$plan" ] || exit 0

# 裏で動いている作業があれば、終わったときに起こされるので待つ
[ "$(jq '[.background_tasks[]?] | length' <<<"$in")" = 0 ] || exit 0

state=$(sed -n 's/^状態:[[:space:]]*//p' "$plan" | head -1 | tr -d '[:space:]')
open=$(grep -E '^[[:space:]]*- \[ \]' "$plan")
dir="${XDG_STATE_HOME:-$HOME/.local/state}/auto-dev"; mkdir -p "$dir"
f="$dir/$(tr -cd 'A-Za-z0-9_-' <<<"$sid")"
[ "$state" = 要判断 ] && { rm -f "$f"; exit 0; }
[ "$state" = 完了 ] && [ -z "$open" ] && { rm -f "$f"; exit 0; }

say() { rm -f "$f"; jq -n --arg m "$1" '{systemMessage:$m}'; exit 0; }
# 計画もコードも変わらないまま差し戻しが続くなら、空回りとみなして止める
now=$({ cat "$plan"; git for-each-ref; git worktree list --porcelain | sed -n 's/^worktree //p' |
  while IFS= read -r w; do git -C "$w" status --porcelain; git -C "$w" diff HEAD; done; } 2>/dev/null | sha1sum | cut -d' ' -f1)
read -r last same total < <(cat "$f" 2>/dev/null; echo)
[ "$now" = "$last" ] && same=$((${same:-0} + 1)) || same=0
total=$((${total:-0} + 1))
[ "$same" -ge 3 ] && say "auto-dev: 進みが無いため止めました。計画: $plan 再開は「/auto-dev 続き」"
[ "$total" -gt "${AUTO_DEV_MAX_LOOPS:-100}" ] && say "auto-dev: 差し戻しの上限に達したため止めました。計画: $plan 再開は「/auto-dev 続き」"
echo "$now $same $total" >"$f"

if [ "$state" = 完了 ]; then
  r="状態は「完了」ですが、未完了の項目が残っています。確かめて [x] にするか、進行中に戻して続けてください。"
elif [ -z "$open" ]; then
  r="すべての項目が [x] です。全体の検証と仕上げ（PR と報告）が済んでいれば「完了」に、まだなら続けてください。"
else
  r="ゴールはまだ達成されていません。次の区切りに進んでください。進められるものが無ければ、理由を「保留」に書いて「要判断」にしてください。"
fi
jq -n --arg r "$r
計画: $plan
残り:
$(head -8 <<<"$open")" '{decision:"block",reason:$r}'
