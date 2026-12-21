import Foundation
import SwiftUI

/// 可自定义主题色（极简黑界面下，按钮/选中态/强调元素随主题色）。
/// 默认纯白，与定稿参考图一致（白字、白下划线）。
enum AppTheme: String, CaseIterable, Identifiable {
    case white, pink, purple, blue, cyan, green, orange, red

    var id: String { rawValue }

    var name: String {
        switch self {
        case .white: return "纯白"
        case .pink: return "粉色"
        case .purple: return "紫色"
        case .blue: return "蓝色"
        case .cyan: return "青色"
        case .green: return "绿色"
        case .orange: return "橙色"
        case .red: return "红色"
        }
    }

    var color: Color {
        switch self {
        case .white: return .white
        case .pink: return Color(red: 0.96, green: 0.36, blue: 0.58)
        case .purple: return Color(red: 0.62, green: 0.42, blue: 0.98)
        case .blue: return Color(red: 0.25, green: 0.52, blue: 1.00)
        case .cyan: return Color(red: 0.20, green: 0.85, blue: 0.92)
        case .green: return Color(red: 0.30, green: 0.88, blue: 0.48)
        case .orange: return Color(red: 1.00, green: 0.58, blue: 0.20)
        case .red: return Color(red: 0.96, green: 0.28, blue: 0.28)
        }
    }

    /// 主题色作按钮底色时，按钮文字/图标的颜色（亮色主题用黑字保证对比）。
    var onColor: Color {
        switch self {
        case .white, .cyan, .green, .orange: return .black
        case .pink, .purple, .blue, .red: return .white
        }
    }
}

/// 本地设置：年龄确认、主题色、影院模式偏好。全部只存本机。
@MainActor
final class SettingsStore: ObservableObject {
    @Published var ageConfirmed: Bool {
        didSet { UserDefaults.standard.set(ageConfirmed, forKey: "seventv.ageConfirmed") }
    }
    /// 主题色（持久化 rawValue）。
    @Published var themeRaw: String {
        didSet { UserDefaults.standard.set(themeRaw, forKey: "seventv.themeColor") }
    }
    /// 夜间影院模式默认开（进入详情播放时自动压暗环境）。
    @Published var cinemaByDefault: Bool {
        didSet { UserDefaults.standard.set(cinemaByDefault, forKey: "seventv.cinemaByDefault") }
    }

    var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .white }
    /// 主题色快捷访问：按钮底色/选中态/强调图标统一用它。
    var accent: Color { theme.color }
    var onAccent: Color { theme.onColor }

    init() {
        let d = UserDefaults.standard
        ageConfirmed = d.bool(forKey: "seventv.ageConfirmed")
        themeRaw = d.string(forKey: "seventv.themeColor") ?? AppTheme.white.rawValue
        cinemaByDefault = d.bool(forKey: "seventv.cinemaByDefault")
    }

    func setTheme(_ theme: AppTheme) { themeRaw = theme.rawValue }
}
