import Foundation

// MARK: - Madara Theme Implementation
// Covers ~40% of Tachiyomi sources using Madara CMS

class MadaraTheme: HttpSource {
    let baseURL: String
    let name: String
    let id: String
    
    init(baseURL: String, name: String, id: String) {
        self.baseURL = baseURL
        self.name = name
        self.id = id
    }
    
    func getMangaList(filters: [Filter], page: Int) async throws -> [AidokuManga] {
        var url = baseURL
        if !url.hasSuffix("/") {
            url += "/"
        }
        url += "page/\(page)/"
        
        // Apply filters (simplified - real implementation would parse filter params)
        let html = try await getHTML(url: url)
        return parseMangaList(html: html)
    }
    
    func getMangaDetails(mangaId: String) async throws -> AidokuManga {
        let url = baseURL + mangaId
        let html = try await getHTML(url: url)
        return parseMangaDetails(html: html, mangaId: mangaId)
    }
    
    func getChapterList(mangaId: String) async throws -> [AidokuChapter] {
        let url = baseURL + mangaId
        let html = try await getHTML(url: url)
        return parseChapterList(html: html, mangaId: mangaId)
    }
    
    func getPageList(mangaId: String, chapterId: String) async throws -> [AidokuPage] {
        let url = baseURL + chapterId
        let html = try await getHTML(url: url)
        return parsePageList(html: html)
    }
    
    func searchManga(query: String, page: Int) async throws -> [AidokuManga] {
        var url = baseURL
        if !url.hasSuffix("/") {
            url += "/"
        }
        url += "page/\(page)/?s=\(query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query)"
        
        let html = try await getHTML(url: url)
        return parseMangaList(html: html)
    }
    
    // MARK: - Parsing Helpers
    
    private func parseMangaList(html: String) -> [AidokuManga] {
        var manga: [AidokuManga] = []
        
        // Madara typically uses: <div class="manga"> or <article class="item-summary">
        // This is a simplified parser - real implementation would use proper HTML parsing
        let pattern = #"<div[^>]*class="[^"]*manga[^"]*"[^>]*>[\s\S]*?</div>"#
        let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
        
        if let regex = regex {
            let range = NSRange(html.startIndex..., in: html)
            let matches = regex.matches(in: html, options: [], range: range)
            
            for match in matches {
                if let matchRange = Range(match.range, in: html) {
                    let mangaHTML = String(html[matchRange])
                    if let parsed = parseMangaItem(html: mangaHTML) {
                        manga.append(parsed)
                    }
                }
            }
        }
        
        return manga
    }
    
