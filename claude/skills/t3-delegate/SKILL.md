---
name: t3-delegate
description: 作業を、T3 Code の子タスクとして別のプロバイダやモデルに委譲する。ユーザーが委譲を求めたとき、T3 Code 内で使う。`codex` や `claude -p` へシェル実行する代わりに使う。
---

# T3 Code 内での委譲

T3 Code は自らのスレッドに `t3-code` MCP サーバーを注入し、
`t3-code:delegate_task` が別のプロバイダを、ユーザーが見守れる子スレッドとして
実行する。ツールの説明が正であり、ここではツールが暗黙のままにしている点を扱う。
ツールは遅延ロードされることがある：不在と決めつける前に、名前の挙がったツールを
試すこと。委譲が使えない場合は、ユーザーが求めていないのに CLI や別のプロバイダへ
切り替えるのではなく、その制約を報告する。

1. `t3-code:orchestrator_capabilities` を呼び、そのライブカタログからプロバイダと
   モデルを取る。常に `target.model` を渡すこと：渡さないとプロバイダは最新のもの
   ではなく、最初に提示されたモデルにフォールバックする。
   使用量の制限に近いと分かっているプロバイダは避ける。
2. 自己完結した `task` を書く：子はこの会話を一切見られないので、ファイル、争点と
   なっている判断、制約、答えの形を明記する。
3. `t3-code:delegate_task` を呼ぶ：
   - 読み取り専用のものには `interactionMode: "plan"` を使い、タスクの中でも
     「ファイルを編集しないこと」と言う。
   - capabilities で、継承される interaction モードと runtime モードを確認する。
     編集作業には編集可能な親が要る；承認プロンプトを避けるために権限を引き上げ
     ないこと。runtime の承認にはユーザーの介入が要る場合がある。
   - 未コミットの作業については共有チェックアウトを明示的に選ぶ；このリポジトリの
     既定は `worktree` で、最後のコミットから始まる。
   - 答えが次のステップの前提になるときは `mode: "wait"`、そうでなければ `"async"`
     にし、ポーリングするのではなく完了通知に起こしてもらう。
   - ラウンドごとに新しく安定した `clientRequestId` を使い、リトライで重複させない。
4. 次のラウンドでは、元のブリーフ、それまでの指摘、自分の応答を持って
   `delegate_task` を再び呼ぶ — `t3_thread_send` ではない。
5. T3 が返した子スレッドへのリンクをそのまま使う。

`hasPendingQuestion` については、`t3-code:t3_pending_request` で質問を読み、
`action: "respond"`、その `requestId`、子の `threadId`、`answers` で応答するか、
ユーザーに答えてもらう。これは runtime 権限を承認できない。
`waitTimedOut` の子はまだ実行中である：そのタスク ID を保持し、完了については
応答の `next` の指示に従う；ポーリングしたり重複を始めたりしない。

設計の背景：
https://github.com/pingdotgg/t3code/blob/main/docs/orchestration-v2/orchestrator-mcp-server.md
