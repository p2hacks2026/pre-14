# iOS（Xcode）セットアップ

アプリの表示名は「¡Charmicle!」（読みはチャミクル）。`project.yml` の `INFOPLIST_KEY_CFBundleDisplayName` で決めている。Bundle ID・ターゲット名・フォルダ名は `Pre14` のまま。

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
Signing & Capabilities で自分の Team を選び、実機で実行。未ログインなら匿名アカウントを作成し、既存ユーザーがあればそのUIDを再利用する。
`AuthenticationSession`は`EnvironmentObject`として画面に渡され、`uid`、`reusedExistingUser`、`isLoading`、`errorMessage`を参照できる。
アプリを終了して再起動し、`uid`が同じで`reusedExistingUser`が`true`になることを確認する。認証失敗時は`errorMessage`を表示し、`start()`で再試行できる。

push前に `git status` で `GoogleService-Info.plist` が含まれていないことを確認する。

## Firestoreデータ構造

アプリからは `Pre14/Repositories/FirestoreRepository.swift` を入口として使い、実処理はプロフィール・アルバム・写真ごとのRepositoryに分ける。
モデルとフィールド名を変更するときは、チーム全員でこの仕様を更新する。

```text
users/{uid}
  name: String
  iconURL: String | null
  publicID: String | null
  zodiacSign: String | null
  mbti: String | null
  location: String | null
  bio: String | null

publicIDs/{小文字にした publicID}
  uid: String

invites/{token}
  inviterUID: String
  createdAt: Timestamp
  expiresAt: Timestamp       // 作ってから7日
  usedByUID: String | null   // 受けた人。1つの招待を使えるのは1人だけ
  usedAt: Timestamp          // 受けたときだけ入る

albums/{pairKey}
  memberUIDs: [uid1, uid2]
  metAt: Timestamp
  firstPhotoID: String | null
  lastUpdatedAt: Timestamp | null

albums/{pairKey}/photos/{photoID}
  imagePath: String
  capturedAt: Timestamp
  takenBy: String
  isFirst: Bool
  goodPoints:
    <writerUID>: String // 1人につき1件、最大12文字
```

- 友達の追加は、AirDropで送る招待リンク `pre14://invite?token=XXXX`（`token` は `invites` のドキュメントID）。「My」の共有ボタンで招待を作り、iOS標準の共有シートから送る。AirDropにはリンクだけ、メッセージなどには誘い文つきで渡す（`InviteShareSource`）。受け取った側でリンクを開くと、`InviteRepository.accept` で招待を使い、`createOrGetAlbum` で2人のアルバムができる。そのあと「◯◯と交換しました」を約1.5秒出して、その友達のプロフィールを開く（Prototype v2。以前の「はじめましてカメラ」への移動はやめた）。URLスキーム `pre14` は `project.yml` の `info` で登録している（`Config/Pre14-Info.plist` は `xcodegen generate` が作る）。
- `pairKey`はUIDを昇順に並べ、各UIDをUTF-8バイト長付きで連結した文字列のSHA-256。2人の順序によらず同じIDになる。
- `users/{uid}`の`uid`はFirebase AuthのUID。画面表示用の`publicID`とは別で、公開IDは5〜20文字の英数字・ピリオド・アンダースコア・ハイフンを使い、大文字小文字は区別せず重複を判定する（表示は入力したまま）。Firestore予約形式の`__...__`は使用できない。
- `publicIDs/{publicID}`は小文字にそろえた公開IDからUIDを引くための対応表。公開IDの設定・変更はトランザクションで一意性を確保し、変更時に以前の公開IDを解放する。
- `zodiacSign`、`mbti`、`location`、`bio`は任意項目。所在地はGPSではなく、ユーザーが入力した地域名を保存する。
- 写真はFirebase Storageの`albums/{pairKey}/photos/{photoID}.jpg`に保存し、FirestoreにはダウンロードURLではなく`imagePath`を保存する。
- アイコン写真は長い辺512pxに縮めて、Firebase Storageの`users/{uid}/icon.jpg`に上書きで保存し、ダウンロードURLを`users/{uid}`の`iconURL`に入れる。アルバムの写真と同じく、`AppConfig.photoUploadEnabled`が`true`のときだけ上げる（`false`の間は端末内だけ）。
- `lastUpdatedAt`はアルバム作成時は`null`とし、写真登録時だけサーバー時刻に更新する。いいところの追加時は更新しない。
- 写真の複数投稿は、選択順の配列で`postPhotos`に渡す（1回につき最大499枚）。全画像のアップロード後、Firestoreトランザクションで写真群を登録し、`firstPhotoID`が未設定なら選択順の先頭を初回写真にする。同時投稿では先にトランザクションが確定した投稿群が初回になる。アップロードまたは登録に失敗した場合は、その投稿群を登録せず、アップロード済み画像の削除も試みる。
- カメラ撮影と写真ライブラリ選択のどちらも、JPEGデータと撮影日時を`postPhotos`へ渡す。同じFirestore登録処理を使う。
- はじめまして写真が初めて登録されるとき、`firstPhotoID`と`metAt`を同じトランザクションで設定し、`metAt`にはその写真の`capturedAt`を保存する。以降の写真投稿では`metAt`は変更しない。
- 写真の`takenBy`は撮影したアルバムメンバーのUID。`isFirst`は初回写真かどうか。
- `goodPoints`は書いた人のUIDをキーに、相手へのいいところを最大12文字で保存する。写真ごとに2人がそれぞれ1件ずつ追加でき、既存の自分の項目は上書きできない。
- 写真の`imagePath`は`albums/{pairKey}/photos/{photoID}.jpg`と一致させる。
- `photos`は撮影日時の降順、アルバムは`lastUpdatedAt`の降順で取得する。
## Firebaseセキュリティルールとテスト

