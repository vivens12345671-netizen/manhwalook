import Foundation

struct Manga: Codable, Identifiable {
    let id: Int
    let title: String
    let thumbnailUrl: String?
    let genre: [String]?
    let source: MangaSourceRef?
    
    var coverURL: URL? {
        guard let thumbnailUrl = thumbnailUrl else { return nil }
        if thumbnailUrl.hasPrefix("http") {
            return URL(string: thumbnailUrl)
        } else {
            return URL(string: "http://10.0.0.17:4567\(thumbnailUrl)")
        }
    }
    
    var genreString: String? {
        genre?.joined(separator: ", ")
    }
}

struct MangaSourceRef: Codable {
    let id: String
}
