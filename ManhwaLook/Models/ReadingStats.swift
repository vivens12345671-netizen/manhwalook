import Foundation

struct ReadingStats: Codable {
    var totalMangaRead: Int = 0
    var totalChaptersRead: Int = 0
    var totalPagesRead: Int = 0
    var totalReadingTimeSeconds: Int = 0
    var readingStreak: Int = 0
    var longestStreak: Int = 0
    var lastReadDate: Date?
    var dailyReadingHistory: [String: Int] = [:]
    var weeklyGoal: Int = 10
    var monthlyGoal: Int = 50
    
    var totalReadingTimeFormatted: String {
        let hours = totalReadingTimeSeconds / 3600
        let minutes = (totalReadingTimeSeconds % 3600) / 60
        
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(minutes)m"
        }
    }
    
    var chaptersThisWeek: Int {
        let calendar = Calendar.current
        let now = Date()
        let weekAgo = calendar.date(byAdding: .day, value: -7, to: now) ?? now
        
        return dailyReadingHistory.reduce(0) { total, entry in
            if let date = dateFromString(entry.key), date >= weekAgo {
                return total + entry.value
            }
            return total
        }
    }
    
    var chaptersThisMonth: Int {
        let calendar = Calendar.current
        let now = Date()
        let monthAgo = calendar.date(byAdding: .day, value: -30, to: now) ?? now
        
        return dailyReadingHistory.reduce(0) { total, entry in
            if let date = dateFromString(entry.key), date >= monthAgo {
                return total + entry.value
            }
            return total
        }
    }
    
    var weeklyProgress: Double {
        guard weeklyGoal > 0 else { return 0 }
        return min(Double(chaptersThisWeek) / Double(weeklyGoal), 1.0)
    }
    
    var monthlyProgress: Double {
        guard monthlyGoal > 0 else { return 0 }
        return min(Double(chaptersThisMonth) / Double(monthlyGoal), 1.0)
    }
    
    private func dateFromString(_ string: String) -> Date? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: string)
    }
    
    static func dateString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}

struct RecentlyReadItem: Codable, Identifiable {
    let mangaId: String
    let mangaTitle: String
    let thumbnailUrl: String?
    let chapterId: String
    let chapterName: String
    let readAt: Date
    
    var id: String { mangaId }
    
    var coverURL: URL? {
        guard let thumbnailUrl = thumbnailUrl else { return nil }
        return URL(string: thumbnailUrl)
    }
    
    var timeAgo: String {
        let now = Date()
        let diff = Calendar.current.dateComponents([.minute, .hour, .day], from: readAt, to: now)
        
        if let days = diff.day, days > 0 {
            return days == 1 ? "Yesterday" : "\(days) days ago"
        } else if let hours = diff.hour, hours > 0 {
            return hours == 1 ? "1 hour ago" : "\(hours) hours ago"
        } else if let minutes = diff.minute, minutes > 0 {
            return minutes == 1 ? "1 min ago" : "\(minutes) mins ago"
        } else {
            return "Just now"
        }
    }
}
