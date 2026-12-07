import Foundation

/// 開発中の切り替えスイッチ。
enum AppConfig {
    /// true にすると、写真をFirebase Storageへアップロードし、Firestoreに登録する。
    /// true にすると、アルバムを開いたときに、Storageの写真も読み込む。
    /// Storageを使うにはBlazeプランが必要で、まだ決まっていないので、いまは false（写真は端末内だけ）。
    /// true にする前に、`firebase/storage.rules` をコンソールで公開すること。
    static let photoUploadEnabled = false

    /// true の間は、Firestoreの友達に加えて、見た目確認用のサンプルの友達（さよ・ゆい・たく）も出す。
    static let showSampleFriends = true
}
