import Foundation

/// URLSession 直连请求（带 UA / Referer / 语言头，与安卓实测一致）。
enum Network {
    static let userAgent =
        "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 "
        + "(KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    private static let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        cfg.timeoutIntervalForResource = 40
        cfg.httpAdditionalHeaders = [
            "User-Agent": userAgent,
            "Accept-Language": "zh-CN,zh;q=0.8,en;q=0.6",
        ]
        return URLSession(configuration: cfg)
    }()

    /// GET 文本（HTML/JSON/取流响应）。非 2xx 抛 SiteError.http。
    static func getText(_ urlString: String, referer: String, acceptJSON: Bool = false) async throws -> String {
        guard let url = URL(string: urlString) else { throw SiteError.parse("URL 无效：\(urlString)") }
        var req = URLRequest(url: url)
        req.setValue(referer, forHTTPHeaderField: "Referer")
        req.setValue(acceptJSON ? "application/json" : "text/html,application/xhtml+xml",
                     forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: req)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        AppLog.shared.log("GET \(url.host ?? "?")\(url.path) → HTTP \(code)，\(data.count) 字节")
        guard (200..<300).contains(code) else {
            throw SiteError.http(code, url.host ?? "请求")
        }
        let text = String(decoding: data, as: UTF8.self)
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw SiteError.empty(url.host ?? "请求")
        }
        return text
    }

    /// 快速探测流 URL 是否可用（HelloAVGirls v1~v6 域名探测，3 秒超时）。
    /// 返回 HTTP 状态码，超时/异常返回 0。
    static func probeStatus(_ urlString: String, referer: String) async -> Int {
        guard let url = URL(string: urlString) else { return 0 }
        var req = URLRequest(url: url, timeoutInterval: 3)
        req.setValue(referer, forHTTPHeaderField: "Referer")
        do {
            let (_, response) = try await session.data(for: req)
            return (response as? HTTPURLResponse)?.statusCode ?? 0
        } catch {
            return 0
        }
    }
}
