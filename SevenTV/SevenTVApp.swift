import SwiftUI
import AVFoundation

@main
struct SevenTVApp: App {
    @StateObject private var settings = SettingsStore()
    @StateObject private var favorites = FavoritesStore()

    init() {
        // 后台/锁屏继续播放声音（Info.plist 已声明 audio 后台模式）。
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(settings)
                .environmentObject(favorites)
                .preferredColorScheme(.dark)
                .tint(settings.accent)
        }
    }
}
