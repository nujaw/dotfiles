# テスト共通。各 *.test.sh が source し、最後に finish を呼ぶ。
# shellcheck shell=bash
set -euo pipefail
# shellcheck disable=SC2034 # source した側が使う
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)
# GIT_DIR などが残っていると(git rebase -x の中など)、テストの git が実リポジトリを書き換える
# shellcheck disable=SC2046 # 変数名の並びを分けて渡す
unset $(git rev-parse --local-env-vars)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# テスト対象が作る一時ファイルも一緒に消す
export TMPDIR="$tmp"
# 利用者の git 設定に左右されないようにする
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid
passed=0 failed=0
ok() { passed=$((passed + 1)); }
ng() { failed=$((failed + 1)); printf 'NG: %s\n' "$*"; }
finish() {
  echo "合格 $passed / 不合格 $failed"
  [ "$failed" = 0 ] && [ "$passed" -gt 0 ]
}