    private func parseMangaItem(html: String) -> AidokuManga? {
        // Extract title and URL from <a> tag
        let titlePattern = #"<a[^>]*href="([^"]+)"[^>]*>[\s\S]*?<h3[^>]*>([^<]+)</h3>"#
        let regex = try? NSRegularExpression(pattern: titlePattern, options: [.caseInsensitive])
        
        guard let regex = regex,
              let match = regex.firstMatch(in: html, options: [], range: NSRange(html.startIndex..., in: html)),
              match.numberOfRanges >= 3,
              let urlRange = Range(match.range(at: 1), in: html),
              let titleRange = Range(match.range(at: 2), in: html) else {
            return nil
        }
        
        let url = String(html[urlRange])
        let title = String(html[titleRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Extract cover image
        let coverPattern = #"<img[^>]*src="([^"]+)"[^>]*>#
        let coverRegex = try? NSRegularExpression(pattern: coverPattern, options: [.caseInsensitive])
        var cover: String? = nil
        
        if let coverRegex = coverRegex,
           let coverMatch = coverRegex.firstMatch(in: html, options: [], range: NSRange(html.startIndex..., in: html)),
           coverMatch.numberOfRanges >= 2,
           let coverRange = Range(coverMatch.range(at: 1), in: html) {
            cover = String(html[coverRange])
        }
        
        // Extract manga ID from URL
        let mangaId = url.replacingOccurrences(of: baseURL, with: "").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        
        return AidokuManga(
            id: mangaId.isEmpty ? UUID().uuidString : mangaId,
            title: title,
            author: nil,
            artist: nil,
            description: nil,
            tags: nil,
            cover: cover,
            url: url,
            status: nil,
            nsfw: nil,
            viewer: nil
        )
    }
    
    private func parseMangaDetails(html: String, mangaId: String) -> AidokuManga {
        // Extract full details from manga page
        let titlePattern = #"<h1[^>]*>([^<]+)</h1>"#
        let titleRegex = try? NSRegularExpression(pattern: titlePattern, options: [.caseInsensitive])
        var title = mangaId
        
        if let titleRegex = titleRegex,
           let match = titleRegex.firstMatch(in: html, options: [], range: NSRange(html.startIndex..., in: html)),
           match.numberOfRanges >= 2,
           let titleRange = Range(match.range(at: 1), in: html) {
            title = String(html[titleRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        
        // Extract description
        let descPattern = #"<div[^>]*class="[^"]*description[^"]*"[^>]*>([\s\S]*?)</div>"#
        let descRegex = try? NSRegularExpression(pattern: descPattern, options: [.caseInsensitive])
        var description: String? = nil
        
        if let descRegex = descRegex,
           let match = descRegex.firstMatch(in: html, options: [], range: NSRange(html.startIndex..., in: html)),
           match.numberOfRanges >= 2,
           let descRange = Range(match.range(at: 1), in: html) {
            description = String(html[descRange])
                .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        
        // Extract cover
        let coverPattern = #"<img[^>]*class="[^"]*wp-post-image[^"]*"[^>]*src="([^"]+)"#
        let coverRegex = try? NSRegularExpression(pattern: coverPattern, options: [.caseInsensitive])
        var cover: String? = nil
        
        if let coverRegex = coverRegex,
           let match = coverRegex.firstMatch(in: html, options: [], range: NSRange(html.startIndex..., in: html)),
           match.numberOfRanges >= 2,
           let coverRange = Range(match.range(at: 1), in: html) {
            cover = String(html[coverRange])
        }
        
        return AidokuManga(
            id: mangaId,
            title: title,
            author: nil,
            artist: nil,
            description: description,
            tags: nil,
            cover: cover,
            url: baseURL + mangaId,
            status: nil,
            nsfw: nil,
            viewer: nil
        )
    }
    
    private func parseChapterList(html: String, mangaId: String) -> [AidokuChapter] {
        var chapters: [AidokuChapter] = []
        
        // Madara chapters are typically in: <li class="wp-manga-chapter">
        let pattern = #"<li[^>]*class="[^"]*wp-manga-chapter[^"]*"[^>]*>[\s\S]*?</li>"#
        let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
        
        if let regex = regex {
            let range = NSRange(html.startIndex..., in: html)
            let matches = regex.matches(in: html, options: [], range: range)
            
            for (index, match) in matches.enumerated() {
                if let matchRange = Range(match.range, in: html) {
                    let chapterHTML = String(html[matchRange])
                    if let chapter = parseChapterItem(html: chapterHTML, index: index) {
                        chapters.append(chapter)
                    }
                }
            }
        }
        
        return chapters.reversed() // Most recent first
    }
    
    private func parseChapterItem(html: String, index: Int) -> AidokuChapter? {
        // Extract chapter URL and title
        let pattern = #"<a[^>]*href="([^"]+)"[^>]*>([^<]+)</a>"#
        let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
        
        guard let regex = regex,
              let match = regex.firstMatch(in: html, options: [], range: NSRange(html.startIndex..., in: html)),
              match.numberOfRanges >= 3,
              let urlRange = Range(match.range(at: 1), in: html),
              let titleRange = Range(match.range(at: 2), in: html) else {
            return nil
        }
        
        let url = String(html[urlRange])
        let title = String(html[titleRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Extract chapter number from title
        let chapterNumPattern = #"(\d+(?:\.\d+)?)"#
        let chapterRegex = try? NSRegularExpression(pattern: chapterNumPattern, options: [])
        var chapterNum: Float? = nil
        
        if let chapterRegex = chapterRegex,
           let chapterMatch = chapterRegex.firstMatch(in: title, options: [], range: NSRange(title.startIndex..., in: title)),
           chapterMatch.numberOfRanges >= 2,
           let numRange = Range(chapterMatch.range(at: 1), in: title),
           let num = Float(String(title[numRange])) {
            chapterNum = num
        }
        
        let chapterId = url.replacingOccurrences(of: baseURL, with: "").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        
        return AidokuChapter(
            id: chapterId.isEmpty ? "\(index)" : chapterId,
            title: title,
            scanlator: nil,
            lang: nil,
            chapter: chapterNum ?? Float(index),
            volume: nil,
            dateUpload: nil,
            url: url
        )
    }
    
    private func parsePageList(html: String) -> [AidokuPage] {
        var pages: [AidokuPage] = []
        
        // Madara pages are typically in: <img class="wp-manga-chapter-img">
        let pattern = #"<img[^>]*class="[^"]*wp-manga-chapter-img[^"]*"[^>]*src="([^"]+)"#
        let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
        
        if let regex = regex {
            let range = NSRange(html.startIndex..., in: html)
            let matches = regex.matches(in: html, options: [], range: range)
            
            for (index, match) in matches.enumerated() {
                if match.numberOfRanges >= 2,
                   let urlRange = Range(match.range(at: 1), in: html) {
                    let url = String(html[urlRange])
                    pages.append(AidokuPage(index: index, url: url, base64: nil, text: nil))
                }
            }
        }
        
        return pages
    }
}
