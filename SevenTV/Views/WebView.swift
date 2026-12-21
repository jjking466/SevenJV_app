import SwiftUI
import WebKit

/// 原站页兜底（直取失败时用）：加载原详情页或官网 embed HTML。
struct OriginalPageView: UIViewRepresentable {
    var urlString: String?
    var html: String?
    var baseURL: String

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = Network.userAgent
        webView.isOpaque = false
        webView.backgroundColor = .black
        load(webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    private func load(_ webView: WKWebView) {
        if let html, !html.isEmpty {
            webView.loadHTMLString(html, baseURL: URL(string: baseURL))
        } else if let urlString, let url = URL(string: urlString) {
            webView.load(URLRequest(url: url))
        }
    }
}
