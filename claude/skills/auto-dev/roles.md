# 役割とモデルの割り当て

司令官は、スレッドや会話を始めるときに nujaw が選ぶ（推奨: Claude sonnet。設計が難しい依頼だけ opus）。残りはこの表で振る。

| 役割 | 担当 | 使えないときの代わり |
|---|---|---|
| 調査 | Claude / haiku | Claude / sonnet |
| 実装 | Claude / sonnet | Claude / opus |
| 区切りの検証 | Claude / sonnet | Claude / opus |
| 全体の検証（最後に1回） | Claude / opus | Claude / sonnet |
| 別視点 | Claude / sonnet | Claude / opus |

別視点を別のベンダーにするときは、行を差し替える。

    | 別視点 | Codex / 既定のモデル | Claude / sonnet |
