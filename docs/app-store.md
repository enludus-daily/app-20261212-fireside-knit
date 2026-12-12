# App Store 提出の準備

> 名前・説明・キーワードなどの正本は `docs/app-store.json`（`.github/workflows/asc.yml` の metadata が App Store Connect に API で入れる）。ここは審査の危険と、本人がすることの記録。

| 項目 | 内容 |
|---|---|
| Bundle ID | com.enludus.daily.034 |
| アプリ名 | だんろの編みもの / Fireside Knit（AI が決めた。本人の許可 2026-11-04） |
| サポート URL | https://github.com/enludus-daily/app-20261212-fireside-knit/issues |
| プライバシーポリシー URL | https://github.com/enludus-daily/app-20261212-fireside-knit/blob/main/PRIVACY.md |
| 年齢区分の答え | すべて「なし」の想定（暴力・流血・ギャンブル・Web 閲覧・生成 AI・ユーザー間のやりとりなし）。4+ の想定。入力は本人 |
| 輸出コンプライアンス | `ITSAppUsesNonExemptEncryption = NO`（標準の暗号だけ。ビルドの答えは asc が NO で入れる） |

## 審査の危険

- 4.3(b) の種類に当たらない理由：効果音・単純なタイマーなどではなく、判定（±40/90ms）・3 つの編み方・穴とほつれの決まりを持つリズムゲーム。前の毎日のアプリ（刺繍のノノグラム・はちの巣の防衛など）とは遊びも見た目も違う
- 既存のアプリとの意味のある違い：拍のずれが「模様の穴」として服に残り、棚に並ぶ。模様の色替えがそのまま譜面になる
- 長く使える価値（4.2）：今夜の一曲（全員同じ）・30 曲 × 3 段・続けて編んだ日・冬服の棚
- 他社の名前・商標・見た目を使っていないか：名前・説明・キーワードに他社の名前・商標を入れていない。曲・効果音はアプリの中で合成、絵はすべて自作の Canvas
- Apple Intelligence：使わない

## 収益の道筋（本人が選ぶ）

- 買い切りの Pro ¥480（`com.enludus.daily.034.pro`、StoreKit 2・家族共有）。曲 10 → 30・練習・毛糸の色 3 → 8
- 理由と勝算の表：README の「課金」。広告は入れない

## App プライバシーの答え（下書き。申告は本人。公開 API がない）

- データの収集：**なし**（根拠：通信しない、解析・広告 SDK なし、保存は端末の UserDefaults だけ。音はアプリの中で合成し、マイクは使わない）
- トラッキング：なし
- Privacy manifest：`App/Resources/PrivacyInfo.xcprivacy`（UserDefaults: CA92.1）

## スクリーンショット

CI の artifact `screenshots`（iPhone Duo のシミュレータ）。足りない画面は本人と相談。

## 本人がすること

- [ ] App プライバシーを申告する（API がない）
- [ ] 年齢区分を答える
- [ ] TestFlight で動作を確かめる（内部テストのグループ `daily-internal` に自動で配信される）
- [ ] スクリーンショットを確かめる
- [ ] 審査に提出する
