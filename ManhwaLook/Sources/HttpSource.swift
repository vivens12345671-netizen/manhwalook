import Foundation
import SwiftSoup

public enum FilterType {
    case text, select, sort, checkbox
}

public protocol Filter {
    var type: FilterType { get }
    var name: String { get }
    var state: Any { get set }
}

public protocol HttpSource {
    var id: String { get }      // The pkg name (e.g. eu.kanade.tachiyomi.extension.en.asurascans)
    var name: String { get }    // "Asura Scans"
    var baseUrl: String { get } // "https://asuracomic.net"
    var lang: String { get }    // "en"
    var supportsLatest: Bool { get }
    
    // Core functionality
    func fetchPopularManga(page: Int) async throws -> (mangas: [AidokuManga], hasNextPage: Bool)
    func fetchLatestUpdates(page: Int) async throws -> (mangas: [AidokuManga], hasNextPage: Bool)
    func fetchSearchManga(query: String, page: Int, filters: [Filter]) async throws -> (mangas: [AidokuManga], hasNextPage: Bool)
    func fetchMangaDetails(manga: AidokuManga) async throws -> AidokuManga
    func fetchChapterList(manga: AidokuManga) async throws -> [AidokuChapter]
    func fetchPageList(chapter: AidokuChapter) async throws -> [AidokuPage]
    
    // Header management
    func headers() -> [String: String]
}

// Default implementations
extension HttpSource {
    public func headers() -> [String: String] {
        return [
            "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
            "Referer": self.baseUrl
        ]
    }
}
