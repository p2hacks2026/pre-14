import SwiftUI

/// アプリで使うアイコンの一覧（SF Symbols）。
///
/// テイストのルール（アプリアイコンのクリオネに合わせて、丸くやわらかい見た目にそろえる）：
/// - アイコンは SF Symbols だけを使い、独自のアイコンは作らない。
/// - 太さは Semibold に統一する（`AppIcon.weight`）。
/// - 塗りのある形（カメラ・ゴミ箱・吹き出しなど）は `.fill` を使う。線だけの形（‹ × ＋ …）はそのまま。
/// - 大きさは `IconSize` の3段階から選ぶ。値を直接書かない。
/// - 色は文字と同じトークン（`Color.textMain` など）を使う。
/// - 画面のコードでは `Image(systemName: "…")` と書かず、ここの名前を使う。足りないものはここに追加する。
///
/// ```swift
/// Image(icon: .share).iconStyle()               // ボタンの中（18pt）
/// Image(icon: .forward).iconStyle(.small)       // 行の右端の ›（14pt）
/// IconButton(systemName: AppIcon.close.symbolName, label: AppIcon.close.label) { dismiss() }
/// ```
enum AppIcon: String, CaseIterable, Identifiable {
    // 移動・閉じる
    /// 戻る・前の写真
    case back
    /// 次へ・次の写真・行の右端
    case forward
    /// 閉じる
    case close
    /// 選択肢を開く（ピッカー）
    case expand

    // 操作
    /// 追加（＋）
    case add
    /// 共有・招待（AirDrop）
    case share
    /// その他のメニュー
    case more
    /// 編集
    case edit
    /// 削除
    case delete

    // カメラ・写真
    /// はじめましてカメラ・撮る
    case camera
    /// カメラの前後を切り替える
    case flipCamera
    /// ライブラリから選ぶ
    case photoLibrary
    /// ムービーを再生
    case play

    // 友達・QR
    /// 自分のQRコード
    case qrCode
    /// QRを読む
    case qrScan

    // コメント・通知
    /// コメント
    case comment
    /// 通知（リマインダーON）
    case notification
    /// 通知（リマインダーOFF）
    case notificationOff
    /// 通知までの日数
    case calendar

    // 表示切り替え
    /// リスト表示
    case list
    /// グリッド表示
    case grid

    var id: Self { self }

    /// SF Symbols の名前（iOS 17 で使えるもの）
    var symbolName: String {
        switch self {
        case .back: "chevron.left"
        case .forward: "chevron.right"
        case .close: "xmark"
        case .expand: "chevron.up.chevron.down"
        case .add: "plus"
        case .share: "square.and.arrow.up"
        case .more: "ellipsis"
        case .edit: "pencil"
        case .delete: "trash.fill"
        case .camera: "camera.fill"
        case .flipCamera: "arrow.triangle.2.circlepath"
        case .photoLibrary: "photo.on.rectangle.angled"
        case .play: "play.fill"
        case .qrCode: "qrcode"
        case .qrScan: "qrcode.viewfinder"
        case .comment: "bubble.left.fill"
        case .notification: "bell.fill"
        case .notificationOff: "bell.slash.fill"
        case .calendar: "calendar"
        case .list: "list.bullet"
        case .grid: "square.grid.2x2.fill"
        }
    }

    /// VoiceOver で読み上げる名前。アイコンだけのボタンには必ずつける
    var label: String {
        switch self {
        case .back: "戻る"
        case .forward: "次へ"
        case .close: "閉じる"
        case .expand: "選ぶ"
        case .add: "追加"
        case .share: "共有"
        case .more: "その他"
        case .edit: "編集"
        case .delete: "削除"
        case .camera: "カメラ"
        case .flipCamera: "カメラを切り替え"
        case .photoLibrary: "ライブラリから選ぶ"
        case .play: "再生"
        case .qrCode: "QRコード"
        case .qrScan: "QRを読む"
        case .comment: "コメント"
        case .notification: "通知"
        case .notificationOff: "通知オフ"
        case .calendar: "日数"
        case .list: "リスト表示"
        case .grid: "グリッド表示"
        }
    }

    /// 線の太さ。全アイコン共通
    static let weight: Font.Weight = .semibold
}

/// アイコンの大きさ（3段階）。
enum IconSize: CGFloat, CaseIterable {
    /// 行の右端の ›、文字の横に添えるとき
    case small = 14
    /// 44×44 のボタン（IconButton・AddButton）の中。基本はこれ
    case button = 18
    /// カメラのシャッターまわりなど、大きいボタンの中
    case large = 24
}

extension Image {
    /// `AppIcon` からアイコンを作る
    init(icon: AppIcon) {
        self.init(systemName: icon.symbolName)
    }
}

extension View {
    /// アイコンの大きさと太さをそろえる
    func iconStyle(_ size: IconSize = .button) -> some View {
        font(.system(size: size.rawValue, weight: AppIcon.weight))
    }
}
