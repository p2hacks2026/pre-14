import SwiftUI
import FirebaseCore
import FirebaseAuth

@MainActor
final class AuthenticationSession: ObservableObject {
    @Published private(set) var uid: String?
    @Published private(set) var isLoading = true
    @Published private(set) var errorMessage: String?
    @Published private(set) var reusedExistingUser: Bool?

    private var isAuthenticating = false

    func start() {
        guard !isAuthenticating else { return }

        if let user = Auth.auth().currentUser {
            uid = user.uid
            reusedExistingUser = true
            errorMessage = nil
            isLoading = false
            return
        }

        isAuthenticating = true
        isLoading = true
        uid = nil
        reusedExistingUser = nil
        errorMessage = nil
        Auth.auth().signInAnonymously { [weak self] result, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isAuthenticating = false

                if let error {
                    self.uid = nil
                    self.reusedExistingUser = nil
                    self.errorMessage = error.localizedDescription
                    self.isLoading = false
                    return
                }

                guard let user = result?.user else {
                    self.uid = nil
                    self.reusedExistingUser = nil
                    self.errorMessage = "匿名ログインに成功しましたが、ユーザー情報を取得できませんでした。"
                    self.isLoading = false
                    return
                }

                self.uid = user.uid
                self.reusedExistingUser = false
                self.isLoading = false
            }
        }
    }
}

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        FirebaseApp.configure()
        return true
    }
}

@main
struct Pre14App: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var authenticationSession = AuthenticationSession()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(authenticationSession)
                .task {
                    authenticationSession.start()
                }
        }
    }
}
