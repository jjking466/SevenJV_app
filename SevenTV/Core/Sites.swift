import Foundation

/// 三站 URL 规则（与安卓 SevenTV 实测协议一致）。
enum SiteURLs {

    static func enc(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? s
    }

    /// 分类列表 URL（page 从 1 开始）。
    static func listURL(site: Site, category: Category, page: Int) -> String {
        switch site {
        case .av123:
            // 123AV https://123av.com/cn ：censored/uncensored/genres/amateur，中字走搜索。
            switch category {
            case .censored: return "https://123av.com/cn/censored?page=\(page)"
            case .uncensored: return "https://123av.com/cn/uncensored?page=\(page)"
            case .amateur: return "https://123av.com/cn/genres/amateur?page=\(page)"
            case .chinese: return "https://123av.com/cn/search?keyword=\(enc("中文字幕"))&page=\(page)"
            }
        case .hohoj:
            // HoHoJ：/search?type=censored/uncensored/chinese，素人走搜索，分页 p=。
            let path: String
            switch category {
            case .censored: path = "/search?type=censored&order=latest"
            case .uncensored: path = "/search?type=uncensored&order=latest"
            case .chinese: path = "/search?type=chinese&order=latest"
            case .amateur: path = "/search?text=\(enc("素人"))&order=latest"
            }
            return "https://hohoj.tv" + path + "&p=\(page)"
        case .helloAV:
            // HelloAVGirls 官方 API：labels 有码8/无码9/中字17，素人 word 搜索，每页 30。
            switch category {
            case .censored: return helloAPIURL(label: "8", word: nil, page: page)
            case .uncensored: return helloAPIURL(label: "9", word: nil, page: page)
            case .chinese: return helloAPIURL(label: "17", word: nil, page: page)
            case .amateur: return helloAPIURL(label: nil, word: "素人", page: page)
            }
        }
    }

    /// 关键词搜索 URL。
    static func searchURL(site: Site, keyword: String, page: Int) -> String {
        switch site {
        case .av123:
            return "https://123av.com/cn/search?keyword=\(enc(keyword))&page=\(page)"
        case .hohoj:
            return "https://hohoj.tv/search?text=\(enc(keyword))&p=\(page)"
        case .helloAV:
            return helloAPIURL(label: nil, word: keyword, page: page)
        }
    }

    static func helloAPIURL(label: String?, word: String?, page: Int) -> String {
        var s = "https://helloavgirls.com/api/content?limit=30&offset=\(30 * max(0, page - 1))"
            + "&sort_by=id&order_by=desc&with_images=true"
        if let label { s += "&labels=\(label)" }
        if let word { s += "&word=\(enc(word))" }
        return s
    }

    /// 123AV embed（形如 https://host/e/{hash}）→ /stream?id={hash} 接口。
    static func av123StreamAPI(embedURL: String) -> String? {
        guard let u = URL(string: embedURL), let host = u.host else { return nil }
        let hash = u.lastPathComponent
        guard !hash.isEmpty else { return nil }
        return "\(u.scheme ?? "https")://\(host)/stream?id=\(hash)"
    }

    /// 123AV 流防盗链认 embed 域名 Referer。
    static func embedReferer(embedURL: String) -> String {
        guard let u = URL(string: embedURL), let host = u.host else { return "https://123av.com/" }
        return "\(u.scheme ?? "https")://\(host)/"
    }
}
