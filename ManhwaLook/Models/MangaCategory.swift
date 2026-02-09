import SwiftUI

enum MangaCategory: String, CaseIterable, Codable {
    case none = "None"
    case reading = "Reading"
    case planToRead = "Plan to Read"
    case completed = "Completed"
    case onHold = "On Hold"
    case dropped = "Dropped"
    
    var icon: String {
        switch self {
        case .none: return "books.vertical"
        case .reading: return "book"
        case .planToRead: return "bookmark"
        case .completed: return "checkmark.circle"
        case .onHold: return "pause.circle"
        case .dropped: return "xmark.circle"
        }
    }
    
    var color: Color {
        switch self {
        case .none: return .gray
        case .reading: return .blue
        case .planToRead: return .orange
        case .completed: return .green
        case .onHold: return .yellow
        case .dropped: return .red
        }
    }
}
