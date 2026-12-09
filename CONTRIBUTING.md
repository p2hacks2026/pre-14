# 開発の進め方（ブランチ運用）

## 基本ルール
- `main` へ直接pushしない。必ずPRを通す。
- 1つの機能・画面につき、1つのブランチを作る。
- ブランチ名は `feature/画面名や機能名`（例: `feature/home`、`feature/qr-add-friend`）。直しは `fix/内容`。
- 作業を始める前に `git pull` で `main` を最新にしてからブランチを作る。
- 1つのPRは小さく保ち、できるだけ早くマージする（`project.pbxproj` のコンフリクトを避けるため）。

## 流れ
1. `main` を最新にして、ブランチを作る
2. 作業して、こまめにコミットする（メッセージは下の「コミットメッセージの形式」）
3. pushして、PRを作る（テンプレートの項目を埋める）
4. 確認してもらい、`main` にマージする
5. マージしたブランチは削除する

## コミットメッセージの形式
日本語で書く。次のいずれかの形式にする。

- 追加: `Add 機能名` または `機能名を追加`（例: `Add docs about Branch`、`時刻表示オプションを追加`）
- 更新: `Update 対象` または `対象を更新`（例: `Update CLAUDE.md`、`READMEを更新`）
- 修正: `Fix 問題` または `問題を修正`（例: `Fix map search issue`、`検索できない問題を修正`）
- リファクタリング: `Refactor 対象` または `対象をリファクタリング`（例: `Refactor Timetable`、`Timetableをリファクタリング`）

## PRに書くこと
- 何を変えたか、どう確認したか。
- **UIに差分がある場合は、変更後（あれば変更前も）のスクリーンショットを載せる。** シミュレーターか実機の画面を撮って、PRの説明に貼る。
- 実機でしか確認できないこと（カメラ、QR読み取りなど）は、実機で確認したかを書く。

## デザインシステムの使い方
色・文字・余白・角丸は、Figmaで決めたトークンを `Pre14/DesignSystem/` に名前つきでまとめてある。画面のコードでは値を直接書かず、この名前を使う。

- **色**：`Color.base`・`.textMain`・`.accent` など（`AppColors.swift`）。値は `Assets.xcassets` にあり、Light／Darkで自動で切り替わる。`Color(hex:)`・`Color.white` などは使わない。
- **文字**：`.textStyle(.titleLarge)` など（`AppTextStyle`）。フォントと行間がまとめてつく。`.font(.system(size:))` や `.font(.headline)` は使わない。
- **余白**：`Spacing.s4`〜`s40`（4pt刻み）、画面の左右は `Spacing.screen`、要素の間は `Spacing.gap`（`AppLayout.swift`）。
- **角丸**：`Radius.photo`・`.md`・`.card` など。丸は `Circle()`、カプセルは `Capsule()`。
- **アイコン**：SF Symbolsだけを使い、`Image(icon:)` と `.iconStyle(_:)` で太さと大きさをそろえる（`AppIcon.swift`）。
- **部品**：ボタンやカードは `Pre14/DesignSystem/Components/` の共通部品を使う。見本は `ComponentsPreview` と `DesignTokensPreview` のプレビューで見られる。

### 古い書き方からの置き換え
`Views/Theme.swift` の色はダーク固定の仮の値で、画面の置き換えが終わったら消す。新しく書くコードでは使わない。

| 古い | 新しい |
|---|---|
| `Color.appBase` | `Color.base` |
| `Color.appText` | `Color.textMain` |
| `Color.appTextSub` | `Color.textSub` |
| `Color.appAccent` / `.appAccentPressed` / `.appOnAccent` | `Color.accent` / `.accentPressed` / `.onAccent` |
| `Color.appGlass` / `.appGlassStrong` / `.appGlassStroke` | `Color.glass` / `.glassStrong` / `.glassStroke` |
| `Color.appDanger` | `Color.danger` |
| `Color.appGlowCyan` / `.appGlowCoral` / `.appGlowMilk` | `Color.glowCyan` / `.glowCoral` / `.glowMilk` |
| `Color.appDeep`、シートの `#1B2A47` | トークンにない。Figmaで決めてから足す |
| `.font(.system(size: 34, weight: .bold))` | `.textStyle(.titleLarge)` |
| `.font(.system(size: 28, weight: .bold))` | `.textStyle(.titleMedium)` |
| `.font(.system(size: 20, weight: .bold))` | `.textStyle(.titleSmall)` |
| `.font(.system(size: 17, weight: .bold))` | `.textStyle(.headline)` |
| `.font(.system(size: 15))` ／ `weight: .medium` | `.textStyle(.body)` ／ `.textStyle(.bodyEmphasis)` |
| `.font(.system(size: 13))` ／ `weight: .bold` | `.textStyle(.callout)` ／ `.textStyle(.label)` |
| `.font(.system(size: 12))` ／ 数字・日付 | `.textStyle(.caption)` ／ `.textStyle(.number)` |
| `.font(.system(size: 11))` | `.textStyle(.captionSmall)` |
| `.padding(20)` / `spacing: 12` | `.padding(Spacing.screen)` / `spacing: Spacing.gap` |
| `cornerRadius: 16` | `cornerRadius: Radius.md` |

10・14・18 など4pt刻みにない余白や、上の表にない文字の大きさは、近いトークンに寄せる。どうしても合わないときは、勝手に数字を足さず、Figmaを直してからトークンに足す。

### 直書きのチェック
`scripts/check-design-tokens.sh` で、画面のコードに残っている直書きを一覧にできる（ファイルを渡すとそのファイルだけ調べる）。PRを出すとGitHub Actionsでも同じチェックが動き、結果がSummaryに出る。今は画面の置き換えの途中なので、見つかっても失敗にはしない。画像の加工など、どうしても直書きが必要な行は、行末に `// design-ok: 理由` と書くと数えない。

## コミットしてはいけないもの
- `GoogleService-Info.plist`（メンバーへは直接渡す）
- `Config/Local.xcconfig`（自分用のBundle ID）
- 自分のTeamやBundle IDに書き換えた `project.pbxproj`
- GitHubのWeb画面からのアップロードは `.gitignore` が効かないので、plistなどをドラッグしない。

## Xcodeプロジェクトを変えるとき
- ファイルを追加・削除したら `xcodegen generate` をやり直し、`Pre14.xcodeproj` も一緒にコミットする。
- `Package.resolved` はコミットして、Firebase SDKの版をそろえる。
- Bundle IDは `Config/Shared.xcconfig` が共通の値。自分用の上書きは `Config/Local.xcconfig`（Gitに入れない）に書き、`project.pbxproj` や `project.yml` には書かない。
- セットアップは `SETUP_IOS.md` を参照する。
