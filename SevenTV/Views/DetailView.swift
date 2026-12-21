import SwiftUI

/// 详情页：极简黑。16:9 封面/播放器、标题与信息白字、播放按钮随主题色，
/// 夜间影院模式保留（全黑、播放器居中、压低亮度）。
struct DetailView: View {
    var item: VideoItem

    @EnvironmentObject var favorites: FavoritesStore
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    @State private var detail: VideoDetail?
    @State private var loadingDetail = true
    @State private var detailError: String?

    @State private var stream: PlayableStream?
    @State private var resolving = false
    @State private var streamError: String?
    @State private var isPlaying = false
    @State private var showOriginal = false
    @State private var cinema = false
    @State private var savedBrightness: CGFloat?

    private var displayTitle: String { detail?.title ?? item.title }
    private var displayCode: String { detail?.code ?? item.code }

    var body: some View {
        ZStack {
            MinimalBackground()
            if cinema {
                cinemaBody
            } else {
                normalBody
            }
        }
        .navigationBarHidden(true)
        .task { await loadDetail() }
        .onAppear {
            if settings.cinemaByDefault { cinema = true }
        }
        .onDisappear { restoreBrightness() }
        .animation(.easeInOut(duration: 0.35), value: cinema)
    }

    // MARK: 常规布局

