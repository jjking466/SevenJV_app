import SwiftUI
import AVKit

/// AVPlayer 播放器（带 Referer/UA 请求头过防盗链）。
/// 用 AVPlayerViewController 拿到系统全屏/画中画/倍速控制。
struct PlayerView: UIViewControllerRepresentable {
    var stream: PlayableStream
    @Binding var isPlaying: Bool

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = makePlayer()
        controller.allowsPictureInPicturePlayback = true
        controller.canStartPictureInPictureAutomaticallyFromInline = true
        controller.videoGravity = .resizeAspect
        if isPlaying { controller.player?.play() }
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {
        // 流地址变化（重新取源）时换 item。
        let current = (controller.player?.currentItem?.asset as? AVURLAsset)?.url
        if current != stream.url {
            controller.player = makePlayer()
            if isPlaying { controller.player?.play() }
        } else if isPlaying {
            controller.player?.play()
        } else {
            controller.player?.pause()
        }
    }

    static func dismantleUIViewController(_ controller: AVPlayerViewController, coordinator: ()) {
        controller.player?.pause()
        controller.player = nil
    }

    private func makePlayer() -> AVPlayer {
        let headers = [
            "Referer": stream.referer,
            "User-Agent": Network.userAgent,
        ]
        let asset = AVURLAsset(url: stream.url,
                               options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
        let item = AVPlayerItem(asset: asset)
        // 按最高档起播（单档源直接最高，多档不先降画质）。
        item.preferredPeakBitRate = 0
        let player = AVPlayer(playerItem: item)
        player.automaticallyWaitsToMinimizeStalling = true
        return player
    }
}
