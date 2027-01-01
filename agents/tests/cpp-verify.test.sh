#!/usr/bin/env bash
# agent-init-repo が作る C++ の verify.sh を、小さい見本で実際に走らせる。
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"

for c in cmake g++ jq; do
  command -v "$c" >/dev/null || { echo "$c がありません"; exit 1; }
done
# 無ければ flake.lock の版を使う。飛ばすと clang-tidy の分を確かめないまま合格になる
if ! command -v clang-tidy >/dev/null; then
  tools=$(nix --extra-experimental-features 'nix-command flakes' build --no-link --print-out-paths \
    --inputs-from "$root" nixpkgs#clang-tools)
  PATH="$PATH:$tools/bin"
fi

n=0
sample() { # main の中身 -> $dir に見本を作る
  n=$((n + 1)) dir="$tmp/s$n"
  git init -q "$dir"
  printf 'build/\nbuild-san/\n' >"$dir/.gitignore"
  cat >"$dir/CMakeLists.txt" <<'T'
cmake_minimum_required(VERSION 3.16)
project(sample CXX)
set(CMAKE_CXX_FLAGS "-O0")
enable_testing()
add_executable(t main.cpp)
add_test(NAME t COMMAND t)
T
  printf '#include <climits>\n#include <vector>\nint main(int argc, char**) {\n  (void)argc;\n  %s\n  return 0;\n}\n' "$1" >"$dir/main.cpp"
  (cd "$dir" && "$root/agents/bin/agent-init-repo" >/dev/null)
}
verify() { bash "$dir/scripts/verify.sh" >"$dir.log" 2>&1; }
passes() { if verify; then ok; else ng "$1: 合格しない"; tail -20 "$dir.log"; fi; }
fails() { # 説明 ログに出るはずの文字列
  if verify; then ng "$1: 合格した"
  elif grep -q -- "$2" "$dir.log"; then ok
  else ng "$1: 別の理由で落ちた"; tail -20 "$dir.log"; fi
}

sample 'std::vector<int> v(argc); v[0] = 1;'
passes "正常な見本"

sample ''
sed -i '/add_test/d' "$dir/CMakeLists.txt"
fails "テスト0件" 'No tests were found'

sample 'int a[4] = {}; volatile int i = argc + 3; a[i] = 1; volatile int r = a[0]; (void)r;'
fails "配列の範囲外アクセス" 'AddressSanitizer\|runtime error'

sample 'int* p = new int[4]; volatile int i = argc + 3; p[i] = 1; delete[] p;'
fails "ヒープの範囲外アクセス" 'AddressSanitizer\|runtime error'

# 容量の内側なので、ASan だけでは見つからない
sample 'std::vector<int> v; v.reserve(8); v.resize(1); volatile int i = argc; v[i] = 1;'
fails "vector の範囲外アクセス" 'Assertion'

sample 'volatile int x = INT_MAX; volatile int y = x + argc; (void)y;'
fails "未定義動作(符号付き整数の桁あふれ)" 'runtime error'

printf 'Checks: "-*,readability-braces-around-statements"\n' >"$tmp/clang-tidy"
sample 'if (argc > 5) return 1;'
cp "$tmp/clang-tidy" "$dir/.clang-tidy"
fails "clang-tidy の指摘" 'readability-braces-around-statements'

# 日本語のファイル名も対象になる
sample ''
cp "$tmp/clang-tidy" "$dir/.clang-tidy"
printf 'int f(int a) { if (a) return 1; return 0; }\n' >"$dir/判定.cpp"
echo 'add_library(j 判定.cpp)' >>"$dir/CMakeLists.txt"
fails "日本語名のソースの指摘" 'readability-braces-around-statements'

# 自分のヘッダの指摘も落とす
sample ''
cp "$tmp/clang-tidy" "$dir/.clang-tidy"
mkdir "$dir/include"
printf 'inline int f(int a) { if (a) return 1; return 0; }\n' >"$dir/include/h.hpp"
sed -i '1i #include "include/h.hpp"' "$dir/main.cpp"
fails "ヘッダの指摘" 'h.hpp.*readability-braces-around-statements'

# 取得した依存(ビルドフォルダの中)の指摘では落とさない
sample 'if (argc > 5) { return 1; }'
cp "$tmp/clang-tidy" "$dir/.clang-tidy"
cat >>"$dir/CMakeLists.txt" <<'T'
file(WRITE ${CMAKE_BINARY_DIR}/_deps/dep.cpp "int dep(int a) { if (a) return 1; return 0; }\n")
add_library(dep ${CMAKE_BINARY_DIR}/_deps/dep.cpp)
T
passes "依存に指摘があっても自分のコードが正しい"

# 既存の verify.sh は上書きしない
sample ''
echo 'exit 0 # 手書き' >"$dir/scripts/verify.sh"
(cd "$dir" && "$root/agents/bin/agent-init-repo" >/dev/null)
if [ "$(cat "$dir/scripts/verify.sh")" = 'exit 0 # 手書き' ]; then ok; else ng "verify.sh を上書きした"; fi

# CI には clang-tidy を入れる手順がある
if grep -q 'apt-get install -y clang-tidy' "$dir/.github/workflows/verify.yml"; then ok; else ng "CI に clang-tidy が入らない"; fi

finish
