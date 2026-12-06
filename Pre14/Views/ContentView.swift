import SwiftUI

/// 【実験用メニュー】カメラとAirDropを実機で試すためのもの。本番の画面ではない。
struct ContentView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("実験（本番の画面ではありません）") {
                    NavigationLink("カメラ（はじめまして）") { CameraSpikeView() }
                    NavigationLink("AirDropで招待") { AirDropSpikeView() }
                }
            }
            .navigationTitle("実験")
        }
    }
}
