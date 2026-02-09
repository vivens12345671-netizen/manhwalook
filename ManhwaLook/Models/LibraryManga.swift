import Foundation

struct LibraryManga: Identifiable, Codable {
    let id: String  // Changed to String for Aidoku compatibility
    let title: String
    let thumbnailUrl: String?
    let author: String?
    let sourceId: String
    let dateAdded: Date
    var lastReadAt: Date?
    var totalChapters: Int
    var unreadCount: Int
    var category: MangaCategory
    
    var coverURL: URL? {
        guard let thumbnailUrl = thumbnailUrl else { return nil }
        return URL(string: thumbnailUrl)
    }
}