ルールファイルとEmulatorテスト一式は`firebase/`に置き、ルートの`firebase.json`からルールを参照する。デプロイ前にFirebase CLIで対象プロジェクトを確認する。未認証アクセスとアルバム非メンバーの読み書きは拒否し、Firestoreのアルバム・写真は`memberUIDs`の2人だけがアクセスできる。写真はメンバーの読み取り・新規作成を許可し、追加の書き込みは`goodPoints`だけ許可する。ルールでは公開IDの形式、写真の`imagePath`、`takenBy`、`isFirst`、`goodPoints`（最大2件・各1〜12文字）を検証する。Storageのアルバム写真はJPEG形式・10 MiB以下、アイコンは本人のみ書き込み可能でJPEG形式・2 MiB未満に制限する。プロフィールは認証済みユーザーが読み取り、自分のプロフィールだけを書き込める。公開ID対応表は認証済みユーザーが個別取得できるが一覧取得はできない。

EmulatorでのルールテストはNode.jsとJavaが必要。リポジトリのルートで次を実行する。

```bash
npm --prefix firebase install
npm --prefix firebase run test:rules
```

テストはメンバー2人、第三者、未認証ユーザーについて、Firestoreのアルバム・写真とStorage画像を確認する。招待の作成・トークン取得・受け取り、未作成アルバムの確認、友達プロフィールとアイコンの読み込み、公開ID・いいところ・写真フィールドの入力チェックも含む。実Firebaseへ反映する場合は、意図したプロジェクトIDを確認したうえで実行する。

```bash
firebase deploy --only firestore:rules,storage --project <project-id>
```

## 5. 自分用のBundle IDで実機に入れる（別のApple IDの人）
同じBundle IDは別のApple IDのTeamでは登録できないので、自分専用のIDに変える。`project.pbxproj` は書き換えない。

1. `Config/Local.xcconfig.example` を `Config/Local.xcconfig` にコピーし、`PRODUCT_BUNDLE_IDENTIFIER` を自分用の値にする（例: `com.p2hacks2026.pre14.名前`）。`Local.xcconfig` はGitに入らない。
2. Firebaseコンソールの同じプロジェクトに、そのIDでiOSアプリを追加し、`GoogleService-Info.plist` をダウンロードして `Pre14/App/` に置く。
3. Google CloudのAPIキーの「アプリケーションの制限」に、そのIDを追加する。
4. Xcodeを開き直し、Signing & Capabilities で Bundle Identifier が自分用の値になっていることを確認して実機で実行する。

## ホーム v2（Figma Prototype v2「01 ホーム」）

