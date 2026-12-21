import SwiftUI

/// 收藏页：极简黑单列大卡片，本地持久化，长按删除/清空。
struct FavoritesView: View {
    var onOpenDrawer: () -> Void = {}

    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var favorites: FavoritesStore
    @State private var path: [VideoItem] = []
    @State private var confirmClear = false

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                MinimalBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        header
                        if favorites.items.isEmpty {
                            emptyState
                        } else {
                            LazyVStack(spacing: 28) {
                                ForEach(favorites.items) { item in
                                    Button {
                                        path.append(item)
                                    } label: {
                                        VideoCard(item: item)
                                    }
                                    .buttonStyle(CardPressStyle())
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            favorites.remove(item)
                                        } label: {
                                            Label("取消收藏", systemImage: "heart.slash")
                                        }
                                    }
                                }
                            }
                        }
                        Color.clear.frame(height: 28)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(for: VideoItem.self) { item in
                DetailView(item: item)
            }
            .confirmationDialog("清空全部收藏？", isPresented: $confirmClear,
                                titleVisibility: .visible) {
                Button("清空", role: .destructive) { favorites.clearAll() }
                Button("取消", role: .cancel) {}
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            TopIconButton(icon: "line.3.horizontal", label: "打开侧边栏") {
                onOpenDrawer()
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("收藏")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(.white)
                Text("共 \(favorites.items.count) 部 · 保存在本机")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.55))
            }
            Spacer()
            if !favorites.items.isEmpty {
                TopIconButton(icon: "trash", label: "清空收藏") {
                    confirmClear = true
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "heart")
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(settings.accent)
            Text("还没有收藏")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
            Text("在详情页点右上角爱心即可收藏，\n收藏只保存在本机。")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.55))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 52)
        .minimalCard(cornerRadius: 16)
    }
}
