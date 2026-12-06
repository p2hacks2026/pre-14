import SwiftUI

/// 最初に表示する画面。はじめての設定が終わっていなければ設定へ、終わっていればホームへ。
/// 画面遷移の雛形タスクで、遷移の入口に置き換える。
struct ContentView: View {
    @StateObject private var store = ProfileStore()

    var body: some View {
        Group {
            if store.profile == nil {
                OnboardingView { store.save($0) }
            } else {
                HomeView()
            }
        }
        .environmentObject(store)
        .task { store.syncToFirestore() }   // 前回の保存に失敗していても、起動時にもう一度送る
        .animation(.default, value: store.profile == nil)
    }
}
