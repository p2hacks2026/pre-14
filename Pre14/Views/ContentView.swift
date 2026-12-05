import SwiftUI
import FirebaseAuth

/// Firebase接続確認用の仮画面。画面雛形タスクで置き換える。
struct ContentView: View {
    @State private var status = "未接続"

    var body: some View {
        VStack(spacing: 16) {
            Text("Firebase: \(status)")
            Button("匿名ログインで接続確認") {
                Task {
                    do {
                        let result = try await Auth.auth().signInAnonymously()
                        status = "OK (uid: \(result.user.uid.prefix(6))…)"
                    } catch {
                        status = "エラー: \(error.localizedDescription)"
                    }
                }
            }
        }
        .padding()
    }
}
