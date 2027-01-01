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

# 以下は、コマンド文字列をそのまま渡すので展開しない
# shellcheck disable=SC2016
{
# まとめたフラグの -n
deny 'git commit -nm msg'
deny 'git commit -anm "直す こと"'
deny 'git commit -an'
deny 'git commit "-n" -m x'
deny 'git commit -m x -n'

# 前に何かを置いた形
deny 'timeout 600 git push --no-verify'
deny 'HUSKY=0 git commit -n -m x'
deny 'env A=1 git push --no-verify'
deny 'if git push --no-verify; then :; fi'
deny '! git push --no-verify'
deny '{ git push --no-verify; }'
deny 'x=$(git commit -n -m x)'
deny '/usr/bin/git --git-dir .git commit -n'
deny $'git status # don\'t\ngit push --no-verify # it\'s'

# core.hooksPath の変更
deny 'git config core.hooksPath /dev/null'
deny 'git config --global core.hooksPath /tmp/h'
deny 'git config --local --add core.hookspath x'
deny 'git config --unset core.hooksPath'
deny 'git config --unset-all core.hooksPath'
deny 'git config --replace-all core.hooksPath ""'
deny 'git config set core.hooksPath x'
deny 'git config unset core.hooksPath'
deny 'git -C repo config core.hooksPath x'
deny 'git config -f .git/config core.hooksPath x'
deny 'git config --remove-section core'
deny 'git -c "core.hooksPath=/a b" commit -m x'
deny 'git --config-env=core.hooksPath=V push'
deny 'GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/x git push'

# pre-push の削除・置き換え
deny 'rm .git/hooks/pre-push'
deny 'rm -f /home/u/repo/.git/hooks/pre-push'
deny 'rm -rf .git/hooks'
deny 'rm .git/hooks/*'
deny 'rm .git/hooks/pre-{push,commit}'
deny 'mv .git/hooks /tmp/h'
deny 'mv .git/hooks/pre-push /tmp/p'
deny 'mv /tmp/p .git/hooks/pre-push'
deny 'cp /bin/true .git/hooks/pre-push'
deny 'cp -t .git/hooks/ pre-push'
deny 'ln -sf /bin/true .git/hooks/pre-push'
deny 'echo "exit 0" > .git/hooks/pre-push'
deny 'echo x >>.git/hooks/pre-push'
deny 'echo x | tee .git/hooks/pre-push'
deny 'cat <<EOF > .git/hooks/pre-push
exit 0
EOF'
deny 'chmod -x .git/hooks/pre-push'
deny 'chmod 644 .git/hooks/pre-push'
deny "sed -i 's/exit 1/exit 0/' .git/hooks/pre-push"
deny 'truncate -s 0 .git/hooks/pre-push'
deny 'find .git/hooks -type l -delete'
deny 'cd .git/hooks && rm pre-push'
deny 'rm "$(git rev-parse --git-path hooks)/pre-push"'
deny 'sudo rm .git/hooks/pre-push'

# 通すもの
allow 'git commit -uno -m x'
allow 'git commit -mnote'
allow 'git commit -am"n"'
allow 'git commit -m -nothing'
allow 'git commit --amend --no-edit'
allow 'git commit -S -s -v -m x'
allow 'git commit --message=--no-verify'
allow 'git commit -m "core.hooksPath を直す"'
allow 'git commit -m "rm .git/hooks/pre-push を止める"'
allow 'git log -n 3'
allow 'git config --get core.hooksPath'
allow 'git config core.hooksPath'
allow 'git config get core.hooksPath'
allow 'git config --global user.name x'
allow 'git config core.autocrlf false'
allow 'ls -l .git/hooks'
allow 'cat .git/hooks/pre-push'
allow 'readlink .git/hooks/pre-push'
allow 'cp .git/hooks/pre-push /tmp/backup'
allow 'rm .git/hooks/pre-commit'
allow 'rm .git/hooks/*.sample'
allow "sed -n 1,5p .git/hooks/pre-push"
allow 'chmod +x .git/hooks/pre-push'
allow 'sed -i s/a/b/ agents/git-hooks/pre-push'
allow 'rm notes.txt 2>&1'
allow 'grep -r core.hooksPath . > out.txt'


# フックの場所を調べて書く形
deny 'rm $(git rev-parse --git-path hooks)/pre-push'
deny 'rm "$(git rev-parse --git-dir)/hooks/pre-push"'
deny 'rm "$(git rev-parse --git-common-dir)/hooks/pre-push"'
deny 'rm "$GIT_DIR/hooks/pre-push"'
deny 'rm "$(git rev-parse --git-path hooks/pre-push)"'
deny 'echo "$(git commit -n -m x)"'
deny 'cd .git && rm hooks/pre-push'
deny 'rm .git//hooks/pre-push'
deny 'rm .git/./hooks/pre-push'
deny 'find .git -name pre-push -delete'
deny 'find .git/hooks -type f -exec rm {} +'
deny 'sudo -u root rm .git/hooks/pre-push'
deny 'ls | xargs -n 1 rm .git/hooks/pre-push'
deny "printf '[core]\n hooksPath=/x\n' >> .git/config"
deny "sed -i 's/x/hooksPath = y/' .git/config"

# 読むだけ、または関係のない操作
allow 'grep -rn chmod .git/hooks/pre-push'
allow 'grep -n install .git/hooks/pre-push'
allow 'find .git/hooks -type f -exec cat {} +'
allow 'find . -path ./.git/hooks -prune -o -name "*.orig" -delete'
allow "find .git/hooks -name '*.sample' -delete"
allow 'chmod 0755 .git/hooks/pre-push'
allow 'rm "$HOME/dotfiles/agents/git-hooks/pre-push.bak"'
allow "sed -i 's/a/b/' .git/config"
allow $'git commit -F - <<\'END-OF-MSG\'\ngit push --no-verify\nEND-OF-MSG'

# hooks フォルダへの出し入れ
deny 'cp /tmp/pre-push .git/hooks/'
deny 'ln -sf ../../x/pre-push .git/hooks'
deny 'cp /tmp/h/* .git/hooks/'
deny 'cp -r /tmp/h/. .git/hooks'
deny 'rm .git/hooks/[a-z]*'
deny 'rm .git/hooks/[!x]re-push'
deny 'rm .git/hooks/x[]; git push --no-verify'
allow 'ln -s ../../scripts/pre-commit .git/hooks/'
allow 'cp scripts/commit-msg .git/hooks/'
allow 'mv /tmp/pre-commit .git/hooks'
allow $'git commit -F - <<\\EOF\ngit push --no-verify は使わない\nEOF'
}

