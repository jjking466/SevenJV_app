import SwiftUI

/// 首页：极简黑单列大卡片流（参考定稿图）。
/// - 纯黑背景、白字；封面 16:9 大图，标题/站名/番号在封面下方
/// - 顶部：菜单（侧边栏）+ Seven JV + 收藏/我的入口；搜索条常驻
/// - 分类为文字页签，选中白字加粗 + 主题色下划线；站点选中主题色
@MainActor
final class HomeViewModel: ObservableObject {
    @Published var site: Site = .av123
    @Published var category: Category = .censored
    @Published var keyword: String = ""
    @Published var searching = false
    @Published var items: [VideoItem] = []
    @Published var page = 1
    @Published var loading = false
    @Published var errorText: String?
    /// 是否可能有下一页（本页满页或条数不少于页大小提示）。
    @Published var hasNext = false

    private var loadTask: Task<Void, Never>?

    func reload(page: Int = 1) {
        loadTask?.cancel()
        self.page = page
        loading = true
        errorText = nil
        let site = self.site
        let category = self.category
        let keyword = searching ? self.keyword : nil
        loadTask = Task {
            do {
                let result = try await SiteService.fetchList(site: site, category: category,
                                                             keyword: keyword, page: page)
                guard !Task.isCancelled else { return }
                items = result
                hasNext = result.count >= min(site.pageSizeHint, 12)
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                items = []
                hasNext = false
                errorText = error.localizedDescription
            }
            loading = false
        }
    }
}

struct HomeView: View {
    var onOpenDrawer: () -> Void = {}
    var onOpenFavorites: () -> Void = {}
    var onOpenMine: () -> Void = {}

