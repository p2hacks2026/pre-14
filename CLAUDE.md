# CLAUDE.md

## Commitメッセージの形式
日本語で書く。次のいずれかの形式にする。

- 追加: `Add 機能名` または `機能名を追加`（例: `Add docs about Branch`、`時刻表示オプションを追加`）
- 更新: `Update 対象` または `対象を更新`（例: `Update CLAUDE.md`、`READMEを更新`）
- 修正: `Fix 問題` または `問題を修正`（例: `Fix map search issue`、`検索できない問題を修正`）
- リファクタリング: `Refactor 対象` または `対象をリファクタリング`（例: `Refactor Timetable`、`Timetableをリファクタリング`）

## iOSプロジェクトの注意
- セットアップ手順は `SETUP_IOS.md` を参照する。
- `GoogleService-Info.plist` はコミットしない（`.gitignore` 済み）。メンバーへは直接渡す。
- `Package.resolved` はコミットして、Firebase SDKの版をそろえる。
- Xcodeプロジェクトは `project.yml` から `xcodegen generate` で生成する。ファイルを追加・削除したら再生成する。
- Bundle IDは `Config/Shared.xcconfig` が共通の値。自分用の上書きは `Config/Local.xcconfig`（Gitに入れない）に書き、`project.pbxproj` や `project.yml` には書かない。

## ブランチとPR
- 運用は `CONTRIBUTING.md` を参照する。`main` へ直接pushしない。
- PRは `.github/pull_request_template.md` の項目に沿って書く。
- UIに差分があるPRは、変更前後のスクリーンショットを説明に載せる。Claudeはシミュレーターや実機の画面を撮れないので、スクリーンショット欄を残したまま、人に貼ってもらうよう伝える。
