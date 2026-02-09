import Foundation

struct ReadingProgress: Codable, Hashable {
    let mangaId: Int
    let chapterId: Int
    var pageIndex: Int
    var isCompleted: Bool
    var lastReadAt: Date
}
