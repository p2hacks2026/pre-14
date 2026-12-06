import SwiftUI
import UIKit

// 【実験用】AirDropで「招待」を送り、受け取った側でアプリが開くかを試す画面。
// 2台の実機が必要。確認すること:
//   A) リンク（pre14://invite?token=...）を共有シートからAirDropで送る → 相手でアプリが開くか
//   B) ファイル（.pre14invite）を共有シートからAirDropで送る → 相手で「Pre14で開く」になりアプリが開くか
// どちらも、受け取った内容が「受信ログ」に出れば成功。

/// 受け取ったURLの記録。`onOpenURL` から呼ばれる。
final class InviteInbox: ObservableObject {
    @Published var entries: [String] = []

    func handle(_ url: URL) {
        var text = "受信: \(url.absoluteString)"
        if url.isFileURL {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            if let data = try? Data(contentsOf: url), let body = String(data: data, encoding: .utf8) {
                text += "\n（ファイルの中身）\(body)"
            } else {
                text += "\n（ファイルの中身を読めませんでした）"
            }
        } else if let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems {
            text += "\n（パラメータ）" + items.map { "\($0.name)=\($0.value ?? "")" }.joined(separator: ", ")
        }
        entries.insert(text, at: 0)
    }
}

private struct ShareItem: Identifiable {
    let id = UUID()
    let items: [Any]
}

private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct AirDropSpikeView: View {
    @EnvironmentObject private var inbox: InviteInbox
    @State private var token = String(UUID().uuidString.prefix(8))
    @State private var shareItem: ShareItem?
    @State private var errorMessage: String?

    private var linkURL: URL { URL(string: "pre14://invite?token=\(token)")! }

    var body: some View {
        List {
            Section("A. リンクで送る") {
                Text(linkURL.absoluteString).font(.footnote).textSelection(.enabled)
                Button("リンクを共有（AirDropを選ぶ）") {
                    shareItem = ShareItem(items: [linkURL])
                }
            }

            Section("B. ファイルで送る") {
                Text("invite-\(token).pre14invite").font(.footnote)
                Button("ファイルを共有（AirDropを選ぶ）") {
                    do {
                        shareItem = ShareItem(items: [try makeInviteFile()])
                    } catch {
                        errorMessage = "ファイルを作れませんでした: \(error.localizedDescription)"
                    }
                }
                if let errorMessage { Text(errorMessage).foregroundStyle(.red).font(.footnote) }
            }

            Section("受信ログ（受け取った側で見る）") {
                if inbox.entries.isEmpty {
                    Text("まだ何も受け取っていません").foregroundStyle(.secondary)
                }
                ForEach(inbox.entries.indices, id: \.self) { index in
                    Text(inbox.entries[index]).font(.footnote).textSelection(.enabled)
                }
            }
        }
        .navigationTitle("AirDrop実験")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $shareItem) { item in
            ShareSheet(items: item.items).presentationDetents([.medium, .large])
        }
    }

    private func makeInviteFile() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("invite-\(token).pre14invite")
        let body = "{\"app\":\"pre14\",\"token\":\"\(token)\",\"createdAt\":\"\(ISO8601DateFormatter().string(from: Date()))\"}"
        try body.data(using: .utf8)!.write(to: url)
        return url
    }
}
