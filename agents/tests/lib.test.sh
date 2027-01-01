#!/usr/bin/env bash
# テストの土台が、呼び出し元のリポジトリを書き換えないこと
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"

git init -q "$tmp/victim"
GIT_DIR="$tmp/victim/.git" bash -c 'source "$1"; git init -q "$tmp/r"; git -C "$tmp/r" commit -q --allow-empty -m x' \
  _ "$root/agents/tests/lib.sh"
if [ -z "$(git -C "$tmp/victim" rev-list --all)" ]; then ok; else ng "呼び出し元のリポジトリにコミットした"; fi

finish
