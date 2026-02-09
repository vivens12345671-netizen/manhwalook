import Foundation

struct AidokuManga: Identifiable, Codable {
    let id: String // Usually the URL of the manga
    let title: String
    var coverUrl: String
    let sourceId: String // "eu.kanade.tachiyomi..."
    
    var author: String?
    var description: String?
    var status: String?
    var genre: [String]?
}

struct AidokuChapter: Identifiable, Codable {
    let id: String // Usually the URL of the chapter
    let title: String
    let date: String
    let sourceId: String
    let mangaId: String
}

struct AidokuPage: Identifiable, Codable {
    var id: Int { index }
    let index: Int
    let url: String
    let base64: String?
}
