import SwiftUI

/// 画面の色（ダーク固定の値）。デザインシステム（`Pre14/DesignSystem/`・Light/Dark対応）への置き換えは、別のタスクで行う。
extension Color {
    static let appBase = Color(hex: 0x16233A)          // color/base
    static let appText = Color(hex: 0xF7F4EE)          // color/text
    static let appTextSub = Color(hex: 0xA3B0BF)       // color/text-sub
    static let appAccent = Color(hex: 0xFF6B5E)        // color/accent
    static let appGlass = Color(hex: 0xF4EFE6, opacity: 0.14)       // color/glass
    static let appGlassStroke = Color(hex: 0xF4EFE6, opacity: 0.30) // color/glass-stroke
    static let appGlassStrong = Color(hex: 0xF4EFE6, opacity: 0.22) // color/glass-strong
    static let appDanger = Color(hex: 0xFF5A5F)        // color/danger
    static let appAccentPressed = Color(hex: 0xE85A4E) // color/accent-pressed
    static let appOnAccent = Color(hex: 0x16233A)      // color/on-accent（コーラルの上の文字）
    static let appDeep = Color(hex: 0x0E1625)          // シートやカメラの暗い背景
    static let appGlowCyan = Color(hex: 0x5FA8D3, opacity: 0.55)       // color/glow-cyan
    static let appGlowCoral = Color(hex: 0xFF6B5E, opacity: 0.35)      // color/glow-coral
    static let appGlowMilk = Color(hex: 0xE9E4DA, opacity: 0.25)       // color/glow-milk
}

/// Figmaの `linear-gradient(135deg, A 0%, B 71.429%)`
func figmaGradient(_ from: UInt32, _ to: UInt32) -> LinearGradient {
    LinearGradient(
        stops: [
            .init(color: Color(hex: from), location: 0),
            .init(color: Color(hex: to), location: 0.71429),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}
