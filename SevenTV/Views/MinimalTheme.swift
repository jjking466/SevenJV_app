import SwiftUI

// MARK: - 极简黑基础件（纯黑背景 / 白字 / 深灰面 / 主题色强调）

/// 纯黑背景（定稿：不用壁纸、不用取色辉光）。
struct MinimalBackground: View {
    var body: some View {
        Color.black.ignoresSafeArea()
    }
}

/// 深灰卡面：#111 底 + 细描边，小圆角。设置/信息/错误等非封面卡用。
struct MinimalCard: ViewModifier {
    var cornerRadius: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color.white.opacity(0.06))
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
                    }
            }
    }
}

extension View {
    func minimalCard(cornerRadius: CGFloat = 16) -> some View {
        modifier(MinimalCard(cornerRadius: cornerRadius))
    }
}

/// 小标签（番号/站名/时长）：深灰底白字；accent=true 时主题色底。
struct MinimalChip: View {
    @EnvironmentObject var settings: SettingsStore
    var text: String
    var icon: String? = nil
    var accent: Bool = false

    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon).font(.caption2.weight(.bold)) }
            Text(text).font(.caption.weight(.semibold)).lineLimit(1)
        }
        .foregroundStyle(accent ? settings.onAccent : .white)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background {
            Capsule().fill(accent ? settings.accent : Color.white.opacity(0.10))
        }
    }
}

/// 封面右下时长徽标（参考图样式：黑底白字小圆角）。
struct DurationBadge: View {
    var text: String
    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold).monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.black.opacity(0.65))
            }
    }
}

/// 顶部圆形图标按钮（菜单/收藏/我的/返回等）：深灰底白图标，选中时主题色。
struct TopIconButton: View {
    @EnvironmentObject var settings: SettingsStore
    var icon: String
    var selected: Bool = false
    var label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(selected ? settings.accent : .white)
                .frame(width: 42, height: 42)
                .background {
                    Circle().fill(Color.white.opacity(0.08))
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// App 标识：圆角方框播放图标 + Seven JV（参考图左上角样式）。
struct AppLogo: View {
    var compact: Bool = false
    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: "play.rectangle")
                .font(.system(size: compact ? 26 : 30, weight: .regular))
                .foregroundStyle(.white)
            VStack(alignment: .leading, spacing: 0) {
                Text("Seven JV")
                    .font(.system(size: compact ? 20 : 23, weight: .bold))
                    .foregroundStyle(.white)
                if !compact {
                    Text("SEVEN JV")
                        .font(.system(size: 9, weight: .semibold))
                        .tracking(3)
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
        }
    }
}

// MARK: - 封面图（带 Referer 防盗链）

/// AsyncImage 不带 Referer，部分封面会 403；这里用 URLSession 带头加载 + 内存缓存。
@MainActor
final class CoverImageStore: ObservableObject {
    static let shared = CoverImageStore()
    @Published private(set) var images: [String: UIImage] = [:]
    private var loading = Set<String>()

    func load(_ urlString: String?, referer: String) {
        guard let urlString, images[urlString] == nil, !loading.contains(urlString),
              let url = URL(string: urlString) else { return }
        loading.insert(urlString)
        Task.detached(priority: .userInitiated) {
            var request = URLRequest(url: url, timeoutInterval: 15)
            request.setValue(Network.userAgent, forHTTPHeaderField: "User-Agent")
            request.setValue(referer, forHTTPHeaderField: "Referer")
            var image: UIImage?
            if let (data, response) = try? await URLSession.shared.data(for: request),
               ((response as? HTTPURLResponse)?.statusCode ?? 0) == 200 {
                image = UIImage(data: data)
            }
            await MainActor.run {
                self.loading.remove(urlString)
                if let image { self.images[urlString] = image }
            }
        }
    }
}

struct CoverImage: View {
    var urlString: String?
    var referer: String
    @ObservedObject private var store = CoverImageStore.shared

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.white.opacity(0.06)
                if let urlString, let image = store.images[urlString] {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                } else {
                    Image(systemName: "film")
                        .font(.largeTitle)
                        .foregroundStyle(.white.opacity(0.25))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .onAppear { store.load(urlString, referer: referer) }
        .onChange(of: urlString) { store.load($0, referer: referer) }
    }
}
