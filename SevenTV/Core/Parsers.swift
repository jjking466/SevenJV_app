import Foundation

/// 三站列表/详情解析 + 源1直取 m3u8（协议与安卓 SevenTV 实测一致）。
enum SiteService {

    // MARK: - 列表

    static func fetchList(site: Site, category: Category, keyword: String?, page: Int) async throws -> [VideoItem] {
        let url: String
        if let keyword, !keyword.trimmingCharacters(in: .whitespaces).isEmpty {
            url = SiteURLs.searchURL(site: site, keyword: keyword, page: page)
        } else {
            url = SiteURLs.listURL(site: site, category: category, page: page)
        }
        let body = try await Network.getText(url, referer: site.referer,
                                             acceptJSON: site == .helloAV)
        let items: [VideoItem]
        switch site {
        case .av123: items = parse123List(body)
        case .hohoj: items = parseHohojList(body)
        case .helloAV: items = try parseHelloList(body)
        }
        AppLog.shared.log("\(site.name) 列表第 \(page) 页解析 \(items.count) 条")
        if items.isEmpty {
            throw SiteError.parse("\(site.name) 未解析到条目（可能被验证拦截或该页无数据）")
        }
        return items
    }

    /// 123AV 列表：.card 卡片，a[href*=/cn/v/]，标题 .card__title，时长 .card__dur。
    /// 正则按详情链接切块提取，避免依赖 DOM 结构细节。
    static func parse123List(_ html: String) -> [VideoItem] {
        let pattern = "href=\"(/cn/v/[^\"]+)\""
        let matches = HTML.regex(pattern, in: html)
        var out: [VideoItem] = []
        var seen = Set<String>()
        for (i, m) in matches.enumerated() {
            guard let href = HTML.group(m, 1, in: html) else { continue }
            let slug = href.split(separator: "/").last.map(String.init) ?? href
            guard seen.insert(slug).inserted else { continue }
            // 卡片块：从本链接往前找一点（封面在链接内/附近），往后到下一个链接为止。
            let start = max(0, m.range.location - 600)
            let end = i + 1 < matches.count ? matches[i + 1].range.location : (html as NSString).length
            let ns = html as NSString
            let chunk = ns.substring(with: NSRange(location: start,
                                                   length: min(end, ns.length) - start))
            let cover = HTML.imageURL(in: chunk, base: "https://123av.com")
            var title = HTML.first("card__title[^>]*>\\s*<a[^>]*>([^<]+)</a>", in: chunk)
                ?? HTML.first("<img[^>]+alt=\"([^\"]+)\"", in: chunk)
                ?? slug.uppercased()
            title = HTML.stripTags(title)
            if title.isEmpty { title = slug.uppercased() }
            let duration = HTML.first("card__dur[^>]*>\\s*([0-9:]+)", in: chunk)
            let code = HTML.codeOf(title)
            out.append(VideoItem(site: .av123,
                                 code: code.isEmpty ? slug.uppercased() : code,
                                 title: title,
                                 detailURL: "https://123av.com" + href,
                                 coverURL: cover,
                                 duration: duration))
        }
        return out
    }

    /// HoHoJ 列表：.video-item，a[href*=/video?id=]，标题 .video-item-title。
    static func parseHohojList(_ html: String) -> [VideoItem] {
        let pattern = "href=\"[^\"]*/video\\?id=(\\d+)[^\"]*\""
        let matches = HTML.regex(pattern, in: html)
        var out: [VideoItem] = []
        var seen = Set<String>()
        let ns = html as NSString
        for (i, m) in matches.enumerated() {
            guard let id = HTML.group(m, 1, in: html), seen.insert(id).inserted else { continue }
            let start = max(0, m.range.location - 600)
            let end = i + 1 < matches.count ? matches[i + 1].range.location : ns.length
            let chunk = ns.substring(with: NSRange(location: start,
                                                   length: min(end, ns.length) - start))
            var title = HTML.first("video-item-title[^>]*>([^<]+)<", in: chunk)
                ?? HTML.first("<img[^>]+alt=\"([^\"]+)\"", in: chunk)
                ?? HTML.first("title=\"([^\"]+)\"", in: chunk)
                ?? ""
            title = HTML.stripTags(title)
            if title.isEmpty { continue }
            let cover = HTML.imageURL(in: chunk, base: "https://hohoj.tv")
            let code = HTML.codeOf(title)
            out.append(VideoItem(site: .hohoj,
                                 code: code.isEmpty ? id : code,
                                 title: title,
                                 detailURL: "https://hohoj.tv/video?id=\(id)",
                                 coverURL: cover,
                                 duration: nil))
        }
        return out
    }

