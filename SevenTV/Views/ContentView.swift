import SwiftUI

/// 根视图：年龄确认门 + 极简黑主界面。
/// 无底部导航栏：导航走左侧侧边栏（顶部菜单按钮打开）+ 顶部入口图标。
struct ContentView: View {
    @EnvironmentObject var settings: SettingsStore
    @State private var page: AppPage = .home
    @State private var drawerOpen = false

    enum AppPage: String, CaseIterable, Identifiable {
        case home, favorites, mine
        var id: String { rawValue }
        var title: String {
            switch self {
            case .home: return "首页"
            case .favorites: return "收藏"
            case .mine: return "我的"
            }
        }
        var icon: String {
            switch self {
            case .home: return "house.fill"
            case .favorites: return "heart.fill"
            case .mine: return "person.crop.circle.fill"
            }
        }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if settings.ageConfirmed {
                mainBody
            } else {
                AgeGateView()
            }
        }
        .animation(.easeInOut(duration: 0.35), value: settings.ageConfirmed)
    }

    private var mainBody: some View {
        ZStack(alignment: .leading) {
            // 三页保活，切页不丢列表/滚动位置。
            ZStack {
                HomeView(onOpenDrawer: openDrawer,
                         onOpenFavorites: { go(.favorites) },
                         onOpenMine: { go(.mine) })
                    .opacity(page == .home ? 1 : 0)
                    .allowsHitTesting(page == .home && !drawerOpen)
                FavoritesView(onOpenDrawer: openDrawer)
                    .opacity(page == .favorites ? 1 : 0)
                    .allowsHitTesting(page == .favorites && !drawerOpen)
                MineView(onOpenDrawer: openDrawer)
                    .opacity(page == .mine ? 1 : 0)
                    .allowsHitTesting(page == .mine && !drawerOpen)
            }

            if drawerOpen {
                Color.black.opacity(0.6)
                    .ignoresSafeArea()
                    .onTapGesture { closeDrawer() }
                    .transition(.opacity)
                drawer
                    .transition(.move(edge: .leading))
            }
        }
        .animation(.easeInOut(duration: 0.28), value: drawerOpen)
    }

    // MARK: 侧边栏

    private var drawer: some View {
        VStack(alignment: .leading, spacing: 0) {
            AppLogo()
                .padding(.top, 18)
                .padding(.bottom, 28)

            ForEach(AppPage.allCases) { item in
                drawerRow(item)
            }

            Spacer()

            Text("主题色")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.5))
                .padding(.bottom, 10)
            HStack(spacing: 10) {
                ForEach(AppTheme.allCases) { theme in
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        settings.setTheme(theme)
                    } label: {
                        Circle()
                            .fill(theme.color)
                            .frame(width: 26, height: 26)
                            .overlay {
                                Circle().strokeBorder(
                                    settings.theme == theme ? Color.white : Color.white.opacity(0.2),
                                    lineWidth: settings.theme == theme ? 2 : 1)
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("主题色\(theme.name)")
                }
            }
            .padding(.bottom, 18)

            Text("Seven JV · 2.0.0")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.4))
                .padding(.bottom, 12)
        }
        .padding(.horizontal, 22)
        .frame(width: 284, alignment: .leading)
        .frame(maxHeight: .infinity)
        .background(Color(red: 0.04, green: 0.04, blue: 0.04).ignoresSafeArea())
        .overlay(alignment: .trailing) {
            Rectangle().fill(Color.white.opacity(0.08)).frame(width: 1).ignoresSafeArea()
        }
        .gesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    if value.translation.width < -40 { closeDrawer() }
                }
        )
    }

    private func drawerRow(_ item: AppPage) -> some View {
        let selected = page == item
        return Button {
            go(item)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: item.icon)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(selected ? settings.accent : .white.opacity(0.75))
                    .frame(width: 26)
                Text(item.title)
                    .font(.system(size: 18, weight: selected ? .bold : .medium))
                    .foregroundStyle(selected ? .white : .white.opacity(0.75))
                Spacer()
                if selected {
                    Capsule()
                        .fill(settings.accent)
                        .frame(width: 4, height: 22)
                }
            }
            .padding(.vertical, 15)
            .padding(.horizontal, 12)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.07))
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.title)
    }

    private func openDrawer() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        drawerOpen = true
    }

    private func closeDrawer() { drawerOpen = false }

    private func go(_ target: AppPage) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        page = target
        drawerOpen = false
    }
}

/// 年龄确认 + 免责声明（首次启动，未确认不进主界面）。极简黑。
struct AgeGateView: View {
    @EnvironmentObject var settings: SettingsStore
    @State private var declined = false

    var body: some View {
        ZStack {
            MinimalBackground()
            ScrollView {
                VStack(spacing: 22) {
                    Spacer(minLength: 56)
                    ZStack {
                        Circle()
                            .strokeBorder(settings.accent, lineWidth: 2)
                            .frame(width: 92, height: 92)
                        Text("18+")
                            .font(.system(size: 32, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    Text("Seven JV")
                        .font(.system(size: 36, weight: .heavy))
                        .foregroundStyle(.white)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("年龄确认")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                        Text("本应用聚合的第三方站点内容仅适合年满 18 周岁（或你所在地区法定成年年龄）的用户。继续使用即表示你确认已达到法定年龄，并同意自行承担访问第三方内容的责任。")
                        Text("免责声明")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                        Text("本应用不存储、不托管、不上传任何视频内容，所有列表、封面与播放流均实时来自第三方站点（123AV / HoHoJ / HelloAVGirls）。内容版权归原站及权利方所有；如涉及侵权，请联系原站处理。站点可用性、内容合法性由原站负责，本应用不作保证。")
                        Text("隐私说明")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                        Text("收藏与设置仅保存在本机，不上传任何服务器；本应用无账号系统、不收集个人信息。访问第三方站点时，对方可能记录你的 IP 等访问信息，请自行评估并遵守当地法律法规。")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.75))
                    .lineSpacing(4)
                    .padding(20)
                    .minimalCard(cornerRadius: 16)

                    if declined {
                        Text("未确认年龄无法使用本应用。")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.orange)
                    }

                    Button {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        settings.ageConfirmed = true
                    } label: {
                        Text("我已年满 18 周岁，进入")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(settings.onAccent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(settings.accent)
                            }
                    }
                    Button("未满 18 周岁") { declined = true }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.6))
                    Spacer(minLength: 40)
                }
                .padding(.horizontal, 22)
            }
        }
    }
}
