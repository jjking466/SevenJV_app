import Foundation

/// 轻量 HTML/文本工具（零第三方依赖，正则解析）。
enum HTML {

    static func regex(_ pattern: String, in text: String,
                      options: NSRegularExpression.Options = [.caseInsensitive]) -> [NSTextCheckingResult] {
        guard let re = try? NSRegularExpression(pattern: pattern, options: options) else { return [] }
        return re.matches(in: text, range: NSRange(text.startIndex..., in: text))
    }

    static func group(_ match: NSTextCheckingResult, _ index: Int, in text: String) -> String? {
        guard index < match.numberOfRanges, let r = Range(match.range(at: index), in: text) else { return nil }
        return String(text[r])
    }

    /// 取第一个匹配的第 1 组。
    static func first(_ pattern: String, in text: String) -> String? {
        guard let m = regex(pattern, in: text).first else { return nil }
        return group(m, 1, in: text)
    }

    /// 去标签 + 还原常见实体 + 压缩空白。
    static func stripTags(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        t = unescapeEntities(t)
        return t.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func unescapeEntities(_ s: String) -> String {
        s.replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&#38;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&nbsp;", with: " ")
    }

    /// 还原 JS/JSON 转义（123AV embed 藏在 JSON.parse 的 \u0022 转义里）。
    static func unescapeJS(_ s: String) -> String {
        var t = s
        for _ in 0..<3 {
            t = t.replacingOccurrences(of: "\\\\u0022", with: "\"")
                .replacingOccurrences(of: "\\u0022", with: "\"")
                .replacingOccurrences(of: "\\\\u002f", with: "/")
                .replacingOccurrences(of: "\\u002f", with: "/")
                .replacingOccurrences(of: "\\\\u002F", with: "/")
                .replacingOccurrences(of: "\\u002F", with: "/")
                .replacingOccurrences(of: "\\\\/", with: "/")
                .replacingOccurrences(of: "\\/", with: "/")
                .replacingOccurrences(of: "&amp;", with: "&")
        }
        return t
    }

    /// 相对 URL 补全为绝对 URL。
    static func absolute(_ url: String?, base: String) -> String? {
        guard var u = url?.trimmingCharacters(in: .whitespacesAndNewlines), !u.isEmpty,
              !u.hasPrefix("data:") else { return nil }
        if u.hasPrefix("//") { u = "https:" + u }
        if u.hasPrefix("/") { u = base + u }
        return u
    }

    /// 从一段 HTML 里取封面图（data-original/data-src/data-lazy-src/src 依次试）。
    static func imageURL(in chunk: String, base: String) -> String? {
        for attr in ["data-original", "data-src", "data-lazy-src", "src"] {
            if let m = first("<img[^>]+\\b\(attr)=\"([^\"]+)\"", in: chunk),
               let abs = absolute(unescapeEntities(m), base: base) {
                return abs
            }
            if let m = first("<img[^>]+\\b\(attr)='([^']+)'", in: chunk),
               let abs = absolute(unescapeEntities(m), base: base) {
                return abs
            }
        }
        return nil
    }

    /// 从标题提取番号，如 ABC-123 / FC2-PPV-1234567。
    static func codeOf(_ title: String) -> String {
        if let m = first("\\b(FC2-PPV-\\d{5,7})\\b", in: title) { return m.uppercased() }
        if let m = first("\\b([A-Za-z]{2,6}-\\d{2,5})\\b", in: title) { return m.uppercased() }
        return ""
    }

    /// 清洗流 URL：HoHoJ FC2 文件名可含真实空格（如 "FC2-PPV 5019429.mp4/index.m3u8"），
    /// 必须编码后播放器才能请求；其余非法字符一并处理。已编码的 %XX 不重复编码。
    static func cleanStreamURL(_ raw: String) -> String {
        var u = unescapeJS(raw).trimmingCharacters(in: .whitespacesAndNewlines)
        if u.hasPrefix("//") { u = "https:" + u }
        let map: [(String, String)] = [
            (" ", "%20"), ("[", "%5B"), ("]", "%5D"), ("{", "%7B"), ("}", "%7D"),
            ("|", "%7C"), ("^", "%5E"), ("`", "%60"), ("<", "%3C"), (">", "%3E"),
            ("\"", "%22"),
        ]
        for (a, b) in map { u = u.replacingOccurrences(of: a, with: b) }
        return u
    }
}
