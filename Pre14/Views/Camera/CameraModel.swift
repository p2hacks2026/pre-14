import AVFoundation
import SwiftUI
import UIKit

/// カメラの撮影。実機のみ（シミュレーターにはカメラが無いので、撮影するとサンプル画像を返す）。
/// 実験ブランチ（claude/spike-camera-airdrop-...）で、実機の撮影・内カメ外カメの切り替えを確認済みのものを整えた。
final class CameraModel: NSObject, ObservableObject, AVCapturePhotoCaptureDelegate {
    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "pre14.camera.session")
    private var position: AVCaptureDevice.Position = .back
    private var configured = false

    @Published var message: String?
    /// 撮った写真（正方形に切り抜き済み）。
    @Published var capturedImage: UIImage?

    var isSimulator: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }

    func start() {
        if isSimulator {
            message = "シミュレーターではカメラを使えません。シャッターでサンプル画像が入ります"
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            run()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted { self.run() } else { self.message = "カメラの許可がありません。設定アプリで許可してください" }
                }
            }
        default:
            message = "カメラの許可がありません。設定アプリで許可してください"
        }
    }

    func stop() {
        queue.async { if self.session.isRunning { self.session.stopRunning() } }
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
        if isSimulator {
            capturedImage = UIImage.sample()
            return
        }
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
            DispatchQueue.main.async { self.message = "カメラが見つかりません" }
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
        let squared = image.centerSquare()
        DispatchQueue.main.async { self.capturedImage = squared }
    }
}

/// カメラの映像を表示する（UIKitのプレビューレイヤー）。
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

// MARK: - 画像の加工

extension UIImage {
    /// 向きを直したうえで、中央を正方形に切り抜く（Figmaのカメラは1:1）。
    func centerSquare(maxSide: CGFloat = 1600) -> UIImage {
        let side = min(size.width, size.height)
        let target = min(side, maxSide)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: target, height: target), format: format).image { _ in
            let scale = target / side
            let w = size.width * scale
            let h = size.height * scale
            draw(in: CGRect(x: (target - w) / 2, y: (target - h) / 2, width: w, height: h))
        }
    }

    /// 時計まわりに90度回す。
    func rotatedClockwise() -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let newSize = CGSize(width: size.height, height: size.width)
        return UIGraphicsImageRenderer(size: newSize, format: format).image { context in
            context.cgContext.translateBy(x: newSize.width / 2, y: newSize.height / 2)
            context.cgContext.rotate(by: .pi / 2)
            draw(in: CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height))
        }
    }

    /// シミュレーター用のサンプル画像（Figmaのダミー写真と同じ色）。
    static func sample() -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: 800, height: 800)
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let colors = [UIColor(red: 0.18, green: 0.35, blue: 0.48, alpha: 1).cgColor,
                          UIColor(red: 0.37, green: 0.66, blue: 0.83, alpha: 1).cgColor,
                          UIColor(red: 1, green: 0.61, blue: 0.56, alpha: 1).cgColor]
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 0.5, 1]) {
                context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            }
        }
    }
}
