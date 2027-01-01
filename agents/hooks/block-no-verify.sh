#!/usr/bin/env bash
# Claude Code の PreToolUse フック(Bash)。検証フックを飛ばす git push / git commit を止める。
# うっかりを防ぐもので、bash -c や別スクリプト経由までは見ない。最後の砦は CI とブランチ保護。
PATH="$PATH:$HOME/.nix-profile/bin:$HOME/.local/state/nix/profile/bin:/nix/var/nix/profiles/default/bin"
command -v jq >/dev/null && command -v perl >/dev/null || exit 0
cmd=$(jq -r '.tool_input.command // empty')
case "$cmd" in *git*) ;; *) exit 0 ;; esac

# コミットメッセージなどの文章に反応しないよう、ヒアドキュメントと空白入りの引用文は中身を捨てる
hit=$(perl -0777 -ne '
  s/<<-?\s*(["\x27]?)(\w+)\1([^\n]*)\n.*?\n\s*\2(?=\n|\)|\z)/$3\n/sg;
  s/\\\n/ /g;
  s/"((?:[^"\\]|\\.)*)"|\x27([^\x27]*)\x27/my $q = $1 \/\/ $2; $q =~ m{[\s;&|]} ? "Q" : $q/sge;
  for (split /[;\n()]|&&|\|\|?|&/) {
    next unless /(?:^|\s)(?:\S*\/)?git\s+((?:-\S+\s+|(?<=-C\s)\S+\s+|(?<=-c\s)\S+\s+)*)(push|commit)\b(.*)/s;
    my ($g, $sub, $rest) = ($1, $2, $3);
    if ($rest =~ /(?:^|\s)--no-veri(?:f|fy)?(?=\s|$)/ or $g =~ /core\.hookspath/i
        or ($sub eq "commit" and $rest =~ /(?:^|\s)-n(?=\s|$)/)) { print "1"; last }
  }' <<<"$cmd")
[ -n "$hit" ] || exit 0
jq -n '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",
  permissionDecisionReason:"検証フックは飛ばせません(--no-verify など)。落ちた原因を直してください。検証自体がおかしいと思うときは、変更せずに nujaw へ報告してください。"}}'
