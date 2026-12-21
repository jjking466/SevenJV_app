import Foundation

/// 收藏（本地持久化，UserDefaults 存 JSON；只存条目元数据，不存视频）。
@MainActor
final class FavoritesStore: ObservableObject {
    @Published private(set) var items: [VideoItem] = []

    private let key = "seventv.favorites.v1"

    init() { load() }

    func contains(_ item: VideoItem) -> Bool {
        items.contains { $0.id == item.id }
    }

    func toggle(_ item: VideoItem) {
        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items.remove(at: idx)
        } else {
            items.insert(item, at: 0)
        }
        save()
    }

    func remove(at offsets: IndexSet) {
        items.remove(atOffsets: offsets)
        save()
    }

    func remove(_ item: VideoItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    func clearAll() {
        items.removeAll()
        save()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([VideoItem].self, from: data) else { return }
        items = decoded
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
