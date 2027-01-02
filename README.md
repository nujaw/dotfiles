# dotfiles

home-manager 構成。複数 PC で同じ CLI ツールと設定を再現するためのもの。
土台は ryoppippi/dotfiles から Mac アプリと自作アプリを除いた構成（2026-12-15 開始）。

## 新しい PC での再現手順

前提: このリポジトリは `~/dotfiles` に clone する（エージェント設定などの直接リンクがこの場所を前提にしている）。

1. zsh を入れてから、Nix を導入する（Determinate Systems インストーラ）。zsh を後から入れると、Nix が書いた `/etc/zsh/zshrc` を上書きするか聞かれ、上書きすると zsh で `nix` が見つからなくなる
   ```
   sudo apt-get update && sudo apt-get install -y zsh
   curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install
   ```
2. このリポジトリを `~/dotfiles` に clone する(自分用に使うなら、先に GitHub で fork してそれを clone する)。本人以外は、適用の前に [personal/ を自分のものに書き換える](#別の人が使うとき)
3. hosts/ にその PC 用のファイルを追加し、flake.nix の homeConfigurations に登録する
4. 適用する（ユーザー名を環境変数から取るため --impure が必要）
   ```
   cd ~/dotfiles
   nix run home-manager/master -- switch --impure --flake .#wsl
   ```
5. zsh をログインシェルにする(zsh の設定は手順4でできている)。次のログインから有効になる(WSL はターミナルを開き直す)
   ```
   chsh -s /usr/bin/zsh
   ```
6. このリポジトリにも push 前の検証を入れる(`~/.local/bin` が PATH に入る、ログインし直した後に実行する)
   ```
   agent-init-repo ~/dotfiles
   ```
7. mise 本体を導入し、AI ツール（claude / agy / omp）を入れる
   ```
   curl https://mise.run | sh
   mise install
   ```
   設定ファイル `~/.config/mise/config.toml` は手順4でリンク済み。
8. 認証を通す（鍵やトークンはこのリポジトリに入れていない）
   ```
   gh auth login
   claude   # 初回起動でログイン
   ```
9. C++ プロジェクトをビルドする PC では、ビルド系を apt で入れる（Qt 6 / CMake / Ninja / C++ コンパイラ。`.clang-tidy` を使うリポジトリがあれば clang-tidy も）

## 別の人が使うとき

個人の設定は `personal/` にだけある。適用(手順4)の前に、ひな形と入れ替える。

1. 今の `personal/` を消してひな形をコピーする
   ```
   cd ~/dotfiles
   rm -r personal
   cp -r personal.example personal
   ```
2. 次の3つを自分のものに書き換える
   - `personal/git-user.nix`: git の名前とメール
   - `personal/rules.md`: エージェントに伝える名前と、自分の規則。使わない節は消す
   - `personal/private-words`: `personal/` の外に書きたくない名前(1行に1語)。`scripts/verify.sh` が検査する
3. `git add personal` する(flake は git が追跡するファイルだけを読む)。手順4と9まで終えたら、`bash scripts/verify.sh` で確かめる

`claude/settings.json` はモデル、テーマ、危険なモードの確認を省く設定(`skipDangerousModePermissionPrompt`)を含む。自分の好みに合わせて見直す。

## 管理範囲

- Nix 管理: 安定した CLI ツール群と、git / delta / starship / zsh / direnv / lazygit / gh の設定（home/common.nix）
- 個人設定: `personal/`(git の名前とメール、個人の規則)。規則は `agents/shared/personal` のリンク経由で読まれる
- 直接リンク管理: Claude Code のエージェント設定（claude/、agents/shared/）、LazyVim 設定（nvim/）、mise 設定（mise/config.toml）。編集は再適用なしで即反映。settings.json と lazy-lock.json はツール側が書き換えるので、たまに差分が出る
- T3 Code 設定: 宣言した2項目（idleCompaction / removeAgentCreditsOnMerge）だけ、適用時に `~/.t3/userdata/settings.json` へマージする。画面側（Windows アプリ）の設定は管理外
- mise 管理: claude / agy / omp（更新が速い AI ツール。バージョンは latest で固定していない）
- apt 管理: C++ プロジェクトのビルド系（Qt / CMake / Ninja / コンパイラ / clang-tidy）
- 管理外: Windows 側、認証情報・SSH 鍵

## /auto-dev（大きく頼んで PR まで）

ゴールを渡すと、合格条件をすべて満たすまで、分担・実装・検証・コミットを自分で繰り返す。

1. リポジトリごとに 1 回（clone ごと）、準備する。`AGENTS.md`・`CLAUDE.md`・`scripts/verify.sh` は無いときだけ作る。
   `verify.sh` は C++（CMake）・Rust・Python・TypeScript/JavaScript に対応し、複数あれば全部を検証する。
   テストが 1 つも無ければ不合格になる（TypeScript/JavaScript は、使うテストツールによる）。
   C++ の通常ビルドは、`CMakeLists.txt` がビルド種別を決めていなければ RelWithDebInfo にする(`NDEBUG` が付くので `assert()` は働かない)。並列数はコア数まで。
   C++ は、ASan / UBSan 付きのビルドとテストも `build-san/` で行い、`.clang-tidy` があるリポジトリでは clang-tidy も実行する（警告も不合格）。
   `.gitignore` には `build/` と `build-san/` を入れる。すでにある `verify.sh` は書き換えないので、この内容にしたいときは消してから実行する
   ワークフローが無ければ、PR ごとに `verify.sh` を動かす `.github/workflows/verify.yml` も作る
   ```
   agent-init-repo ~/path/to/repo
   ```
2. T3 Code で Claude sonnet（設計が難しい依頼は opus）、権限 Auto のスレッドを立て、ゴールと確かめ方を渡す。手順は書かない
   ```
   /auto-dev 穴のある形状に対応して。代表形状すべてで反転要素 0、既存テストも通れば完了
   ```
   `/auto-dev 〇〇のソフトを作ってみたい` のようなあいまいな依頼でもよい。最初に 1 回だけ質問があり、最小版の案に OK を出すと走り始める。
   計算方法・データ形式・公開 API を変える依頼で、変更内容か合格条件が書かれていないときも、先に確認がある
3. 中断したら `/auto-dev 続き` で再開する。別のスレッドからでもよい

- 計画と進み具合は、対象リポジトリの `.auto-dev/*.md` にある（コミットされない）。途中で書き換えれば方針を変えられる
- `状態: 進行中` の間は、`claude/settings.json` の Stop フック（`agents/hooks/auto-dev-loop.sh`）が終了を差し戻す。止めたいときは `要判断` に書き換える
- 進みが無い差し戻しが続くか、30 回（`AUTO_DEV_MAX_LOOPS`）に達すると自動で止まる
- 担当モデルは `claude/skills/auto-dev/roles.md` で替える
- `agents/git-hooks/pre-push` が push 前に `scripts/verify.sh` を実行し、失敗なら止める。main への直接 push は端末の前の人だけができる
- 合否の基準（テスト、`verify.sh`、CI）に触れた push では、`pre-push` が「要確認」の一覧を出す
- `agents/hooks/block-no-verify.sh` が、Claude Code による検証フックの迂回を止める: `--no-verify` 付きの push と commit、`git commit -n`(`-anm` のようにまとめた形も)、`core.hooksPath` の変更、`.git/hooks/pre-push` の削除や置き換え。`bash -c`、別のスクリプト、シェル変数、他の言語の 1 行コードを経由する形は見ない
- 結果は `~/.local/state/auto-dev/log.tsv` に 1 行ずつ残る。一発で承認できたかは、最後の列に手で書く
- 人が端末から打つときや別のツールでは、フックを `--no-verify` で飛ばせる。GitHub のブランチ保護を使えるリポジトリでは併用すると堅い（この dotfiles 自体はブランチ保護なしだが、変更はブランチで作り、PR でマージする）

## 更新

```
cd ~/dotfiles
nix flake update
home-manager switch --impure --flake .#wsl
```

更新したら flake.lock の変更をブランチで commit して PR でマージしておくと、他の PC でも同じバージョンになる。

## この dotfiles の検証

```
bash scripts/verify.sh
```

nix、jq、cmake、g++ が要る(「新しい PC での再現手順」の 4 と 9 で入る)。
シェルの構文検査と shellcheck、フックのテスト、Nix 設定の評価を行う。PR と main への push では、GitHub Actions が同じものを走らせる。

## ライセンス・出典

claude/skills/ の大半と agents/shared/ のフラグメントは [ryoppippi/dotfiles](https://github.com/ryoppippi/dotfiles)（MIT License, Copyright (c) 2022 Ryotaro "Justin" Kimura）由来です。この環境に合わせて改変しています。ライセンス全文は agents/LICENSE-ryoppippi にあります。