    private var normalBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                topBar
                hero
                titleBlock
                actionRow
                if let streamError {
                    errorCard(streamError)
                }
                if loadingDetail {
                    HStack(spacing: 10) {
                        ProgressView().tint(settings.accent)
                        Text("正在加载详情…").foregroundStyle(.white.opacity(0.65))
                    }
                    .font(.subheadline)
                } else if let detailError {
                    errorCard(detailError)
                } else if let detail {
                    infoBlock(detail)
                }
                if showOriginal {
                    Text("原站页已在上方播放区加载；如有广告遮挡，可切回原生播放重新取源。")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.5))
                }
                Color.clear.frame(height: 32)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
    }

    private var topBar: some View {
        HStack {
            circleButton(icon: "chevron.left", label: "返回") { dismiss() }
            Spacer()
            Text(item.site.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.65))
            Spacer()
            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) {
                    favorites.toggle(favoriteItem)
                }
            } label: {
                Image(systemName: favorites.contains(item) ? "heart.fill" : "heart")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(favorites.contains(item) ? settings.accent : .white)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(favorites.contains(item) ? "取消收藏" : "收藏")
        }
    }

    private func circleButton(icon: String, label: String,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(Circle().fill(Color.white.opacity(0.08)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    /// 播放区：播放前封面 + 主题色播放按钮，播放后原位变播放器，原站页同区加载。
    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            if let stream {
                PlayerView(stream: stream, isPlaying: $isPlaying)
                    .background(Color.black)
            } else if showOriginal {
                OriginalPageView(urlString: detail?.originalURL ?? item.detailURL,
                                 html: detail?.originalHTML,
                                 baseURL: item.site.baseURL + "/")
                    .background(Color.black)
            } else {
                Color.clear
                    .overlay {
                        CoverImage(urlString: detail?.coverURL ?? item.coverURL,
                                   referer: item.site.referer)
                    }
                    .clipped()
                playButton
                    .padding(14)
                if let duration = item.duration, !duration.isEmpty {
                    DurationBadge(text: duration)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(12)
                }
            }
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var playButton: some View {
        Button {
            Task { await startPlayback() }
        } label: {
            HStack(spacing: 9) {
                if resolving {
                    ProgressView().tint(settings.onAccent)
                } else {
                    Image(systemName: "play.fill")
                        .font(.headline.weight(.bold))
                }
                Text(resolving ? "取源中…" : "播放")
                    .font(.headline.weight(.bold))
            }
            .foregroundStyle(settings.onAccent)
            .padding(.horizontal, 30)
            .padding(.vertical, 13)
            .background(Capsule().fill(settings.accent))
        }
        .buttonStyle(.plain)
        .disabled(resolving || loadingDetail)
        .opacity(loadingDetail ? 0.6 : 1)
    }

    /// 收藏时用详情补全封面/标题。
    private var favoriteItem: VideoItem {
        var it = item
        if let detail {
            it.title = detail.title
            if let cover = detail.coverURL { it.coverURL = cover }
            if !detail.code.isEmpty { it.code = detail.code }
        }
        return it
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(displayTitle)
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 7) {
                if !displayCode.isEmpty { MinimalChip(text: displayCode, accent: true) }
                MinimalChip(text: item.site.name)
                if let duration = item.duration, !duration.isEmpty {
                    MinimalChip(text: duration, icon: "clock")
                }
            }
        }
    }

    private var actionRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                actionButton(icon: "moon.fill", title: "影院模式", selected: false) {
                    enterCinema()
                }
                actionButton(icon: "arrow.clockwise", title: "重新取源", selected: false) {
                    Task { await startPlayback(force: true) }
                }
                actionButton(icon: showOriginal ? "play.rectangle.fill" : "safari.fill",
                             title: showOriginal ? "原生播放" : "原站页",
                             selected: showOriginal) {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        showOriginal.toggle()
                        if showOriginal { isPlaying = false }
                    }
                }
            }
        }
    }

    private func actionButton(icon: String, title: String, selected: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(selected ? settings.onAccent : settings.accent)
                Text(title).font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(selected ? settings.onAccent : .white)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background {
                Capsule().fill(selected ? settings.accent : Color.white.opacity(0.08))
            }
        }
        .buttonStyle(CardPressStyle())
    }

    private func errorCard(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 6) {
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true)
                Text("可点「重新取源」新鲜取流，或用「原站页」兜底播放。站点可能需要代理/VPN。")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.5))
            }
            Spacer()
        }
        .padding(16)
        .minimalCard(cornerRadius: 14)
    }

    @ViewBuilder
    private func infoBlock(_ detail: VideoDetail) -> some View {
        if !detail.actors.isEmpty {
            labeledChips(title: "演员", values: detail.actors, icon: "person.fill")
        }
        if !detail.genres.isEmpty {
            labeledChips(title: "分类", values: detail.genres, icon: "tag.fill")
        }
        if !detail.infos.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("信息")
                ForEach(Array(detail.infos.enumerated()), id: \.offset) { _, pair in
                    HStack(alignment: .top) {
                        Text(pair.0)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.5))
                            .frame(width: 76, alignment: .leading)
                        Text(pair.1)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.92))
                        Spacer()
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .minimalCard(cornerRadius: 14)
        }
        if !detail.screenshots.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("预览图")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(detail.screenshots, id: \.self) { shot in
                            CoverImage(urlString: shot, referer: item.site.referer)
                                .frame(width: 220, height: 130)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.headline.weight(.bold))
            .foregroundStyle(.white)
    }

    private func labeledChips(title: String, values: [String], icon: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(title)
            FlowChips(values: values, icon: icon)
        }
    }

    // MARK: 夜间影院模式

    /// 全黑环境、播放器居中、压低亮度，只留极简控制条。
    private var cinemaBody: some View {
        VStack(spacing: 0) {
            HStack {
                circleButton(icon: "xmark", label: "退出影院模式") { exitCinema() }
                Spacer()
                MinimalChip(text: displayCode.isEmpty ? item.site.name : displayCode,
                            accent: true)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            Spacer()

            if let stream {
                PlayerView(stream: stream, isPlaying: $isPlaying)
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .background(Color.black)
            } else {
                VStack(spacing: 18) {
                    Color.clear
                        .aspectRatio(16.0 / 9.0, contentMode: .fit)
                        .overlay {
                            CoverImage(urlString: detail?.coverURL ?? item.coverURL,
                                       referer: item.site.referer)
                        }
                        .clipped()
                        .opacity(0.85)
                    playButton
                    if let streamError {
                        Text(streamError)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.65))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                }
            }

            Spacer()

            HStack(spacing: 12) {
                Button {
                    favorites.toggle(favoriteItem)
                } label: {
                    Image(systemName: favorites.contains(item) ? "heart.fill" : "heart")
                        .foregroundStyle(favorites.contains(item) ? settings.accent : .white)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(favorites.contains(item) ? "取消收藏" : "收藏")
                Button {
                    Task { await startPlayback(force: true) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("重新取源")
                Button { exitCinema() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "sun.max.fill")
                        Text("退出影院").font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(settings.onAccent)
                    .padding(.horizontal, 18)
                    .frame(height: 48)
                    .background(Capsule().fill(settings.accent))
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 34)
        }
    }

    private func enterCinema() {
        savedBrightness = UIScreen.main.brightness
        UIScreen.main.brightness = min(UIScreen.main.brightness, 0.45)
        withAnimation(.easeInOut(duration: 0.35)) { cinema = true }
    }

    private func exitCinema() {
        restoreBrightness()
        withAnimation(.easeInOut(duration: 0.35)) { cinema = false }
    }

    private func restoreBrightness() {
        if let savedBrightness {
            UIScreen.main.brightness = savedBrightness
            self.savedBrightness = nil
        }
    }

    // MARK: 数据

    private func loadDetail() async {
        loadingDetail = true
        detailError = nil
        do {
            let loaded = try await SiteService.fetchDetail(item: item)
            detail = loaded
            if loaded.sourceURL == nil {
                streamError = "详情未提取到播放源，可用原站页兜底。"
            }
        } catch {
            detailError = error.localizedDescription
        }
        loadingDetail = false
    }

    /// 源1直取：每次播放/重取都新鲜解析 m3u8，不复用过期 token。
    private func startPlayback(force: Bool = false) async {
        if stream != nil && !force {
            isPlaying = true
            showOriginal = false
            return
        }
        if detail == nil { await loadDetail() }
        guard let source = detail?.sourceURL else {
            streamError = "没有可用播放源，可用原站页兜底。"
            return
        }
        resolving = true
        streamError = nil
        showOriginal = false
        do {
            stream = try await SiteService.resolveStream(site: item.site, sourceURL: source)
            isPlaying = true
        } catch {
            stream = nil
            isPlaying = false
            streamError = error.localizedDescription
        }
        resolving = false
    }
}

/// 简单流式胶囊布局（演员/分类）：深灰底，图标随主题色。
struct FlowChips: View {
    @EnvironmentObject var settings: SettingsStore
    var values: [String]
    var icon: String

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 9)],
                  alignment: .leading, spacing: 9) {
            ForEach(values, id: \.self) { value in
                HStack(spacing: 5) {
                    Image(systemName: icon)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(settings.accent)
                    Text(value).font(.caption.weight(.semibold)).lineLimit(1)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(Capsule().fill(Color.white.opacity(0.08)))
            }
        }
    }
}
