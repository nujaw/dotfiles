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

# ビルド種別は、CMakeLists.txt が決めていなければ RelWithDebInfo。サブディレクトリにも効く
build_type() { # 説明 CMakeLists.txt の project() の後に足す行 通常ビルドのフラグ
  sample ''
  [ -z "$2" ] || sed -i "/^project/a $2" "$dir/CMakeLists.txt"
  mkdir "$dir/sub"
  echo 'int sub() { return 0; }' >"$dir/sub/sub.cpp"
  echo 'add_library(sub sub.cpp)' >"$dir/sub/CMakeLists.txt"
  echo 'add_subdirectory(sub)' >>"$dir/CMakeLists.txt"
  if ! CMAKE_GENERATOR='Unix Makefiles' verify; then ng "$1: 合格しない"; tail -20 "$dir.log"; return; fi
  local f flags
  for f in "$dir/build/CMakeFiles/t.dir/flags.make" "$dir/build/sub/CMakeFiles/sub.dir/flags.make"; do
    flags=$(sed -n 's/^CXX_FLAGS = //p' "$f")
    flags=$(xargs <<<"$flags") # 前後の空白を除く
    if [ "$flags" = "$3" ]; then ok; else ng "$1: $3 のはずが $flags"; fi
  done
  if grep -qE '^CXX_FLAGS = .*-O[1-9s]' "$dir/build-san/CMakeFiles/t.dir/flags.make"; then
    ng "$1: ASan 側まで最適化した"
  else ok; fi
}
build_type "種別の指定なし" '' '-O0 -O2 -g -DNDEBUG'
build_type "未指定のときの既定値がある" 'if(NOT CMAKE_BUILD_TYPE)\n  set(CMAKE_BUILD_TYPE Release)\nendif()' '-O0 -O3 -DNDEBUG'
build_type "種別を固定している" 'set(CMAKE_BUILD_TYPE Debug)' '-O0 -g'

# 前の実行で入れた種別がキャッシュに残らず、後から足した既定値が効く(毎回新規の CI と同じ結果になる)
sample ''
passes "1回目"
sed -i '/^project/a if(NOT CMAKE_BUILD_TYPE)\n  set(CMAKE_BUILD_TYPE Release)\nendif()' "$dir/CMakeLists.txt"
passes "2回目"
flags=$(sed -n 's/^CXX_FLAGS = //p' "$dir/build/CMakeFiles/t.dir/flags.make" | xargs)
if [ "$flags" = '-O0 -O3 -DNDEBUG' ]; then ok; else ng "後から足した既定値が効かない: $flags"; fi

# clang-tidy は assert が有効な側で解析する(NDEBUG だと、assert で除いた経路を指摘する)
sample 'int f(int); (void)f(1);'
printf 'Checks: "-*,clang-analyzer-*"\n' >"$dir/.clang-tidy"
printf '#include <cassert>\nint f(int n) {\n  int x = 0;\n  int* p = nullptr;\n  if (n > 0) p = &x;\n  assert(p);\n  return *p;\n}\n' >"$dir/f.cpp"
echo 'target_sources(t PRIVATE f.cpp)' >>"$dir/CMakeLists.txt"
passes "assert で守ったコード"

# 同時に走るコンパイルは、コア数(ここでは nproc を差し替えて 2)まで
sample ''
for i in 1 2 3 4 5 6; do
  echo "int f$i() { return $i; }" >"$dir/f$i.cpp"
done
echo 'add_library(many f1.cpp f2.cpp f3.cpp f4.cpp f5.cpp f6.cpp)' >>"$dir/CMakeLists.txt"
probe="$tmp/probe"
mkdir -p "$probe/bin"
printf '#!/bin/sh\necho 2\n' >"$probe/bin/nproc"
cat >"$probe/bin/count" <<'T'
#!/usr/bin/env bash
m=$(mktemp "$PROBE/run.XXXXXX")
find "$PROBE" -name 'run.*' | wc -l >>"$PROBE/peak"
sleep 0.5
"$@"
st=$?
rm "$m"
exit "$st"
T
chmod +x "$probe/bin/nproc" "$probe/bin/count"
if PATH="$probe/bin:$PATH" PROBE="$probe" CMAKE_GENERATOR='Unix Makefiles' \
  CMAKE_CXX_COMPILER_LAUNCHER="$probe/bin/count" verify; then
  peak=$(sort -n "$probe/peak" | tail -1)
  if [ "$peak" = 2 ]; then ok; else ng "同時に走ったコンパイルが $peak 個(2 個まで)"; fi
else ng "並列数の見本: 合格しない"; tail -20 "$dir.log"; fi

# 既存の verify.sh は上書きしない
sample ''
echo 'exit 0 # 手書き' >"$dir/scripts/verify.sh"
(cd "$dir" && "$root/agents/bin/agent-init-repo" >/dev/null)
if [ "$(cat "$dir/scripts/verify.sh")" = 'exit 0 # 手書き' ]; then ok; else ng "verify.sh を上書きした"; fi

# CI には clang-tidy を入れる手順がある
if grep -q 'apt-get install -y clang-tidy' "$dir/.github/workflows/verify.yml"; then ok; else ng "CI に clang-tidy が入らない"; fi

finish
