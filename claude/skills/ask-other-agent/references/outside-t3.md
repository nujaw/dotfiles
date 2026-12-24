# T3 Code 外で別のエージェントに聞く

以下は意見を求めるための読み取り専用の呼び出し。編集を許すのは、ユーザーが
エージェントにタスクを渡したときだけ。残りのフラグは各 CLI の `--help` にある。

## Codex

```sh
codex exec --skip-git-repo-check --ephemeral --sandbox read-only "<task>"
```

編集タスクには `--sandbox workspace-write` を使う。

## Claude Code

```sh
claude -p --model fable --permission-mode plan "<question>"
```
