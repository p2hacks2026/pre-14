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
Signing & Capabilities で自分の Team を選び、実機で実行。未ログインなら匿名アカウントを作成し、既存ユーザーがあればそのUIDを再利用する。
`AuthenticationSession`は`EnvironmentObject`として画面に渡され、`uid`、`reusedExistingUser`、`isLoading`、`errorMessage`を参照できる。
アプリを終了して再起動し、`uid`が同じで`reusedExistingUser`が`true`になることを確認する。認証失敗時は`errorMessage`を表示し、`start()`で再試行できる。

push前に `git status` で `GoogleService-Info.plist` が含まれていないことを確認する。

## Firestoreデータ構造

アプリからは `Pre14/Repositories/FirestoreRepository.swift` を入口として使い、実処理はプロフィール・アルバム・写真・コメントごとのRepositoryに分ける。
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

publicIDs/{publicID}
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
  postedAt: Timestamp
  postedByUID: String
  isFirstMeeting: Bool

albums/{pairKey}/photos/{photoID}/comments/{commentID}
  postedByUID: String
  text: String
  postedAt: Timestamp
```

- 友達の追加は、AirDropで送る招待リンク `pre14://invite?token=XXXX`（`token` は `invites` のドキュメントID）。「My」の共有ボタンで招待を作り、iOS標準の共有シートから送る。AirDropにはリンクだけ、メッセージなどには誘い文つきで渡す（`InviteShareSource`）。受け取った側でリンクを開くと、`InviteRepository.accept` で招待を使い、`createOrGetAlbum` で2人のアルバムができ、「はじめましてカメラ」に進む。URLスキーム `pre14` は `project.yml` の `info` で登録している（`Config/Pre14-Info.plist` は `xcodegen generate` が作る）。
- `pairKey`はUIDを昇順に並べ、各UIDをUTF-8バイト長付きで連結した文字列のSHA-256。2人の順序によらず同じIDになる。
- `users/{uid}`の`uid`はFirebase AuthのUID。画面表示用の`publicID`とは別で、公開IDは5〜20文字の英数字・ピリオド・アンダースコア・ハイフンを使い、大文字小文字を区別する。Firestore予約形式の`__...__`は使用できない。
- `publicIDs/{publicID}`は公開IDからUIDを引くための対応表。公開IDの設定・変更はトランザクションで一意性を確保し、変更時に以前の公開IDを解放する。
- `zodiacSign`、`mbti`、`location`、`bio`は任意項目。所在地はGPSではなく、ユーザーが入力した地域名を保存する。
- 写真はFirebase Storageの`albums/{pairKey}/photos/{photoID}.jpg`に保存し、FirestoreにはダウンロードURLではなく`imagePath`を保存する。
- アイコン写真は長い辺512pxに縮めて、Firebase Storageの`users/{uid}/icon.jpg`に上書きで保存し、ダウンロードURLを`users/{uid}`の`iconURL`に入れる。アルバムの写真と同じく、`AppConfig.photoUploadEnabled`が`true`のときだけ上げる（`false`の間は端末内だけ）。
- `lastUpdatedAt`はアルバム作成時は`null`とし、写真登録時だけサーバー時刻に更新する。コメント投稿時は更新しない。
- 写真の複数投稿は、選択順の配列で`postPhotos`に渡す（1回につき最大499枚）。全画像のアップロード後、Firestoreトランザクションで写真群を登録し、`firstPhotoID`が未設定なら選択順の先頭を初回写真にする。同時投稿では先にトランザクションが確定した投稿群が初回になる。アップロードまたは登録に失敗した場合は、その投稿群を登録せず、アップロード済み画像の削除も試みる。
- カメラ撮影と写真ライブラリ選択のどちらも、JPEGデータと撮影日時を`postPhotos`へ渡す。同じFirestore登録処理を使う。
- `photos`は撮影日時の降順、`comments`は投稿日時の昇順、アルバムは`lastUpdatedAt`の降順で取得する。
- 「はじめましての1枚」を登録するとき、`albums/{pairKey}` の `metAt`（出会った日時）を、その写真の撮影日時に更新する（初回写真が決まるときだけ）。
- アルバムを開くときは、`photos` を読み、端末にまだ無い写真（相手が撮った写真や、再起動後の自分の写真）をStorageから読み込む。どちらも `AppConfig.photoUploadEnabled` が true のときだけ動く。
- 写真を消すと、いまは端末内だけ消える（読み込み直しても戻らないよう、この端末で非表示にする）。Firestore／Storageからの削除は未実装。
- Firestoreのルールの案を `firebase/firestore.rules`、Storageのルールの案を `firebase/storage.rules` に置いた（コンソールに貼って使う。自動では反映されない）。クライアント側のUID確認だけではデータを保護できないため、実データを使う前にFirebaseコンソールでルールを設定する。

## 5. 自分用のBundle IDで実機に入れる（別のApple IDの人）
同じBundle IDは別のApple IDのTeamでは登録できないので、自分専用のIDに変える。`project.pbxproj` は書き換えない。

1. `Config/Local.xcconfig.example` を `Config/Local.xcconfig` にコピーし、`PRODUCT_BUNDLE_IDENTIFIER` を自分用の値にする（例: `com.p2hacks2026.pre14.名前`）。`Local.xcconfig` はGitに入らない。
2. Firebaseコンソールの同じプロジェクトに、そのIDでiOSアプリを追加し、`GoogleService-Info.plist` をダウンロードして `Pre14/App/` に置く。
3. Google CloudのAPIキーの「アプリケーションの制限」に、そのIDを追加する。
4. Xcodeを開き直し、Signing & Capabilities で Bundle Identifier が自分用の値になっていることを確認して実機で実行する。

## いいところ発見（新コンセプト）

- 友達のいいところを見つけたら、写真を撮ってひと言を添えて送る。ホーム／アルバムの「＋」→ 撮影 → ひと言 → 送る。
- `albums/{id}/photos/{photoID}` に `subjectUID`（写っている人 = 見つけられた人）と `caption`（ひと言）を足した。どちらも無い古い写真は、`caption` なしで表示する。
- 「見つけた」は自分が投稿した写真、「見つけられた」は相手が投稿した写真（2人のアルバムなので、投稿者で分けられる）。数は一覧とプロフィールに「◯！」で出す。
- Firestore のルールは変更なし（`photos` は `albumMember` なら書ける）。`subjectUID` がアルバムの2人のどちらかであることは、アプリ側（`PhotoRepository`）で確認している。
- 画面（Figma 83:623 に合わせた）: ホームは「見つけた／見つけられた」の2つのフォルダと友達のチップ。フォルダ → 一覧（上のタブで切り替え、3列、ひと言のチップ付き）→ 写真の詳細。友達チップ → 友達のプロフィール（その友達のいいところのバブル）。My は、友達が見つけてくれたいいところのバブル。
- 「ひと言」は、いいところを表す短い言葉（12文字まで。例: やさしい）。同じ言葉はバブルにまとめる。
