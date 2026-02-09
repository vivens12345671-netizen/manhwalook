import Foundation

struct Chapter: Codable, Identifiable {
    let id: Int
    let name: String
    let chapterNumber: Float?
    let uploadDate: String?
    let isRead: Bool?
    let isDownloaded: Bool?
    let scanlator: String?
    
    var formattedDate: String? {
        guard let uploadDate = uploadDate, !uploadDate.isEmpty else { return nil }
        
        // Try parsing as timestamp (milliseconds string)
        if let timestamp = Double(uploadDate) {
            let date = Date(timeIntervalSince1970: timestamp / 1000)
            return formatDate(date)
        }
        
        // Try parsing as integer timestamp
        if let timestamp = Int64(uploadDate) {
            let date = Date(timeIntervalSince1970: Double(timestamp) / 1000)
            return formatDate(date)
        }
        
        // Try ISO8601
        let isoFormatter = ISO8601DateFormatter()
        if let date = isoFormatter.date(from: uploadDate) {
            return formatDate(date)
        }
        
        // Return as-is if can't parse
        return nil
    }
    
    var relativeDate: String? {
        guard let uploadDate = uploadDate, !uploadDate.isEmpty else { return nil }
        
        var date: Date?
        
        if let timestamp = Double(uploadDate) {
            date = Date(timeIntervalSince1970: timestamp / 1000)
        } else if let timestamp = Int64(uploadDate) {
            date = Date(timeIntervalSince1970: Double(timestamp) / 1000)
        }
        
        guard let validDate = date else { return nil }
        
        let now = Date()
        let diff = now.timeIntervalSince(validDate)
        
        let minute: Double = 60
        let hour: Double = 60 * minute
        let day: Double = 24 * hour
        let week: Double = 7 * day
        let month: Double = 30 * day
        let year: Double = 365 * day
        
        if diff < minute {
            return "Just now"
        } else if diff < hour {
            let mins = Int(diff / minute)
            return "\(mins) min\(mins == 1 ? "" : "s") ago"
        } else if diff < day {
            let hours = Int(diff / hour)
            return "\(hours) hour\(hours == 1 ? "" : "s") ago"
        } else if diff < week {
            let days = Int(diff / day)
            return "\(days) day\(days == 1 ? "" : "s") ago"
        } else if diff < month {
            let weeks = Int(diff / week)
            return "\(weeks) week\(weeks == 1 ? "" : "s") ago"
        } else if diff < year {
            let months = Int(diff / month)
            return "\(months) month\(months == 1 ? "" : "s") ago"
        } else {
            let years = Int(diff / year)
            return "\(years) year\(years == 1 ? "" : "s") ago"
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
}
