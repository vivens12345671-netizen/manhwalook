import Foundation
import SwiftSoup

class MangaThemesiaSource: HttpSource {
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
        // Standard MangaThemesia endpoint
        guard let url = URL(string: "\(baseUrl)/manga/?page=\(page)&order=popular") else { throw URLError(.badURL) }
        
        let (data, _) = try await URLSession.shared.data(for: createRequest(url: url))
        let doc = try SwiftSoup.parse(String(decoding: data, as: UTF8.self))
        
        return try parseMangaList(doc: doc)
    }
    
    func fetchLatestUpdates(page: Int) async throws -> (mangas: [AidokuManga], hasNextPage: Bool) {
        guard let url = URL(string: "\(baseUrl)/manga/?page=\(page)&order=update") else { throw URLError(.badURL) }
        
        let (data, _) = try await URLSession.shared.data(for: createRequest(url: url))
        let doc = try SwiftSoup.parse(String(decoding: data, as: UTF8.self))
        
        return try parseMangaList(doc: doc)
    }
    
    func fetchSearchManga(query: String, page: Int, filters: [Filter]) async throws -> (mangas: [AidokuManga], hasNextPage: Bool) {
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        guard let url = URL(string: "\(baseUrl)/?s=\(encoded)&post_type=wp-manga") else { throw URLError(.badURL) }
        
        let (data, _) = try await URLSession.shared.data(for: createRequest(url: url))
        let doc = try SwiftSoup.parse(String(decoding: data, as: UTF8.self))
        
        return try parseMangaList(doc: doc)
    }
    
    func fetchMangaDetails(manga: AidokuManga) async throws -> AidokuManga {
        guard let url = URL(string: manga.id) else { throw URLError(.badURL) }
        
        let (data, _) = try await URLSession.shared.data(for: createRequest(url: url))
        let doc = try SwiftSoup.parse(String(decoding: data, as: UTF8.self))
        
        var updated = manga
        updated.author = try? doc.select(".author-content").text()
        updated.status = try? doc.select(".tsinfo .imptdt:contains(Status) i").text()
        updated.description = try? doc.select(".entry-content[itemprop=description]").text()
        
        return updated
    }
    
    func fetchChapterList(manga: AidokuManga) async throws -> [AidokuChapter] {
        guard let url = URL(string: manga.id) else { throw URLError(.badURL) }
        
        let (data, _) = try await URLSession.shared.data(for: createRequest(url: url))
        let doc = try SwiftSoup.parse(String(decoding: data, as: UTF8.self))
        
        var chapters: [AidokuChapter] = []
        let elements = try doc.select("#chapterlist li")
        
        for element in elements {
            let linkTag = try element.select("a")
            let url = try linkTag.attr("href")
            let title = try element.select(".chapternum").text()
            let date = try element.select(".chapterdate").text()
            
            let chapter = AidokuChapter(id: url, title: title, date: date, sourceId: self.id, mangaId: manga.id)
            chapters.append(chapter)
        }
        
        return chapters
    }
    
    func fetchPageList(chapter: AidokuChapter) async throws -> [AidokuPage] {
        guard let url = URL(string: chapter.id) else { throw URLError(.badURL) }
        
        let (data, _) = try await URLSession.shared.data(for: createRequest(url: url))
        let html = String(decoding: data, as: UTF8.self)
        
        // MangaThemesia stores images in a JSON object inside a script tag: ts_reader.run({...})
        // We use Regex to extract it.
        let pattern = #"ts_reader\.run\((.*?)\);"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []),
              let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
              let range = Range(match.range(at: 1), in: html) else {
            throw URLError(.cannotParseResponse)
        }
        
        let jsonString = String(html[range])
        guard let jsonData = jsonString.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let sources = json["sources"] as? [[String: Any]],
              let firstSource = sources.first,
              let images = firstSource["images"] as? [String] else {
            throw URLError(.cannotParseResponse)
        }
        
        return images.enumerated().map { (index, imgUrl) in
            AidokuPage(index: index, url: imgUrl, base64: nil)
        }
    }
    
    // MARK: - Helpers
    private func createRequest(url: URL) -> URLRequest {
        var req = URLRequest(url: url)
        req.allHTTPHeaderFields = headers()
        return req
    }
    
    private func parseMangaList(doc: Document) throws -> (mangas: [AidokuManga], hasNextPage: Bool) {
        let elements = try doc.select(".bsx")
        var mangas: [AidokuManga] = []
        
        for element in elements {
            let linkTag = try element.select("a")
            let url = try linkTag.attr("href")
            let title = try linkTag.attr("title")
            let img = try element.select("img").attr("src")
            
            // Standardize URL (sometimes they are lazy loaded)
            let finalImg = img.contains("data:image") ? try element.select("img").attr("data-src") : img
            
            mangas.append(AidokuManga(id: url, title: title, coverUrl: finalImg, sourceId: self.id))
        }
        
        let next = try doc.select(".next.page-numbers")
        return (mangas, !next.isEmpty())
    }
}