- ホームは、上に自分のカード（押すとMy）、区切り線、「友達 N人」と友達カード（押すと友達との写真）、下に「カメラで撮る」。部品は `Pre14/DesignSystem/Components/` の `MyCard`・`FriendCard`・`AppButton(.outline)` を使う。
- 「カメラで撮る」は、カメラ（ライブラリなし）→ 写真の確認 → 誰と撮った？（友達を1人選ぶ）→ その友達との写真。
- ！¡の数は `Friend.found` / `Friend.foundBy`。いいところのデータ（`goodPoints`）ができるまでは0で、サンプルの友達だけ値が入っている。自分のカードの数は、友達ごとの数の合計。

## 友達のプロフィール v2（Figma Prototype v2「02 友達のページ」）

- アイコン・名前・@IDを中央に、「！ 見つけた N」「¡ 見つけられた N」の数、その下にもらった言葉の丸（`WordCluster`）。数は、この友達について数える：「¡ 見つけられた」は、この友達がもらった言葉の数（丸と同じ。ほかの友達からのものも含む）、「！ 見つけた」は、この友達が書いた言葉の累計（自分以外の相手に書いたものも含む）。各自が、自分が書いた言葉の累計を `users/{自分のUID}.foundCount` に保存して（`FriendsStore.syncFoundTotal`、数が変わって2秒あけて）、友達のプロフィールで読む。まだ保存していない友達は、自分に書いてくれた数（`Friend.foundBy`）を出す。ホームの友達カードの数も、同じ数（`FriendsStore.foundCount(of:)`・`foundByCount(of:)`）を出す。ホームの読み込みで、友達ごとにもらった言葉も読む（1分に1回まで）。右上の「…」から友達を削除する。リマインダー、所在地・星座・MBTI・一言は、v2でなくした。
- 言葉は、その友達がもらった言葉すべて（ほかの友達からのものも含む。写真は見えず、言葉だけ）。`users/{友達のUID}/receivedWords/{アルバムID}_{写真ID}` に、`word`・`fromUID`・`createdAt` を持つ。書いた本人が、同じアルバムの相手に向けて、写真の `goodPoints` に書いた言葉と同じものだけ、1回だけ足せる（ルールで確認）。読み取りは、認証済みのユーザーなら誰でもできる。書いた人の名前は、画面には出さない。
- 足すのは `ReceivedWordRepository.publish`（`FriendsStore.publishWord`）。言葉を書いたとき、写真を送ったとき、写真を読み込んだとき（これまでの言葉の補い）に呼ぶ。足し終えたものは端末に覚えて（`publishedWordIDs`）、2回目以降は何もしない。読むのは `FriendsStore.loadProfileWords`。読み込めるまでは、自分が書いた言葉だけを出す。サンプルの友達は `Friend.receivedWords`。数は `Friend.found` / `Friend.foundBy`（その友達との数）。
- ルールを変えたので、`firebase deploy --only firestore:rules --project pre-14` で公開するまで、言葉は足せない（読み込みは、空になるだけ）。
- 友達の削除は、いまは「この端末で非表示」（Firestoreのアルバムは消さない。再び招待を受けると戻る）。

## 写真の確認でいいところを書く（Figma 17・17b・17c）

- 撮ったあとの「写真の確認」に、相手のいいところを書く欄（12文字まで・カウンター付き）を出す。書くと写真の左下に「！ やさしい」と重なり、書くまで「完了」は押せない。
- ホームの「カメラで撮る」は、カメラ → 写真の確認 → 誰と撮った？。友達のページの＋は、友達が決まっているので「誰と撮った？」を出さない（Figma 17c）。どちらも `PhotoWordFlow`（`MeetingFlowView.swift`）。写真の入手はカメラだけで、ライブラリは出さない。「はじめまして」の枠は、友達のページから撮るとき（その友達との写真が0枚の間）だけ出す。ホームから撮るときは、相手がまだ決まっていないので、枠は出さない。
- 書いた言葉は `AlbumPhoto.word` に入り、`Friend.found`（！の数）が1増える。どちらも端末内だけで、相手には届かない（`goodPoints` の形がNotionで決まったら置き換える）。
- 招待後の「はじめましてカメラ」とアイコン写真の変更は、これまでどおり（言葉の欄なし）。

