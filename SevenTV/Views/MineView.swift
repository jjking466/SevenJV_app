import SwiftUI

/// 我的页：主题色、影院模式偏好、免责/隐私、运行日志、关于。极简黑。
struct MineView: View {
    var onOpenDrawer: () -> Void = {}

    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var favorites: FavoritesStore
    @ObservedObject private var log = AppLog.shared
    @State private var showLog = false
    @State private var showLegal = false

    var body: some View {
        NavigationStack {
            ZStack {
                MinimalBackground()
                ScrollView {
                    VStack(spacing: 16) {
                        header
                        themeCard
                        cinemaCard
                        legalCard
                        logCard
                        aboutCard
                        Color.clear.frame(height: 28)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                }
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showLog) { logSheet }
            .sheet(isPresented: $showLegal) { legalSheet }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            TopIconButton(icon: "line.3.horizontal", label: "打开侧边栏") {
                onOpenDrawer()
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("我的")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(.white)
                Text("收藏 \(favorites.items.count) 部 · 数据只存本机")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.55))
            }
            Spacer()
            AppLogo(compact: true)
        }
    }

    private func card<Content: View>(title: String, icon: String,
                                     @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: icon).foregroundStyle(settings.accent)
                Text(title).font(.headline.weight(.bold)).foregroundStyle(.white)
            }
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .minimalCard(cornerRadius: 16)
    }

    // MARK: 主题色（多色选择，按钮/选中态随主题色）

    private var themeCard: some View {
        card(title: "主题色", icon: "paintpalette.fill") {
            Text("纯黑背景不变，按钮、选中态与强调图标随主题色。当前：\(settings.theme.name)")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.55))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 62), spacing: 14)],
                      alignment: .leading, spacing: 16) {
                ForEach(AppTheme.allCases) { theme in
                    let selected = settings.theme == theme
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.easeInOut(duration: 0.2)) {
                            settings.setTheme(theme)
                        }
                    } label: {
                        VStack(spacing: 7) {
                            ZStack {
                                Circle()
                                    .fill(theme.color)
                                    .frame(width: 44, height: 44)
                                    .overlay {
                                        Circle().strokeBorder(
                                            selected ? Color.white : Color.white.opacity(0.18),
                                            lineWidth: selected ? 2.5 : 1)
                                    }
                                if selected {
                                    Image(systemName: "checkmark")
                                        .font(.subheadline.weight(.heavy))
                                        .foregroundStyle(theme.onColor)
                                }
                            }
                            Text(theme.name)
                                .font(.caption.weight(selected ? .bold : .medium))
                                .foregroundStyle(selected ? .white : .white.opacity(0.55))
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("主题色\(theme.name)")
                }
            }
        }
    }

    private var cinemaCard: some View {
        card(title: "夜间影院模式", icon: "moon.fill") {
            Toggle(isOn: $settings.cinemaByDefault) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("进入详情默认影院模式")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("全黑环境、播放器居中、自动压低亮度；详情页也可随时切换。")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
            .tint(settings.accent)
        }
    }

    private var legalCard: some View {
        card(title: "免责与隐私", icon: "hand.raised.fill") {
            Button {
                showLegal = true
            } label: {
                HStack {
                    Text("查看年龄确认 / 免责声明 / 隐私说明")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(.white.opacity(0.45))
                }
            }
            .buttonStyle(.plain)
            Button(role: .destructive) {
                settings.ageConfirmed = false
            } label: {
                Text("重置年龄确认（下次启动重新确认）")
                    .font(.subheadline)
            }
        }
    }

    private var logCard: some View {
        card(title: "运行日志", icon: "terminal.fill") {
            Text("站点请求与取流诊断，播放失败时可复制回传定位。")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.55))
            Button {
                showLog = true
            } label: {
                Label("查看日志（\(log.lines.count) 行）", systemImage: "doc.text.magnifyingglass")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(settings.onAccent)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(settings.accent))
            }
            .buttonStyle(.plain)
        }
    }

    private var aboutCard: some View {
        card(title: "关于", icon: "info.circle.fill") {
            VStack(alignment: .leading, spacing: 8) {
                aboutRow("应用", "Seven JV")
                aboutRow("版本", "2.0.0 (200)")
                aboutRow("站点", "123AV / HoHoJ / HelloAVGirls")
                aboutRow("分类", "有码 / 无码 / 素人 / 中字")
                aboutRow("播放", "源1直取 m3u8 · AVPlayer")
                aboutRow("最低系统", "iOS 16")
            }
        }
    }

    private func aboutRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.white.opacity(0.5))
            Spacer()
            Text(value).foregroundStyle(.white.opacity(0.92))
        }
        .font(.subheadline)
    }

    private var logSheet: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                ScrollView {
                    Text(log.text.isEmpty ? "暂无日志" : log.text)
                        .font(.caption.monospaced())
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .textSelection(.enabled)
                }
            }
            .navigationTitle("运行日志")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("清空") { log.clear() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack {
                        Button("复制") { UIPasteboard.general.string = log.text }
                        Button("完成") { showLog = false }
                    }
                }
            }
        }
        .tint(settings.accent)
    }

    private var legalSheet: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        legalSection("年龄确认",
                                     "本应用聚合的第三方站点内容仅适合年满 18 周岁（或你所在地区法定成年年龄）的用户。使用 Seven JV 即表示你确认已达到法定年龄，并同意自行承担访问第三方内容的责任。")
                        legalSection("免责声明",
                                     "Seven JV 不存储、不托管、不上传任何视频内容，所有列表、封面与播放流均实时来自第三方站点（123AV / HoHoJ / HelloAVGirls）。内容版权归原站及权利方所有；如涉及侵权，请联系原站处理。站点可用性、内容合法性由原站负责，本应用不作保证。因使用本应用产生的任何后果由使用者自行承担。")
                        legalSection("隐私说明",
                                     "收藏与设置仅保存在本机，不上传任何服务器；本应用无账号系统、不收集个人信息、不含第三方统计 SDK。访问第三方站点时，对方可能记录你的 IP、设备信息等访问数据，请自行评估并遵守当地法律法规。")
                    }
                    .padding()
                }
            }
            .navigationTitle("免责与隐私")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { showLegal = false }
                }
            }
        }
        .tint(settings.accent)
    }

    private func legalSection(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
            Text(body)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
                .lineSpacing(4)
        }
    }
}
