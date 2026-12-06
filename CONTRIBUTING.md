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
