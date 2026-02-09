import Foundation

struct ChapterReadStatus: Codable {
    let chapterId: String  // Changed to String for Aidoku compatibility
    let mangaId: String
    let readAt: Date
    let lastPageRead: Int
}

struct LibraryBackup: Codable {
    let library: [LibraryManga]
    let readChapters: [String: ChapterReadStatus]
    let searchHistory: [String]
    let backupDate: Date
    let version: Int
}

@MainActor
class LibraryStore: ObservableObject {
    @Published var library: [LibraryManga] = []
    @Published var readChapters: [String: ChapterReadStatus] = [:]
    @Published var searchHistory: [String] = []
    
    private let libraryKey = "library_manga_v2"
    private let readChaptersKey = "read_chapters_v2"
    private let searchHistoryKey = "search_history"
    
    init() {
        loadLibrary()
        loadReadChapters()
        loadSearchHistory()
    }
    
    // MARK: - Library Management (Aidoku style)
    
    func addToLibrary(manga: AidokuManga, sourceId: String, totalChapters: Int) {
        guard !isInLibrary(mangaId: manga.id) else { return }
        
        let libraryManga = LibraryManga(
            id: manga.id,
            title: manga.title,
            thumbnailUrl: manga.cover,
            author: manga.author,
            sourceId: sourceId,
            dateAdded: Date(),
            lastReadAt: nil,
            totalChapters: totalChapters,
            unreadCount: totalChapters,
            category: .none
        )
        
        library.append(libraryManga)
        saveLibrary()
        HapticManager.shared.success()
    }
    
    func removeFromLibrary(mangaId: String) {
        library.removeAll { $0.id == mangaId }
        saveLibrary()
    }
    
    func isInLibrary(mangaId: String) -> Bool {
        return library.contains { $0.id == mangaId }
    }
    
    func updateLastRead(mangaId: String) {
        if let index = library.firstIndex(where: { $0.id == mangaId }) {
            library[index].lastReadAt = Date()
            saveLibrary()
        }
    }
    
    // MARK: - Category Management
    
    func updateCategory(mangaId: String, category: MangaCategory) {
        if let index = library.firstIndex(where: { $0.id == mangaId }) {
            library[index].category = category
            saveLibrary()
        }
    }
    
    func getMangaByCategory(_ category: MangaCategory) -> [LibraryManga] {
        return library.filter { $0.category == category }
    }
    
    func getCategoryCounts() -> [MangaCategory: Int] {
        var counts: [MangaCategory: Int] = [:]
        counts[.none] = library.count
        
        for category in MangaCategory.allCases where category != .none {
            counts[category] = library.filter { $0.category == category }.count
        }
        
        return counts
    }
    
    // MARK: - Chapter Read Status
    
    func markChapterRead(chapterId: String, mangaId: String) {
        let status = ChapterReadStatus(
            chapterId: chapterId,
            mangaId: mangaId,
            readAt: Date(),
            lastPageRead: 0
        )
        readChapters[chapterId] = status
        
        updateUnreadCount(mangaId: mangaId)
        updateLastRead(mangaId: mangaId)
        autoUpdateCategory(mangaId: mangaId)
        saveReadChapters()
    }
    
    func markChapterUnread(chapterId: String) {
        if let status = readChapters[chapterId] {
            let mangaId = status.mangaId
            readChapters.removeValue(forKey: chapterId)
            updateUnreadCount(mangaId: mangaId)
            saveReadChapters()
        }
    }
    
    func isChapterRead(chapterId: String) -> Bool {
        return readChapters[chapterId] != nil
    }
    
    func markAllPreviousAsRead(currentChapter: AidokuChapter, allChapters: [AidokuChapter], mangaId: String) {
        let sortedChapters = allChapters.sorted { ($0.chapter ?? 0) < ($1.chapter ?? 0) }
        
        guard let currentNumber = currentChapter.chapter else { return }
        
        for chapter in sortedChapters {
            if let num = chapter.chapter, num <= currentNumber {
                if !isChapterRead(chapterId: chapter.id) {
                    let status = ChapterReadStatus(
                        chapterId: chapter.id,
                        mangaId: mangaId,
                        readAt: Date(),
                        lastPageRead: 0
                    )
                    readChapters[chapter.id] = status
                }
            }
        }
        
        updateUnreadCount(mangaId: mangaId)
        updateLastRead(mangaId: mangaId)
        saveReadChapters()
        HapticManager.shared.success()
    }
    
    func getReadCount(for chapters: [AidokuChapter]) -> Int {
        return chapters.filter { isChapterRead(chapterId: $0.id) }.count
    }
    
    func getNextUnreadChapter(mangaId: String, chapters: [AidokuChapter]) -> AidokuChapter? {
        let sortedChapters = chapters.sorted { ($0.chapter ?? 0) < ($1.chapter ?? 0) }
        return sortedChapters.first { !isChapterRead(chapterId: $0.id) }
    }
    
    // MARK: - Page Progress
    