    @EnvironmentObject var settings: SettingsStore
    @StateObject private var vm = HomeViewModel()
    @Namespace private var categoryNamespace
    @State private var path: [VideoItem] = []

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                MinimalBackground()
                ScrollView {
                    VStack(spacing: 18) {
                        header
                        searchBar
                        siteSwitcher
                        categoryTabs
                        content
                        pagination
                        Color.clear.frame(height: 28)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                }
                .refreshable { vm.reload(page: vm.page) }
            }
            .navigationBarHidden(true)
            .navigationDestination(for: VideoItem.self) { item in
                DetailView(item: item)
            }
        }
        .onAppear {
            if vm.items.isEmpty && !vm.loading { vm.reload() }
        }
    }

    // MARK: 头部（菜单 + 标识 + 顶部入口）

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            TopIconButton(icon: "line.3.horizontal", label: "打开侧边栏") {
                onOpenDrawer()
            }
            AppLogo()
            Spacer()
            TopIconButton(icon: "heart", label: "收藏") { onOpenFavorites() }
            TopIconButton(icon: "person.crop.circle", label: "我的") { onOpenMine() }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.white.opacity(0.55))
            TextField("搜索番号、关键词", text: $vm.keyword)
                .foregroundStyle(.white)
                .submitLabel(.search)
                .onSubmit { submitSearch() }
            if !vm.keyword.isEmpty {
                Button {
                    vm.keyword = ""
                    if vm.searching {
                        vm.searching = false
                        vm.reload()
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.white.opacity(0.45))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清除搜索")
            }
            Button {
                submitSearch()
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(vm.searching ? settings.accent : .white.opacity(0.75))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("搜索")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background {
            Capsule().fill(Color.white.opacity(0.09))
        }
    }

    private func submitSearch() {
        let trimmed = vm.keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        vm.keyword = trimmed
        vm.searching = !trimmed.isEmpty
        vm.reload()
    }

    // MARK: 站点切换（选中主题色）

    private var siteSwitcher: some View {
        HStack(spacing: 8) {
            ForEach(Site.allCases) { site in
                let selected = vm.site == site
                Button {
                    guard vm.site != site else { return }
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    vm.site = site
                    vm.reload()
                } label: {
                    Text(site.name)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(selected ? settings.onAccent : .white.opacity(0.65))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background {
                            Capsule().fill(selected ? settings.accent : Color.white.opacity(0.08))
                        }
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: 分类文字页签（选中白字 + 主题色下划线）

    private var categoryTabs: some View {
        HStack(spacing: 26) {
            ForEach(Category.allCases) { category in
                let selected = vm.category == category && !vm.searching
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.easeInOut(duration: 0.25)) {
                        vm.category = category
                        vm.searching = false
                        vm.keyword = ""
                    }
                    vm.reload()
                } label: {
                    VStack(spacing: 7) {
                        Text(category.title)
                            .font(.system(size: selected ? 20 : 17,
                                          weight: selected ? .bold : .medium))
                            .foregroundStyle(selected ? .white : .white.opacity(0.55))
                        ZStack {
                            Capsule().fill(Color.clear).frame(width: 26, height: 3)
                            if selected {
                                Capsule()
                                    .fill(settings.accent)
                                    .frame(width: 26, height: 3)
                                    .matchedGeometryEffect(id: "categoryUnderline",
                                                           in: categoryNamespace)
                            }
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            Spacer()
            if vm.searching {
                Text("搜索「\(vm.keyword)」")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(settings.accent)
                    .lineLimit(1)
            }
        }
    }

    // MARK: 内容流（单列大卡片）

    @ViewBuilder
    private var content: some View {
        if vm.loading && vm.items.isEmpty {
            VStack(spacing: 26) {
                ForEach(0..<3, id: \.self) { _ in SkeletonCard() }
            }
        } else if let error = vm.errorText {
            VStack(spacing: 14) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 40))
                    .foregroundStyle(.white.opacity(0.5))
                Text(error)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.8))
                    .multilineTextAlignment(.center)
                Text("站点可能需要代理/VPN，或稍后再试。")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.45))
                Button("重试") { vm.reload(page: vm.page) }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(settings.onAccent)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(settings.accent))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 40)
            .padding(.horizontal, 20)
            .minimalCard(cornerRadius: 16)
        } else if vm.items.isEmpty {
            Text("暂无内容，下拉刷新或换个分类试试。")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.55))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 48)
        } else {
            LazyVStack(spacing: 28) {
                ForEach(vm.items) { item in
                    Button {
                        path.append(item)
                    } label: {
                        VideoCard(item: item)
                    }
                    .buttonStyle(CardPressStyle())
                }
            }
            .opacity(vm.loading ? 0.45 : 1)
            .animation(.easeInOut(duration: 0.25), value: vm.loading)
        }
    }

    // MARK: 分页

    private var pagination: some View {
        HStack(spacing: 14) {
            Button {
                vm.reload(page: max(1, vm.page - 1))
            } label: {
                Label("上一页", systemImage: "chevron.left")
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
            }
            .disabled(vm.page <= 1 || vm.loading)
            .opacity(vm.page <= 1 ? 0.35 : 1)

            Text("第 \(vm.page) 页")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(settings.accent)

            Button {
                vm.reload(page: vm.page + 1)
            } label: {
                Label("下一页", systemImage: "chevron.right")
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
            }
            .disabled(!vm.hasNext || vm.loading)
            .opacity(vm.hasNext ? 1 : 0.35)
        }
        .foregroundStyle(.white)
        .padding(.top, 4)
    }
}

/// 按压时卡片轻微缩小回弹。
struct CardPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 单列大卡片：16:9 封面（左下播放圈、右下时长），标题与元信息在封面下方。
struct VideoCard: View {
    var item: VideoItem
    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var favorites: FavoritesStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .bottomLeading) {
                Color.clear
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .overlay {
                        CoverImage(urlString: item.coverURL, referer: item.site.referer)
                    }
                    .clipped()
                Image(systemName: "play.circle")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.55), radius: 6, y: 2)
                    .padding(12)
                if let duration = item.duration, !duration.isEmpty {
                    DurationBadge(text: duration)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(10)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            Text(item.title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                Text(item.site.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.65))
                if !item.code.isEmpty {
                    Text("· \(item.code)")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.45))
                        .lineLimit(1)
                }
                Spacer()
                if favorites.contains(item) {
                    Image(systemName: "heart.fill")
                        .font(.subheadline)
                        .foregroundStyle(settings.accent)
                }
            }
        }
        .contentShape(Rectangle())
    }
}

/// 加载骨架（深灰占位）。
struct SkeletonCard: View {
    @State private var dim = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.white.opacity(0.08))
                .frame(height: 16)
                .padding(.trailing, 70)
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .frame(width: 120, height: 13)
        }
        .opacity(dim ? 0.45 : 1)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                dim = true
            }
        }
    }
}
