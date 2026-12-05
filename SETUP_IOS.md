# iOS（Xcode）セットアップ

Macで1回だけ行う。

1. Xcode（15以上）をインストール
2. `brew install xcodegen`
3. リポジトリ直下で `xcodegen generate` → `Pre14.xcodeproj` が生成される（Gitには入れない）
4. Firebaseコンソールで iOS アプリを登録し、`GoogleService-Info.plist` を `Pre14/` に置く
   - Bundle ID は `project.yml` の `PRODUCT_BUNDLE_IDENTIFIER` と一致させる（違う場合は `project.yml` を直す）
   - plistがないと起動時に `FirebaseApp.configure()` でクラッシュする
5. `Pre14.xcodeproj` を開き、Signing & Capabilities で自分の Team を選ぶ
6. 実機を選んで実行 → 「匿名ログインで接続確認」を押して `Firebase: OK` と出れば完了
   （Firebase側でAuthenticationの匿名ログインを有効にしておく）

Firebase SDK は Swift Package Manager（`project.yml` の `packages`）で追加される。初回はパッケージ解決に数分かかる。
ファイルを追加・削除したら `xcodegen generate` をやり直す。
