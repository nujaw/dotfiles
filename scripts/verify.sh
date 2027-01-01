#!/usr/bin/env bash
# dotfiles の検証。手元(pre-push)と CI で同じものを走らせる。
set -euo pipefail
cd "$(dirname "$0")/.."
nix=(nix --extra-experimental-features 'nix-command flakes')
# 古い flake.lock は、書き換えて通さず不合格にする
lock=--no-update-lock-file
step() { printf '\n== %s\n' "$*"; }

step "シェルの構文検査"
scripts=()
while IFS= read -r f; do
  [ -f "$f" ] || continue
  if [[ $f == *.sh ]] || head -n1 "$f" | grep -qE '^#!.*\b(bash|sh)\b'; then
    bash -n "$f"
    scripts+=("$f")
  fi
done < <(git ls-files -co --exclude-standard)
[ ${#scripts[@]} -gt 0 ] || { echo "シェルスクリプトが見つかりません"; exit 1; }
echo "${#scripts[@]} 個"

step "shellcheck"
# 版は flake.lock で固定される
"${nix[@]}" run "$lock" --inputs-from . nixpkgs#shellcheck -- -x -P SCRIPTDIR "${scripts[@]}"

step "JSON"
jq empty claude/settings.json

step "テスト"
n=0
for t in agents/tests/*.test.sh; do
  echo "-- $t"
  bash "$t"
  n=$((n + 1))
done
[ "$n" -gt 0 ]

step "Nix 設定の評価"
hosts=$("${nix[@]}" eval "$lock" --impure --json .#homeConfigurations --apply builtins.attrNames | jq -r '.[]')
[ -n "$hosts" ]
for h in $hosts; do
  "${nix[@]}" eval "$lock" --impure --raw ".#homeConfigurations.$h.activationPackage.drvPath" >/dev/null
  echo "$h: 評価できました"
done

printf '\n合格\n'
