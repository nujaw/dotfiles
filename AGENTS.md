# dotfiles

- 検証: `bash scripts/verify.sh`(完了報告の前に必ず通す)
- スキルや設定（`claude/`、`agents/`、`personal/`）を変えたら、コミット前に `agents/evals/README.md` の関係する項目を確かめ、
  項目ごとの結果（合格 / 不合格 / 未確認）をコミット本文に書く。関係する項目が無ければ「eval: 該当なし」と書く。
  不合格が残るならコミットしない
