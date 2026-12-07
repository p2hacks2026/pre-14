import Foundation

/// 開発中の切り替えスイッチ。
enum AppConfig {
    /// true にすると、写真（アルバムの写真・アイコン写真）をFirebase Storageへアップロードし、Firestoreに登録する。
    /// アルバムを開いたときに、Storageの写真も読み込む。
    /// Storageはプロジェクトに作成済み（Blazeプラン）。使うには `firebase/storage.rules` をコンソールで公開してあること。
    /// false にすると、写真は端末内だけになる（通信できないときの切り分けなどに使う）。
    static let photoUploadEnabled = true

    /// true の間は、Firestoreの友達に加えて、見た目確認用のサンプルの友達（さよ・ゆい・たく）も出す。
    static let showSampleFriends = true
}