    func updatePageProgress(chapterId: String, pageIndex: Int) {
        if var status = readChapters[chapterId] {
            status = ChapterReadStatus(
                chapterId: status.chapterId,
                mangaId: status.mangaId,
                readAt: status.readAt,
                lastPageRead: pageIndex
            )
            readChapters[chapterId] = status
            saveReadChapters()
        }
    }
    
    func getLastPageRead(chapterId: String) -> Int {
        return readChapters[chapterId]?.lastPageRead ?? 0
    }
    
    // MARK: - Reading Progress
    
    func getReadProgress(mangaId: String, totalChapters: Int) -> Double {
        guard totalChapters > 0 else { return 0 }
        
        var readCount = 0
        for (_, status) in readChapters {
            if status.mangaId == mangaId {
                readCount += 1
            }
        }
        
        return Double(readCount) / Double(totalChapters)
    }
    
    func getReadProgressForLibraryManga(_ manga: LibraryManga) -> Double {
        guard manga.totalChapters > 0 else { return 0 }
        let readCount = manga.totalChapters - manga.unreadCount
        return Double(readCount) / Double(manga.totalChapters)
    }
    
    // MARK: - Unread Count
    
    private func updateUnreadCount(mangaId: String) {
        if let index = library.firstIndex(where: { $0.id == mangaId }) {
            let totalChapters = library[index].totalChapters
            var readCount = 0
            
            for (_, status) in readChapters {
                if status.mangaId == mangaId {
                    readCount += 1
                }
            }
            
            library[index].unreadCount = max(0, totalChapters - readCount)
            saveLibrary()
        }
    }
    
    func updateTotalChapters(mangaId: String, totalChapters: Int) {
        if let index = library.firstIndex(where: { $0.id == mangaId }) {
            let oldTotal = library[index].totalChapters
            library[index].totalChapters = totalChapters
            
            var readCount = 0
            for (_, status) in readChapters {
                if status.mangaId == mangaId {
                    readCount += 1
                }
            }
            
            library[index].unreadCount = max(0, totalChapters - readCount)
            
            if totalChapters > oldTotal {
                library[index].unreadCount += (totalChapters - oldTotal)
            }
            
            saveLibrary()
        }
    }
    
    // MARK: - Auto Category Update
    
    private func autoUpdateCategory(mangaId: String) {
        if let index = library.firstIndex(where: { $0.id == mangaId }) {
            let currentCategory = library[index].category
            if currentCategory == .none || currentCategory == .planToRead {
                library[index].category = .reading
                saveLibrary()
            }
        }
    }
    
    // MARK: - Search History
    
    func addToSearchHistory(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        
        searchHistory.removeAll { $0.lowercased() == trimmed.lowercased() }
        searchHistory.insert(trimmed, at: 0)
        
        if searchHistory.count > 20 {
            searchHistory = Array(searchHistory.prefix(20))
        }
        
        saveSearchHistory()
    }
    
    func removeFromSearchHistory(_ query: String) {
        searchHistory.removeAll { $0 == query }
        saveSearchHistory()
    }
    
    func clearSearchHistory() {
        searchHistory.removeAll()
        saveSearchHistory()
    }
    
    // MARK: - Check for Updates (stub for now)
    
    func checkForUpdates() async {
        // TODO: Implement with new source system
        // For now, this is a no-op since we don't have Suwayomi anymore
    }
    
    // MARK: - Backup & Restore
    
    func createBackup() -> Data? {
        let backup = LibraryBackup(
            library: library,
            readChapters: readChapters,
            searchHistory: searchHistory,
            backupDate: Date(),
            version: 2
        )
        
        return try? JSONEncoder().encode(backup)
    }
    
    func restoreBackup(from data: Data) -> Bool {
        guard let backup = try? JSONDecoder().decode(LibraryBackup.self, from: data) else {
            return false
        }
        
        library = backup.library
        readChapters = backup.readChapters
        searchHistory = backup.searchHistory
        
        saveLibrary()
        saveReadChapters()
        saveSearchHistory()
        
        return true
    }
    
    // MARK: - Persistence
    
    private func saveLibrary() {
        if let data = try? JSONEncoder().encode(library) {
            UserDefaults.standard.set(data, forKey: libraryKey)
        }
    }
    
    private func loadLibrary() {
        if let data = UserDefaults.standard.data(forKey: libraryKey),
           let decoded = try? JSONDecoder().decode([LibraryManga].self, from: data) {
            library = decoded
        }
    }
    
    private func saveReadChapters() {
        if let data = try? JSONEncoder().encode(readChapters) {
            UserDefaults.standard.set(data, forKey: readChaptersKey)
        }
    }
    
    private func loadReadChapters() {
        if let data = UserDefaults.standard.data(forKey: readChaptersKey),
           let decoded = try? JSONDecoder().decode([String: ChapterReadStatus].self, from: data) {
            readChapters = decoded
        }
    }
    
    private func saveSearchHistory() {
        UserDefaults.standard.set(searchHistory, forKey: searchHistoryKey)
    }
    
    private func loadSearchHistory() {
        if let history = UserDefaults.standard.array(forKey: searchHistoryKey) as? [String] {
            searchHistory = history
        }
    }
}
