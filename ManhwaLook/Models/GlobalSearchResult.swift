import Foundation

struct GlobalSearchResult: Identifiable, Codable {
    let id: Int
    let title: String
    let thumbnailUrl: String?
    let source: MangaSource?
    
    var coverURL: URL? {
        guard let thumbnailUrl = thumbnailUrl else { return nil }
        if thumbnailUrl.hasPrefix("http") {
            return URL(string: thumbnailUrl)
        } else {
            return URL(string: "http://10.0.0.17:4567\(thumbnailUrl)")
        }
    }
}

struct MangaSource: Codable {
    let id: String
    let name: String
}