    /// HelloAVGirls 列表：官方 API JSON 数组（id/title/cover）。
    static func parseHelloList(_ json: String) throws -> [VideoItem] {
        guard let data = json.data(using: .utf8),
              let arr = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            throw SiteError.parse("HelloAVGirls 列表 JSON 解析失败")
        }
        return arr.compactMap { o in
            guard let id = (o["id"] as? NSNumber)?.intValue, id > 0 else { return nil }
            let title = (o["title"] as? String) ?? ""
            return VideoItem(site: .helloAV,
                             code: HTML.codeOf(title),
                             title: title,
                             detailURL: "https://helloavgirls.com/api/content/\(id)",
                             coverURL: o["cover"] as? String,
                             duration: nil)
        }
    }

    // MARK: - 详情

    static func fetchDetail(item: VideoItem) async throws -> VideoDetail {
        let body = try await Network.getText(item.detailURL, referer: item.site.referer,
                                             acceptJSON: item.site == .helloAV)
        switch item.site {
        case .av123: return parse123Detail(body, fallback: item)
        case .hohoj: return parseHohojDetail(body, fallback: item)
        case .helloAV: return try parseHelloDetail(body, fallback: item)
        }
    }

    /// 123AV 详情：embed 藏在 player(JSON.parse('...')) 的 unicode 转义里，先还原再提取
    /// https://host/e/{hash}；封面在播放器 background-image（og:image 是站点 logo，勿用）。
    static func parse123Detail(_ html: String, fallback: VideoItem) -> VideoDetail {
        var title = fallback.title
        if let h1 = HTML.first("<h1[^>]*>([\\s\\S]*?)</h1>", in: html) {
            let t = HTML.stripTags(h1)
            if !t.isEmpty { title = t }
        }
        var cover = HTML.first("background-image:\\s*url\\('([^']+)'\\)", in: html)
            ?? HTML.first("background-image:\\s*url\\(\"([^\"]+)\"\\)", in: html)
        if cover == nil || cover!.contains("logo") { cover = fallback.coverURL }

        var detail = VideoDetail(title: title,
                                 code: HTML.codeOf(title).isEmpty ? fallback.code : HTML.codeOf(title),
                                 coverURL: cover,
                                 originalURL: fallback.detailURL)
        // 信息行 .watch__info-row 的 dt/dd。
        for m in HTML.regex("<dt[^>]*>([\\s\\S]*?)</dt>\\s*<dd[^>]*>([\\s\\S]*?)</dd>", in: html) {
            guard let rawLabel = HTML.group(m, 1, in: html),
                  let rawValue = HTML.group(m, 2, in: html) else { continue }
            let label = HTML.stripTags(rawLabel)
            let value = HTML.stripTags(rawValue)
            if label.contains("演员") {
                detail.actors = HTML.regex("<a[^>]*>([^<]+)</a>", in: rawValue)
                    .compactMap { HTML.group($0, 1, in: rawValue) }
                    .map { HTML.stripTags($0) }
                    .filter { !$0.isEmpty }
            } else if label.contains("类别") || label.contains("类型") {
                detail.genres = HTML.regex("<a[^>]*>([^<]+)</a>", in: rawValue)
                    .compactMap { HTML.group($0, 1, in: rawValue) }
                    .map { HTML.stripTags($0) }
                    .filter { !$0.isEmpty }
            } else if !label.isEmpty && !value.isEmpty {
                detail.infos.append((label, value))
            }
        }
        if detail.genres.isEmpty {
            var seen = Set<String>()
            for m in HTML.regex("href=\"/cn/genres/[^\"]+\"[^>]*>([^<]+)</a>", in: html) {
                if let g = HTML.group(m, 1, in: html) {
                    let name = HTML.stripTags(g)
                    if !name.isEmpty && seen.insert(name).inserted { detail.genres.append(name) }
                }
            }
        }
        // embed 提取（源1）。
        let unescaped = HTML.unescapeJS(html)
        var embeds: [String] = []
        for m in HTML.regex("https?://[^\"'\\s]+/e/[^\"'\\s?]+", in: unescaped) {
            if let e = HTML.group(m, 0, in: unescaped), !embeds.contains(e) { embeds.append(e) }
        }
        detail.sourceURL = embeds.first
        AppLog.shared.log("123AV 详情 embed：\(embeds.first ?? "未提取到")（共 \(embeds.count) 个）")
        return detail
    }

    /// HoHoJ 详情：iframe.player / 任意 /embed iframe / 全文正则 / 按详情 id 拼 embed。
    static func parseHohojDetail(_ html: String, fallback: VideoItem) -> VideoDetail {
        var title = fallback.title
        if let h1 = HTML.first("<h1[^>]*>([\\s\\S]*?)</h1>", in: html) {
            let t = HTML.stripTags(h1)
            if !t.isEmpty { title = t }
        }
        var cover = HTML.first("property=\"og:image\"[^>]*content=\"([^\"]+)\"", in: html)
            ?? HTML.first("content=\"([^\"]+)\"[^>]*property=\"og:image\"", in: html)
        if cover == nil || !(cover!.hasPrefix("http")) { cover = fallback.coverURL }

        var detail = VideoDetail(title: title,
                                 code: HTML.codeOf(title).isEmpty ? fallback.code : HTML.codeOf(title),
                                 coverURL: cover,
                                 originalURL: fallback.detailURL)
        if let date = HTML.first("(20\\d{2}-\\d{2}-\\d{2})", in: html) {
            detail.infos.append(("发布日期", date))
        }
        // 演员：/model?id=..&name=.. 链接。
        var seenActor = Set<String>()
        for m in HTML.regex("/model\\?id=\\d+&(?:amp;)?name=([^\"&<]+)", in: html) {
            if let raw = HTML.group(m, 1, in: html) {
                let name = (raw.removingPercentEncoding ?? raw).trimmingCharacters(in: .whitespaces)
                if !name.isEmpty && seenActor.insert(name).inserted { detail.actors.append(name) }
            }
        }
        // 分类：/ctg?id=..&name=.. 或 /main_ctg 链接。
        var seenGenre = Set<String>()
        for m in HTML.regex("/(?:main_)?ctg\\?id=\\d+&(?:amp;)?name=([^\"&<]+)", in: html) {
            if let raw = HTML.group(m, 1, in: html) {
                let name = (raw.removingPercentEncoding ?? raw)
                    .replacingOccurrences(of: "#", with: "")
                    .trimmingCharacters(in: .whitespaces)
                if !name.isEmpty && name.count <= 12 && seenGenre.insert(name).inserted {
                    detail.genres.append(name)
                }
            }
            if detail.genres.count >= 12 { break }
        }
        // 预览截图。
        var seenShot = Set<String>()
        for m in HTML.regex("https?://[^\"'\\s]+/media/preview/[^\"'\\s]+\\.jpg", in: html) {
            if let u = HTML.group(m, 0, in: html), seenShot.insert(u).inserted {
                detail.screenshots.append(u)
            }
            if detail.screenshots.count >= 12 { break }
        }
        // 播放源 embed。
        var embed: String?
        for m in HTML.regex("<iframe[^>]+(?:src|data-src)=\"([^\"]+)\"", in: html) {
            if let src = HTML.group(m, 1, in: html), src.contains("/embed") {
                embed = src
                break
            }
        }
        if embed == nil { embed = HTML.first("(/embed\\?id=\\d+)", in: html) }
        if embed == nil, let id = HTML.first("[?&]id=(\\d+)", in: fallback.detailURL) {
            embed = "/embed?id=\(id)"
        }
        detail.sourceURL = HTML.absolute(embed.map { HTML.unescapeEntities($0) }, base: "https://hohoj.tv")
        AppLog.shared.log("HoHoJ 详情 embed：\(detail.sourceURL ?? "未提取到")")
        return detail
    }

    /// HelloAVGirls 详情：官方 API JSON，拼流 base_link + id + video_options[0]。
    static func parseHelloDetail(_ json: String, fallback: VideoItem) throws -> VideoDetail {
        guard let data = json.data(using: .utf8),
              let o = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SiteError.parse("HelloAVGirls 详情 JSON 解析失败")
        }
        let title = (o["title"] as? String) ?? fallback.title
        var cover = o["cover"] as? String
        if cover == nil || cover!.isEmpty { cover = fallback.coverURL }
        var detail = VideoDetail(title: title,
                                 code: HTML.codeOf(title).isEmpty ? fallback.code : HTML.codeOf(title),
                                 coverURL: cover,
                                 originalURL: "https://helloavgirls.com/")
        if let embed = o["embed"] as? String, !embed.isEmpty {
            detail.originalHTML = embed
        }
        // video_options 可能是 JSON 字符串数组，也可能直接是数组。
        var option: String?
        if let raw = o["video_options"] as? String,
           let d = raw.data(using: .utf8),
           let arr = try? JSONSerialization.jsonObject(with: d) as? [Any],
           let first = arr.first as? String {
            option = first.replacingOccurrences(of: "\\/", with: "/")
        } else if let arr = o["video_options"] as? [Any], let first = arr.first as? String {
            option = first.replacingOccurrences(of: "\\/", with: "/")
        }
        let base = (o["base_link"] as? String) ?? ""
        let id = (o["id"] as? NSNumber)?.intValue ?? 0
        if !base.isEmpty, let option, !option.isEmpty, id > 0 {
            let trimmedBase = base.replacingOccurrences(of: "/+$", with: "", options: .regularExpression)
            detail.sourceURL = trimmedBase + "/\(id)" + (option.hasPrefix("/") ? option : "/" + option)
        }
        AppLog.shared.log("HelloAVGirls 详情拼流：\(detail.sourceURL ?? "失败")")
        return detail
    }

    // MARK: - 源1直取 m3u8

    /// 把详情登记的播放源解析成可播 m3u8（每次新鲜取源，不复用过期 token）。
    static func resolveStream(site: Site, sourceURL: String) async throws -> PlayableStream {
        switch site {
        case .av123:
            // GET {embed}/stream?id={hash} 返回含 m3u8 的响应；
            // m3u8/分片播放带 embed 域名 Referer（不认 123av.com）。
            guard let api = SiteURLs.av123StreamAPI(embedURL: sourceURL) else {
                throw SiteError.stream("123AV embed 地址无效：\(sourceURL)")
            }
            let body = try await Network.getText(api, referer: "https://123av.com/")
            guard let stream = extractStreamURL(from: body) else {
                throw SiteError.stream("123AV 取流响应未解析到 m3u8")
            }
            AppLog.shared.log("123AV m3u8：\(stream)")
            return PlayableStream(url: try makeURL(stream),
                                  referer: SiteURLs.embedReferer(embedURL: sourceURL))
        case .hohoj:
            // GET embed 页提取 m3u8（文件名可含空格，提取后编码）。
            let body = try await Network.getText(sourceURL, referer: "https://hohoj.tv/")
            guard let stream = extractStreamURL(from: body) else {
                throw SiteError.stream("HoHoJ embed 页未解析到 m3u8")
            }
            AppLog.shared.log("HoHoJ m3u8：\(stream)")
            return PlayableStream(url: try makeURL(stream), referer: "https://hohoj.tv/")
        case .helloAV:
            // 直链流：播放前探测流域名（原分配域名优先，再 v3/v4/v5/v1/v2/v6）。
            let chosen = try await probeHelloStream(sourceURL)
            AppLog.shared.log("HelloAVGirls m3u8：\(chosen)")
            return PlayableStream(url: try makeURL(chosen), referer: "https://helloavgirls.com/")
        }
    }

    private static func makeURL(_ s: String) throws -> URL {
        guard let u = URL(string: HTML.cleanStreamURL(s)) else {
            throw SiteError.stream("流地址无效：\(s)")
        }
        return u
    }

    /// HelloAVGirls 流域名探测：内容只在分配域名上，其它域名多为 404；
    /// 全部不可用快速报错，不让播放器长时间转圈。
    static func probeHelloStream(_ direct: String) async throws -> String {
        guard direct.contains("helloavgirls.com") else { return direct }
        var candidates = [direct]
        for host in ["v3.helloavgirls.com", "v4.helloavgirls.com", "v5.helloavgirls.com",
                     "v1.helloavgirls.com", "v2.helloavgirls.com", "v6.helloavgirls.com"] {
            let alt = direct.replacingOccurrences(of: "v\\d+\\.helloavgirls\\.com",
                                                  with: host, options: .regularExpression)
            if !candidates.contains(alt) { candidates.append(alt) }
        }
        var diag: [String] = []
        for url in candidates {
            let code = await Network.probeStatus(HTML.cleanStreamURL(url),
                                                 referer: "https://helloavgirls.com/")
            let host = URL(string: url)?.host ?? "?"
            diag.append("\(host)=\(code == 0 ? "超时" : String(code))")
            if code == 200 { return url }
        }
        throw SiteError.stream("HelloAVGirls 源站流域名不可用（\(diag.joined(separator: " "))），换一部或稍后再试")
    }

    /// 从取流响应/embed 页提取 m3u8/mp4 直链（引号内允许空格，防 FC2 文件名截断）。
    static func extractStreamURL(from response: String) -> String? {
        let text = HTML.unescapeJS(response)
        func isStream(_ u: String) -> Bool {
            let lower = u.lowercased()
            return lower.contains(".m3u8") || lower.contains(".mp4")
        }
        func firstStream(_ patterns: [String]) -> String? {
            for p in patterns {
                for m in HTML.regex(p, in: text) {
                    if let raw = HTML.group(m, 1, in: text) {
                        let cleaned = HTML.cleanStreamURL(raw)
                        if isStream(cleaned) { return cleaned }
                    }
                }
            }
            return nil
        }
        // 1) 明确字段/变量。
        if let u = firstStream([
            "(?:\"|')?(?:stream|hlsUrl|hls_url|videoSrc|video_url|playUrl|play_url|file|src|url)(?:\"|')?\\s*[:=]\\s*\"((?:https?:)?//[^\"]+)\"",
            "(?:\"|')?(?:stream|hlsUrl|hls_url|videoSrc|video_url|playUrl|play_url|file|src|url)(?:\"|')?\\s*[:=]\\s*'((?:https?:)?//[^']+)'",
            "<video[^>]+src\\s*=\\s*\"((?:https?:)?//[^\"]+)\"",
            "<video[^>]+src\\s*=\\s*'((?:https?:)?//[^']+)'",
            "<source[^>]+src\\s*=\\s*\"((?:https?:)?//[^\"]+)\"",
            "<source[^>]+src\\s*=\\s*'((?:https?:)?//[^']+)'",
        ]) { return u }
        // 2) 任意带引号的 m3u8/mp4（允许空格和查询串），优先 m3u8。
        if let u = firstStream([
            "\"((?:https?:)?//[^\"]+\\.m3u8(?:\\?[^\"]*)?)\"",
            "'((?:https?:)?//[^']+\\.m3u8(?:\\?[^']*)?)'",
            "\"((?:https?:)?//[^\"]+\\.mp4(?:/index\\.m3u8)?(?:\\?[^\"]*)?)\"",
            "'((?:https?:)?//[^']+\\.mp4(?:/index\\.m3u8)?(?:\\?[^']*)?)'",
        ]) { return u }
        // 3) 无引号兜底。
        return firstStream([
            "((?:https?:)?//[^\"'<>]+?\\.(?:m3u8|mp4)(?:/index\\.m3u8)?(?:\\?[^\"'<>\\s]*)?)",
        ])
    }
}
