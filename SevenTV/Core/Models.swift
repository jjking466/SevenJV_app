import Foundation

/// 三站（MissAV 已按要求删除，勿加回）。
enum Site: String, CaseIterable, Codable, Identifiable {
    case av123 = "av123"
    case hohoj = "hohoj"
    case helloAV = "helloav"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .av123: return "123AV"
        case .hohoj: return "HoHoJ"
        case .helloAV: return "HelloAVGirls"
        }
    }

    var shortName: String {
        switch self {
        case .av123: return "123"
        case .hohoj: return "HoHoJ"
        case .helloAV: return "Hello"
        }
    }

    var baseURL: String {
        switch self {
        case .av123: return "https://123av.com"
        case .hohoj: return "https://hohoj.tv"
        case .helloAV: return "https://helloavgirls.com"
        }
    }

    var referer: String { baseURL + "/" }

    /// 列表每页条数（HelloAVGirls 官方 API 每页 30；其余两站由官网决定）。
    var pageSizeHint: Int {
        switch self {
        case .helloAV: return 30
        case .hohoj: return 24
        case .av123: return 24
        }
    }
}

/// 四分类：有码 / 无码 / 素人 / 中字。
enum Category: String, CaseIterable, Identifiable {
    case censored, uncensored, amateur, chinese

    var id: String { rawValue }

    var title: String {
        switch self {
        case .censored: return "有码"
        case .uncensored: return "无码"
        case .amateur: return "素人"
        case .chinese: return "中字"
        }
    }

    var icon: String {
        switch self {
        case .censored: return "lock.fill"
        case .uncensored: return "lock.open.fill"
        case .amateur: return "person.fill"
        case .chinese: return "captions.bubble.fill"
        }
    }
}

/// 列表条目（同时用作收藏持久化模型）。
struct VideoItem: Identifiable, Codable, Hashable {
    var site: Site
    /// 番号（提取不到时为站内 id）。
    var code: String
    var title: String
    /// 详情页 URL（HelloAVGirls 为 API 详情 URL）。
    var detailURL: String
    var coverURL: String?
    /// 时长文本（官网给出时才有，如 "1:59:32"）。
    var duration: String?

    var id: String { site.rawValue + "|" + detailURL }
}

/// 详情页数据。
struct VideoDetail {
    var title: String
    var code: String
    var coverURL: String?
    /// 信息行：(标签, 值)，如发布日期/时长/厂商。
    var infos: [(String, String)] = []
    var actors: [String] = []
    var genres: [String] = []
    var screenshots: [String] = []
    /// 播放源登记：123AV/HoHoJ 为 embed URL，HelloAVGirls 为拼好的直链流。
    var sourceURL: String?
    /// HelloAVGirls 官网 embed HTML（原站页兜底用）。
    var originalHTML: String?
    /// 原站详情页 URL（原站页兜底用）。
    var originalURL: String?
}

/// 解析好的可播流（源1直取 m3u8）。
struct PlayableStream {
    var url: URL
    /// 播放 m3u8/分片时要带的 Referer（123AV 认 embed 域名，勿用 123av.com）。
    var referer: String
}

enum SiteError: LocalizedError {
    case http(Int, String)
    case empty(String)
    case parse(String)
    case stream(String)

    var errorDescription: String? {
        switch self {
        case .http(let code, let what): return "\(what) HTTP \(code)"
        case .empty(let what): return "\(what) 响应为空"
        case .parse(let what): return what
        case .stream(let what): return what
        }
    }
}