# Write / Edit ツール
tool() { # ファイル 内容
  local out
  out=$(jq -n --arg f "$1" --arg c "$2" '{tool_name:"Write",tool_input:{file_path:$f,content:$c}}' |
    bash "$root/agents/hooks/block-no-verify.sh")
  [ -n "$out" ] && echo deny || echo allow
}
expect() { # 期待する判定 ファイル 内容 説明
  if [ "$(tool "$2" "$3")" = "$1" ]; then ok; else ng "$4"; fi
}
expect deny /r/.git/hooks/pre-push 'exit 0' "Write で pre-push を書けた"
expect deny /r/.git/config $'[core]\n\thooksPath = /x' "Write で hooksPath を書けた"
mkdir -p "$tmp/r/.git"
printf '[core]\n\thooksPath = .husky\n' >"$tmp/r/.git/config"
expect deny "$tmp/r/.git/config" '/dev/null' "値だけの書き換えで hooksPath を変えられた"
expect allow /r/.git/config '[user]' "hooksPath と関係ない config を編集できない"
cp "$root/agents/hooks/block-no-verify.sh" "$tmp/"
if jq -n '{tool_input:{command:"git status"}}' | bash "$tmp/block-no-verify.sh" | grep '"deny"' >/dev/null; then ok; else ng "判定部が無いのに通った"; fi
expect allow /r/agents/git-hooks/pre-push 'exit 0' "dotfiles のフック本体を編集できない"
expect allow /r/src/main.cpp 'core.hooksPath' "普通のファイルを編集できない"

finish