## 写真といいところの送信・読み込み
- 撮った写真は、「完了」でStorage（`albums/{album}/photos/{id}.jpg`）に上げ、`photos` に登録する。書いたいいところは `goodPoints[自分のUID]`（12文字まで）に入る。
- アルバムを開いたとき、ホームを読み込み直したときに、`photos` を読み、端末にない写真をStorageから落とす。相手が書いた言葉は `friendWord` になる。
- 送れなかったときは「送れませんでした」と出す。Storage（Blazeプラン）の作成とルールの公開が済んでいる必要がある（`firebase deploy --only firestore:rules,storage`）。

## 自分の写真一覧（Figma 03b）

- Myの「¡ 見つけられた N　一覧 ›」から開く。友達が自分のいいところを書いてくれた写真（`AlbumPhoto.friendWord` がある写真）を、全部の友達から集めて、新しい順に3列で並べる。写真の左下に友達の言葉（`WordChip`）、下に日付。上に「N枚」。写真を押すと、写真の詳細（その友達との写真の中を前後にめくれる）へ。
- 言葉は、アルバムを読み込んだあとに入る（`FriendsStore.loadPhotos`）。サンプルの友達には、見た目確認用に1枚おきに入れてある。
- Myは、まだ旧版の見た目。「一覧 ›」の行は、My v2（！¡の数と言葉の丸）ができたら、そちらの見出しに置き換える。

## 写真を削除の確認（Figma 26）

- 写真の詳細の「…」→「写真を削除」で、画面の真ん中に確認ダイアログを出す（旧：標準のアラート）。後ろを暗くし（`Color.dim`）、「削除」（赤い文字）と「キャンセル」（アクセントの縁）を縦に並べる。暗い部分を押すと閉じる。
- ダイアログは `appConfirmDialog(isPresented:title:message:onConfirm:)`（`SheetStyle.swift`）。友達の削除（Figma 27）にも、同じ部品が使える（いまは標準のアラートのまま）。
- 削除は、いまは「この端末で非表示」だけ（`FriendsStore.deletePhoto`）。Firestore／Storageの写真は消えず、相手の端末にも残る。ダイアログの文（「元には戻せません」）はFigmaのまま。実際に消すには、ルール（`photos` の `delete`）と、だれが消せるかの決めが要る。

## 友達のアイコン写真
- 相手のプロフィール（`users/{uid}.iconURL`）にアイコンがあれば、Storageの `users/{uid}/icon.jpg` から読み込んで、友達の `Avatar` に出す（友達と交換の表示・ホームの友達カード・友達との写真のヘッダー・友達のプロフィール・「誰と撮った？」）。アイコンがない・読めないときは、これまでどおり頭文字を出す。
- 読み込んだ写真は、端末のキャッシュ（`Caches/friend-icons/{uid}.jpg`）に保存し、同じ `iconURL` のあいだは再ダウンロードしない。相手がアイコンを変えると `iconURL` が変わるので、次にホームを読み込んだときに取り直す。
- Storageのルールは、`users/{uid}/icon.jpg` をログイン済みなら読めるので、変更なし。

## 招待した側にも、交換した友達が出る
- これまでは、招待した側の友達の一覧は、ホームを開いたとき・アプリが前面に戻ったとき・引っ張って更新したときだけ読み直していた。そのため、AirDropで招待を送って、相手が使っても、招待した側の画面に友達が出なかった。
- いまは、自分が入っているアルバム（`albums` の `memberUIDs` に自分のUIDを含むもの）を見張って、新しいアルバムが増えたときに、一覧を読み直す。最初の読み込みと、写真の追加でアルバムが更新されたときは、読み直さない。
- ルールの変更はない（`albums` の一覧は、自分が入っているものだけ読める）。

## ホームのロゴ
- ホーム上部の「¡Charmicle!」の文字を、ロゴの画像（`Assets.xcassets/Logo.imageset`）に置き換えた。高さは40で、左に寄せて置く。
- ロゴは、地が透明な画像（Figmaから書き出したもの）を使う。クリーム色の文字の版を、ダーク用（`LogoDark.png`）にして、ライト用（`Logo.png`）は、そのクリーム色の文字を、紺（アプリの文字色に近い色）に、塗り替えて作った。アセットの「ダークの外観」で、モードに合わせて、出し分けている。「¡」と「!」の赤は、どちらも同じ。
- ライト用の画像は、ダーク用から計算で作ったので、縁の細かい陰影が、デザイナーの意図と違う場合がある。Figmaで、ライト用を書き出したものがあれば、`Logo.png` を差し替える（ファイル名を同じにすれば、反映される）。
