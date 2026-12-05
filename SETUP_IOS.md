# iOS（Xcode）セットアップ

## 1. Firebase側（Macがない人でも可）
[Firebaseコンソール](https://console.firebase.google.com/)で行う。利用規約の同意・支払い情報は本人が入力する。
1. プロジェクトを作成
2. 「iOSアプリを追加」で、Xcodeの Bundle Identifier と同じ値を登録（共通の値は `Config/Shared.xcconfig` の `PRODUCT_BUNDLE_IDENTIFIER`、現在は `com.p2hacks2026.pre14`）
3. `GoogleService-Info.plist` をダウンロード
4. Authentication で「匿名」を有効化
5. Firestore と Storage を作成（StorageはBlazeプランが必要）

## 2. Xcodeプロジェクトの生成（Mac・最初の1人だけ）
```bash
brew install xcodegen
xcodegen generate
```
`project.yml` に Firebase iOS SDK（FirebaseAuth / FirebaseFirestore / FirebaseStorage）のSwiftPM依存が入っている。
Xcodeで開いてパッケージを解決したら、**`Pre14.xcodeproj` と `Package.resolved`
（`Pre14.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`）をコミットしてpush**する（版をそろえるため）。
2人目以降は `git pull` して `.xcodeproj` を開くだけ。

## 3. 設定ファイル
`GoogleService-Info.plist` を `Pre14/App/Pre14App.swift` と同じフォルダ（`Pre14/App/`）にドラッグし、ターゲットにチェックを入れる。
名前に `(1)` などが付いていたら直す。plistを置いたあとは `xcodegen generate` をやり直す（Xcodeへドラッグした場合は不要）。
plistがない状態でもビルドは通る（起動すると `FirebaseApp.configure()` でクラッシュする）。**plistはコミットしない**（`.gitignore` 済み）。他のメンバーへは直接渡し、各自が同じ場所に置く。

## 4. 実行・確認
Signing & Capabilities で自分の Team を選び、実機で実行。Xcodeのコンソールに「Firebase接続成功」が出れば完了。
（確認できるのはAuthまで。FirestoreとStorageは実装時に読み書きを試す）

push前に `git status` で `GoogleService-Info.plist` が含まれていないことを確認する。

## 5. 自分用のBundle IDで実機に入れる（別のApple IDの人）
同じBundle IDは別のApple IDのTeamでは登録できないので、自分専用のIDに変える。`project.pbxproj` は書き換えない。

1. `Config/Local.xcconfig.example` を `Config/Local.xcconfig` にコピーし、`PRODUCT_BUNDLE_IDENTIFIER` を自分用の値にする（例: `com.p2hacks2026.pre14.名前`）。`Local.xcconfig` はGitに入らない。
2. Firebaseコンソールの同じプロジェクトに、そのIDでiOSアプリを追加し、`GoogleService-Info.plist` をダウンロードして `Pre14/App/` に置く。
3. Google CloudのAPIキーの「アプリケーションの制限」に、そのIDを追加する。
4. Xcodeを開き直し、Signing & Capabilities で Bundle Identifier が自分用の値になっていることを確認して実機で実行する。
