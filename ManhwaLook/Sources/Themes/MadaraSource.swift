import Foundation
import SwiftSoup

class MadaraSource: HttpSource {
    let id: String
    let name: String
    let baseUrl: String
    let lang: String
    let supportsLatest = true
    
    init(id: String, name: String, baseUrl: String, lang: String) {
        self.id = id
        self.name = name
        self.baseUrl = baseUrl
        self.lang = lang
    }
    
    func fetchPopularManga(page: Int) async throws -> (mangas: [AidokuManga], hasNextPage: Bool) {
        // Madara standard: /manga/?m_orderby=views
        guard let url = URL(string: "\(baseUrl)/manga/?m_orderby=views&page=\(page)") else {
            throw URLError(.badURL)
        }
        
        let (data, _) = try await URLSession.shared.data(for: createRequest(url: url))
        let doc = try SwiftSoup.parse(String(decoding: data, as: UTF8.self))
        
        return try parseMangaList(doc: doc)
    }
    
    func fetchLatestUpdates(page: Int) async throws -> (mangas: [AidokuManga], hasNextPage: Bool) {
        guard let url = URL(string: "\(baseUrl)/manga/?m_orderby=latest&page=\(page)") else {
            throw URLError(.badURL)
        }
        
        let (data, _) = try await URLSession.shared.data(for: createRequest(url: url))
        let doc = try SwiftSoup.parse(String(decoding: data, as: UTF8.self))
        
        return try parseMangaList(doc: doc)
    }
    
    func fetchSearchManga(query: String, page: Int, filters: [Filter]) async throws -> (mangas: [AidokuManga], hasNextPage: Bool) {
        let encodedQuery = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        guard let url = URL(string: "\(baseUrl)/?s=\(encodedQuery)&post_type=wp-manga") else {
             throw URLError(.badURL)
        }
        
        let (data, _) = try await URLSession.shared.data(for: createRequest(url: url))
        let doc = try SwiftSoup.parse(String(decoding: data, as: UTF8.self))
        
        return try parseMangaList(doc: doc)
    }
    
    func fetchMangaDetails(manga: AidokuManga) async throws -> AidokuManga {
        guard let url = URL(string: manga.id) else { throw URLError(.badURL) } // ID is the URL in Madara
        
        let (data, _) = try await URLSession.shared.data(for: createRequest(url: url))
        let doc = try SwiftSoup.parse(String(decoding: data, as: UTF8.self))
        
        var updatedManga = manga
        
        // CSS Selectors for Madara themes
        updatedManga.author = try? doc.select(".author-content").text()
        updatedManga.description = try? doc.select(".description-summary .summary__content, .manga-about").text()
        updatedManga.status = try? doc.select(".post-status .summary-content").text()
        if let thumb = try? doc.select(".summary_image img").attr("src"), !thumb.isEmpty {
             updatedManga.coverUrl = thumb
        }
        
        return updatedManga
    }
    
    func fetchChapterList(manga: AidokuManga) async throws -> [AidokuChapter] {
        guard let url = URL(string: manga.id) else { throw URLError(.badURL) }
        
        // Fetch the manga page first
        let (data, _) = try await URLSession.shared.data(for: createRequest(url: url))
        let doc = try SwiftSoup.parse(String(decoding: data, as: UTF8.self))
        
        var chapters: [AidokuChapter] = []
        
        // Madara stores chapters in <li> elements with class wp-manga-chapter
        // Note: Some sites load this via AJAX. For simplicity, we implement the basic HTML version first.
        let elements = try doc.select("li.wp-manga-chapter")
        
        for element in elements {
            let linkTag = try element.select("a")
            let url = try linkTag.attr("href")
            let title = try linkTag.text()
            let date = try element.select("span.chapter-release-date").text()
            
            // Madara ID is the URL
            let chapter = AidokuChapter(id: url, title: title, date: date, sourceId: self.id, mangaId: manga.id)
            chapters.append(chapter)
        }
        
        return chapters.reversed() // Usually we want oldest to newest or vice versa, adjust as needed
    }
    
    func fetchPageList(chapter: AidokuChapter) async throws -> [AidokuPage] {
        guard let url = URL(string: chapter.id) else { throw URLError(.badURL) }
        
        let (data, _) = try await URLSession.shared.data(for: createRequest(url: url))
        let doc = try SwiftSoup.parse(String(decoding: data, as: UTF8.self))
        
        let elements = try doc.select(".reading-content img")
        var pages: [AidokuPage] = []
        
        for (index, element) in elements.enumerated() {
            var src = try element.attr("src")
            // Handle lazy loading
            if src.isEmpty || src.contains("data:image") {
                src = try element.attr("data-src")
            }
            
            src = src.trimmingCharacters(in: .whitespacesAndNewlines)
            
            if let _ = URL(string: src) {
                // Note: AidokuPage might need a specific initializer adaptation
                let page = AidokuPage(index: index, url: src, base64: nil)
                pages.append(page)
            }
        }
        
        return pages
    }
    
    // MARK: - Helper Methods
    
    private func createRequest(url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        let headers = self.headers()
        for (key, value) in headers {
            request.addValue(value, forHTTPHeaderField: key)
        }
        return request
    }
    
    private func parseMangaList(doc: Document) throws -> (mangas: [AidokuManga], hasNextPage: Bool) {
        let elements = try doc.select("div.page-item-detail, div.c-tabs-item__content")
        var mangas: [AidokuManga] = []
        
        for element in elements {
            let titleElement = try element.select("div.post-title h3 a, div.post-title h5 a")
            let title = try titleElement.text()
            let link = try titleElement.attr("href")
            
            var img = try element.select("img").attr("src")
            if img.isEmpty || img.contains("data:image") {
                img = try element.select("img").attr("data-src")
            }
            
            // Removing text from image url for resizing (Madara specific)
            if let range = img.range(of: "?resize=") {
                img = String(img[..<range.lowerBound])
            }
            
            let manga = AidokuManga(id: link, title: title, coverUrl: img, sourceId: self.id)
            mangas.append(manga)
        }
        
        // Check for "Next" button
        let nav = try doc.select(".nav-links a.next, .wp-pagenavi .nextpostslink")
        let hasNext = !nav.isEmpty()
        
        return (mangas, hasNext)
    }
}
