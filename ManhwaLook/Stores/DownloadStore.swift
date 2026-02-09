import Foundation

struct DownloadedChapter: Codable, Identifiable {
    let id: String  // Changed to String for Aidoku compatibility
    let mangaId: String
    let mangaTitle: String
    let chapterName: String
    let pageCount: Int
    let downloadedAt: Date
    let fileSize: Int64
}

enum DownloadStatus {
    case notDownloaded
    case queued
    case downloading(progress: Double)
    case downloaded
}

@MainActor
class DownloadStore: ObservableObject {
    @Published var downloadedChapters: [String: DownloadedChapter] = [:]
    @Published var downloadQueue: [String] = []
    @Published var currentDownload: String?
    @Published var downloadProgress: Double = 0
    
    private let storageKey = "downloaded_chapters_v2"
    
    init() {
        loadDownloadedChapters()
    }
    
    // MARK: - Download Status
    
    func isDownloaded(chapterId: String) -> Bool {
        return downloadedChapters[chapterId] != nil
    }
    
    func isDownloading(chapterId: String) -> Bool {
        return currentDownload == chapterId
    }
    
    func isQueued(chapterId: String) -> Bool {
        return downloadQueue.contains(chapterId)
    }
    
    func getDownloadStatus(chapterId: String) -> DownloadStatus {
        if isDownloaded(chapterId: chapterId) {
            return .downloaded
        } else if isDownloading(chapterId: chapterId) {
            return .downloading(progress: downloadProgress)
        } else if isQueued(chapterId: chapterId) {
            return .queued
        } else {
            return .notDownloaded
        }
    }
    
    // MARK: - Download Management
    
    func downloadChapter(chapter: AidokuChapter, mangaId: String, mangaTitle: String, pages: [AidokuPage]) async {
        guard !isDownloaded(chapterId: chapter.id) else { return }
        guard !isQueued(chapterId: chapter.id) else { return }
        
        downloadQueue.append(chapter.id)
        currentDownload = chapter.id
        downloadProgress = 0
        
        do {
            let chapterDir = getChapterDirectory(chapterId: chapter.id)
            try FileManager.default.createDirectory(at: chapterDir, withIntermediateDirectories: true)
            
            var totalSize: Int64 = 0
            
            for (index, page) in pages.enumerated() {
                if let url = page.imageURL {
                    let (data, _) = try await URLSession.shared.data(from: url)
                    let pageFile = chapterDir.appendingPathComponent("page_\(index).jpg")
                    try data.write(to: pageFile)
                    totalSize += Int64(data.count)
                }
                
                downloadProgress = Double(index + 1) / Double(pages.count)
            }
            
            let downloaded = DownloadedChapter(
                id: chapter.id,
                mangaId: mangaId,
                mangaTitle: mangaTitle,
                chapterName: chapter.displayTitle,
                pageCount: pages.count,
                downloadedAt: Date(),
                fileSize: totalSize
            )
            
            downloadedChapters[chapter.id] = downloaded
            saveDownloadedChapters()
            HapticManager.shared.success()
            
        } catch {
            print("DEBUG: Download error: \(error)")
            HapticManager.shared.error()
        }
        
        downloadQueue.removeAll { $0 == chapter.id }
        currentDownload = nil
        downloadProgress = 0
    }
    
    func cancelDownload(chapterId: String) {
        downloadQueue.removeAll { $0 == chapterId }
    }
    
    func deleteDownload(chapterId: String) {
        downloadedChapters.removeValue(forKey: chapterId)
        
        let chapterDir = getChapterDirectory(chapterId: chapterId)
        try? FileManager.default.removeItem(at: chapterDir)
        
        saveDownloadedChapters()
    }
    
    func deleteAllDownloads(mangaId: String) {
        let chaptersToDelete = downloadedChapters.values.filter { $0.mangaId == mangaId }
        
        for chapter in chaptersToDelete {
            deleteDownload(chapterId: chapter.id)
        }
    }
    
    // MARK: - Offline Pages
    
    func getOfflinePages(chapterId: String) -> [AidokuPage]? {
        guard let chapter = downloadedChapters[chapterId] else { return nil }
        
        let chapterDir = getChapterDirectory(chapterId: chapterId)
        var pages: [AidokuPage] = []
        
        for i in 0..<chapter.pageCount {
            let pageFile = chapterDir.appendingPathComponent("page_\(i).jpg")
            if FileManager.default.fileExists(atPath: pageFile.path) {
                pages.append(AidokuPage(index: i, url: pageFile.absoluteString, base64: nil, text: nil))
            }
        }
        
        return pages.isEmpty ? nil : pages
    }
    
    // MARK: - File Management
    
    private func getChapterDirectory(chapterId: String) -> URL {
        let documentsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let safeId = chapterId.replacingOccurrences(of: "/", with: "_")
        return documentsDir.appendingPathComponent("downloads/chapter_\(safeId)")
    }
    
    func getTotalDownloadSize() -> Int64 {
        return downloadedChapters.values.reduce(0) { $0 + $1.fileSize }
    }
    
    func getDownloadedChapters(mangaId: String) -> [DownloadedChapter] {
        return downloadedChapters.values.filter { $0.mangaId == mangaId }.sorted { $0.downloadedAt > $1.downloadedAt }
    }
    
    // MARK: - Persistence
    
    private func saveDownloadedChapters() {
        if let data = try? JSONEncoder().encode(downloadedChapters) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
    
    private func loadDownloadedChapters() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([String: DownloadedChapter].self, from: data) {
            downloadedChapters = decoded
        }
    }
}
