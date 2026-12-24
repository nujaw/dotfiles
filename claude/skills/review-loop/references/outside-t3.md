# T3 Code 外でのレビュー

Claude Code からは Codex を、Codex からは Claude Code を、`SKILL.md` の
ブリーフと台帳を持って、ラウンドごとに 1 回の読み取り専用呼び出しとして
実行する。自分が動いているハーネスの CLI は決して起動しない。各 CLI の
`--help` に残りのことが書かれている。

## Codex

`SKILL.md` の完全なブリーフを渡し、根本原因の基準と報告の形をレビュアーに届ける。

```sh
codex exec --sandbox read-only "<brief>"
```

## Claude Code

```sh
claude -p --model opus --permission-mode plan "<brief>"
```
