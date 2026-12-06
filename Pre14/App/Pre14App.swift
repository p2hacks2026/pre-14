import SwiftUI
import FirebaseCore
import FirebaseAuth

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        FirebaseApp.configure()
        // 接続確認（Authのみ。FirestoreとStorageは実装時に読み書きで確認する）
        Auth.auth().signInAnonymously { result, error in
            if let error {
                print("Firebase接続失敗: \(error)")
            } else {
                print("Firebase接続成功: \(result?.user.uid ?? "")")
            }
        }
        return true
    }
}

@main
struct Pre14App: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var inbox = InviteInbox()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(inbox)
                .onOpenURL { inbox.handle($0) }
        }
    }
}
