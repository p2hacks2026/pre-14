import Foundation

/// 開発中の切り替えスイッチ。
enum AppConfig {
    /// true にすると、写真をFirebase Storageへアップロードし、Firestoreに登録する。
    /// Storageを使うにはBlazeプランが必要。Storageを作成し、ルールを公開してから true にする。
    static let photoUploadEnabled = true

    /// true にすると、Firestoreの友達に加えて、見た目確認用のサンプルの友達（さよ・ゆい・たく）も出す。
    /// 実機の初回起動に仮のデータが出ないよう、通常は false。Xcodeのプレビューは `FriendsStore.preview` でサンプルを使う。
    static let showSampleFriends = false
}
