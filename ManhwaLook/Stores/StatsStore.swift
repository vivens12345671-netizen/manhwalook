import Foundation

@MainActor
class StatsStore: ObservableObject {
    @Published var stats: ReadingStats = ReadingStats()
    @Published var recentlyRead: [RecentlyReadItem] = []
    
    private let statsKey = "reading_stats_v2"
    private let recentlyReadKey = "recently_read_v2"
    private let maxRecentItems = 20
    
    private var sessionStartTime: Date?
    private var currentChapterId: String?
    
    init() {
        loadStats()
        loadRecentlyRead()
        updateStreak()
    }
    
    func startReadingSession(chapterId: String) {
        sessionStartTime = Date()
        currentChapterId = chapterId
    }
    
    func endReadingSession() {
        guard let startTime = sessionStartTime else { return }
        
        let duration = Int(Date().timeIntervalSince(startTime))
        stats.totalReadingTimeSeconds += duration
        
        sessionStartTime = nil
        currentChapterId = nil
        
        saveStats()
    }
    
    func recordChapterRead(mangaId: String, mangaTitle: String, thumbnailUrl: String?, chapterId: String, chapterName: String, pageCount: Int) {
        stats.totalChaptersRead += 1
        stats.totalPagesRead += pageCount
        stats.lastReadDate = Date()
        
        let today = ReadingStats.dateString(from: Date())
        stats.dailyReadingHistory[today, default: 0] += 1
        
        updateStreak()
        
        addToRecentlyRead(
            mangaId: mangaId,
            mangaTitle: mangaTitle,
            thumbnailUrl: thumbnailUrl,
            chapterId: chapterId,
            chapterName: chapterName
        )
        
        saveStats()
        
        HapticManager.shared.success()
    }
    
    func recordMangaCompleted() {
        stats.totalMangaRead += 1
        saveStats()
        HapticManager.shared.success()
    }
    
    private func addToRecentlyRead(mangaId: String, mangaTitle: String, thumbnailUrl: String?, chapterId: String, chapterName: String) {
        recentlyRead.removeAll { $0.mangaId == mangaId }
        
        let item = RecentlyReadItem(
            mangaId: mangaId,
            mangaTitle: mangaTitle,
            thumbnailUrl: thumbnailUrl,
            chapterId: chapterId,
            chapterName: chapterName,
            readAt: Date()
        )
        recentlyRead.insert(item, at: 0)
        
        if recentlyRead.count > maxRecentItems {
            recentlyRead = Array(recentlyRead.prefix(maxRecentItems))
        }
        
        saveRecentlyRead()
    }
    
    func clearRecentlyRead() {
        recentlyRead.removeAll()
        saveRecentlyRead()
    }
    
    private func updateStreak() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        guard let lastRead = stats.lastReadDate else {
            stats.readingStreak = 0
            return
        }
        
        let lastReadDay = calendar.startOfDay(for: lastRead)
        let daysDiff = calendar.dateComponents([.day], from: lastReadDay, to: today).day ?? 0
        
        if daysDiff == 0 {
            if stats.readingStreak == 0 {
                stats.readingStreak = 1
            }
        } else if daysDiff == 1 {
            stats.readingStreak += 1
        } else {
            stats.readingStreak = 1
        }
        
        if stats.readingStreak > stats.longestStreak {
            stats.longestStreak = stats.readingStreak
        }
    }
    
    func setWeeklyGoal(_ goal: Int) {
        stats.weeklyGoal = max(1, goal)
        saveStats()
    }
    
    func setMonthlyGoal(_ goal: Int) {
        stats.monthlyGoal = max(1, goal)
        saveStats()
    }
    
    private func saveStats() {
        if let data = try? JSONEncoder().encode(stats) {
            UserDefaults.standard.set(data, forKey: statsKey)
        }
    }
    
    private func loadStats() {
        if let data = UserDefaults.standard.data(forKey: statsKey),
           let decoded = try? JSONDecoder().decode(ReadingStats.self, from: data) {
            stats = decoded
        }
    }
    
    private func saveRecentlyRead() {
        if let data = try? JSONEncoder().encode(recentlyRead) {
            UserDefaults.standard.set(data, forKey: recentlyReadKey)
        }
    }
    
    private func loadRecentlyRead() {
        if let data = UserDefaults.standard.data(forKey: recentlyReadKey),
           let decoded = try? JSONDecoder().decode([RecentlyReadItem].self, from: data) {
            recentlyRead = decoded
        }
    }
    
    func resetStats() {
        stats = ReadingStats()
        saveStats()
    }
}
