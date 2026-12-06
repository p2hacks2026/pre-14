import SwiftUI
import AVFoundation
import UIKit

// 【実験用】カメラが実機で動くかを試す画面。本番の「はじめましてカメラ」ではない。
// 確認すること: プレビュー表示 / 撮影 / インカメラ切替 / 撮った写真の保存（端末内のみ）

final class CameraModel: NSObject, ObservableObject, AVCapturePhotoCaptureDelegate {
    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "pre14.camera.session")
    private var position: AVCaptureDevice.Position = .back
    private var configured = false

    @Published var message: String?
    @Published var lastImage: UIImage?
    @Published var savedName: String?

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            run()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted {
                        self.run()
                    } else {
                        self.message = "カメラの許可がありません。設定アプリで許可してください"
                    }
                }
            }
        default:
            message = "カメラの許可がありません。設定アプリで許可してください"
        }
    }

    func stop() {
        queue.async {
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    func flip() {
        queue.async {
            self.position = (self.position == .back) ? .front : .back
            guard let newInput = self.makeInput(position: self.position) else { return }
            self.session.beginConfiguration()
            for input in self.session.inputs { self.session.removeInput(input) }
            if self.session.canAddInput(newInput) { self.session.addInput(newInput) }
            self.session.commitConfiguration()
        }
    }

    func capture() {
        queue.async {
            let settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
            self.output.capturePhoto(with: settings, delegate: self)
        }
    }

    private func run() {
        queue.async {
            if !self.configured { self.configured = self.setUpSession() }
            if self.configured, !self.session.isRunning { self.session.startRunning() }
        }
    }

    private func setUpSession() -> Bool {
        session.beginConfiguration()
        session.sessionPreset = .photo
        guard let input = makeInput(position: position), session.canAddInput(input) else {
            session.commitConfiguration()
            DispatchQueue.main.async { self.message = "カメラが見つかりません（シミュレーターでは使えません）" }
            return false
        }
        session.addInput(input)
        if session.canAddOutput(output) { session.addOutput(output) }
        session.commitConfiguration()
        return true
    }

    private func makeInput(position: AVCaptureDevice.Position) -> AVCaptureDeviceInput? {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position) else { return nil }
        return try? AVCaptureDeviceInput(device: device)
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error {
            DispatchQueue.main.async { self.message = "撮影に失敗: \(error.localizedDescription)" }
            return
        }
        guard let data = photo.fileDataRepresentation(), let image = UIImage(data: data) else { return }
        let name = "hajimemashite-\(Int(Date().timeIntervalSince1970)).jpg"
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(name)
        try? data.write(to: url)
        DispatchQueue.main.async {
            self.lastImage = image
            self.savedName = "\(name)（\(data.count / 1024) KB）"
        }
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}
}

final class PreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}

struct CameraSpikeView: View {
    @StateObject private var camera = CameraModel()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraPreview(session: camera.session).ignoresSafeArea()

            // Figma「05 はじめましてカメラ」の枠とガイド
            RoundedRectangle(cornerRadius: 24)
                .stroke(Color.white.opacity(0.8), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                .frame(width: 322, height: 420)
                .overlay(
                    Text("はじめまして")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(Color.white.opacity(0.6))
                )

            VStack(spacing: 8) {
                Text("2人でこの枠に入ろう")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 17)
                    .padding(.vertical, 9)
                    .background(.ultraThinMaterial, in: Capsule())
                if let message = camera.message {
                    Text(message).font(.footnote).foregroundStyle(.white).multilineTextAlignment(.center).padding(.horizontal, 24)
                }
                Spacer()
                if let saved = camera.savedName {
                    Text("保存: \(saved)").font(.caption2).foregroundStyle(.white.opacity(0.8))
                }
                controls
            }
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .navigationTitle("カメラ実験")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { camera.start() }
        .onDisappear { camera.stop() }
    }

    private var controls: some View {
        HStack {
            Group {
                if let image = camera.lastImage {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Color.white.opacity(0.15)
                }
            }
            .frame(width: 44, height: 44)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            Spacer()
            Button { camera.capture() } label: {
                Circle().fill(Color.white).frame(width: 64, height: 64)
                    .overlay(Circle().stroke(Color.white, lineWidth: 3).frame(width: 76, height: 76))
            }
            Spacer()

            Button { camera.flip() } label: {
                Image(systemName: "arrow.triangle.2.circlepath.camera")
                    .font(.system(size: 20))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
            }
        }
        .padding(.horizontal, 40)
    }
}
