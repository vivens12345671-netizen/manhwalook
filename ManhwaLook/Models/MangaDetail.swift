import Foundation

struct MangaSourceInfo: Codable {
    let id: String
    let name: String
}

struct MangaDetail: Codable, Identifiable {
    let id: Int
    let title: String
    let thumbnailUrl: String?
    let description: String?
    let author: String?
    let artist: String?
    let genre: [String]?
    let status: String?
    let source: MangaSourceInfo?
    
    var coverURL: URL? {
        guard let thumbnailUrl = thumbnailUrl else { return nil }
        if thumbnailUrl.hasPrefix("http") {
            return URL(string: thumbnailUrl)
        } else {
            return URL(string: "http://10.0.0.17:4567\(thumbnailUrl)")
        }
    }
}
