---
name: nix-github-rate-limit
description: Nix での GitHub レート制限を避け、回復する。Nix や comma のコマンドが GitHub から取得するとき、レート制限に当たったときに使う。
---

実行時に `gh` からトークンを渡す。コマンド文字列にトークンそのものを書かない:

```sh
NIX_CONFIG="access-tokens = github.com=$(gh auth token)" nix flake update
```

`gh` が未認証のときだけ、`gh auth login` を求める。
