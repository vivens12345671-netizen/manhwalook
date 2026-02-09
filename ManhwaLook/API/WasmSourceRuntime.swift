import Foundation

// MARK: - Source Router (Routes to Theme Implementations or WASM)
class SourceRouter {
    static let shared = SourceRouter()
    
    private let runtime = AidokuWasmRuntime.shared
    private var themeInstances: [String: HttpSource] = [:]
    
    // MARK: - Validation
    func isSupported(sourceId: String) -> Bool {
        return SourceManager.shared.getInstalledSource(sourceId) != nil
    }
    
    func hasNativeImplementation(sourceId: String) -> Bool {
        guard let source = SourceManager.shared.getInstalledSource(sourceId) else {
            return false
        }
        
        // Check if source has a theme implementation
        if let theme = source.theme ?? source.info.theme, theme != .unknown {
            return true
        }
        
        // Special case: MangaDex
        if source.info.baseURL?.lowercased().contains("mangadex.org") == true {
            return true
        }
        
        return false
    }
    
    // MARK: - Theme Instance Management
    
    func getThemeInstance(for source: InstalledSource) -> HttpSource? {
        let sourceId = source.id
        
        // Return cached instance if available
        if let cached = themeInstances[sourceId] {
            return cached
        }
        
        // Create new instance based on theme
        let theme = source.theme ?? source.info.theme ?? .unknown
        guard let baseURL = source.info.baseURL else {
            return nil
        }
        
        let instance: HttpSource?
        
        switch theme {
        case .mangaDex:
            instance = MangaDexTheme(baseURL: baseURL, name: source.name, id: sourceId)
        case .madara:
            instance = MadaraTheme(baseURL: baseURL, name: source.name, id: sourceId)
        case .mangaThemesia:
            instance = MangaThemesiaTheme(baseURL: baseURL, name: source.name, id: sourceId)
        case .unknown:
            // Try to detect from baseURL
            if baseURL.lowercased().contains("mangadex.org") {
                instance = MangaDexTheme(baseURL: baseURL, name: source.name, id: sourceId)
            } else {
                instance = nil
            }
        }
        
        if let instance = instance {
            themeInstances[sourceId] = instance
        }
        
        return instance
    }
    
    // MARK: - Execution Methods
    
    func getMangaList(sourceId: String, page: Int = 1) async throws -> [AidokuManga] {
        guard let source = SourceManager.shared.getInstalledSource(sourceId) else {
            throw SourceError.wasmExecutionError("Source \(sourceId) is not installed.")
        }
        
        // Try theme implementation first
        if let themeInstance = getThemeInstance(for: source) {
            return try await themeInstance.getMangaList(filters: [], page: page)
        }
        
        // Fall back to WASM
        guard let wasmPath = source.wasmPath else {
            throw SourceError.wasmExecutionError("Source \(sourceId) has no implementation.")
        }
        
        let filters: [[String: Any]] = []
        return try await runtime.getMangaList(
            wasmPath: wasmPath,
            sourceId: source.id,
            baseURL: source.info.baseURL,
            filters: filters,
            page: page
        )
    }
    
    func getMangaListing(sourceId: String, listingName: String, page: Int = 1) async throws -> [AidokuManga] {
        guard let source = SourceManager.shared.getInstalledSource(sourceId) else {
            throw SourceError.wasmExecutionError("Source \(sourceId) is not installed.")
        }
        
        // Theme implementations don't support listings, fall back to WASM
        guard let wasmPath = source.wasmPath else {
            // For theme sources, just return regular manga list
            if let themeInstance = getThemeInstance(for: source) {
                return try await themeInstance.getMangaList(filters: [], page: page)
            }
            throw SourceError.wasmExecutionError("Source \(sourceId) has no implementation.")
        }
        
        return try await runtime.getMangaListing(
            wasmPath: wasmPath,
            sourceId: source.id,
            baseURL: source.info.baseURL,
            listingName: listingName,
            page: page
        )
    }
    
    func searchManga(sourceId: String, query: String) async throws -> [AidokuManga] {
        guard let source = SourceManager.shared.getInstalledSource(sourceId) else {
            throw SourceError.wasmExecutionError("Source \(sourceId) is not installed.")
        }
        
        // Try theme implementation first
        if let themeInstance = getThemeInstance(for: source) {
            return try await themeInstance.searchManga(query: query, page: 1)
        }
        
        // Fall back to WASM
        guard let wasmPath = source.wasmPath else {
            throw SourceError.wasmExecutionError("Source \(sourceId) has no implementation.")
        }
        
        let filters: [[String: Any]] = [["type": "title", "value": query]]
        return try await runtime.getMangaList(
            wasmPath: wasmPath,
            sourceId: source.id,
            baseURL: source.info.baseURL,
            filters: filters,
            page: 1
        )
    }
    
    func getMangaDetails(sourceId: String, mangaId: String) async throws -> AidokuManga {
        guard let source = SourceManager.shared.getInstalledSource(sourceId) else {
            throw SourceError.wasmExecutionError("Source \(sourceId) is not installed.")
        }
        
        // Try theme implementation first
        if let themeInstance = getThemeInstance(for: source) {
            return try await themeInstance.getMangaDetails(mangaId: mangaId)
        }
        
        // Fall back to WASM
        guard let wasmPath = source.wasmPath else {
            throw SourceError.wasmExecutionError("Source \(sourceId) has no implementation.")
        }
        
        guard let manga = try await runtime.getMangaDetails(
            wasmPath: wasmPath,
            sourceId: source.id,
            baseURL: source.info.baseURL,
            mangaId: mangaId
        ) else {
            throw SourceError.wasmExecutionError("Failed to parse details for \(mangaId)")
        }
        return manga
    }
    
    func getChapters(sourceId: String, mangaId: String) async throws -> [AidokuChapter] {
        guard let source = SourceManager.shared.getInstalledSource(sourceId) else {
            throw SourceError.wasmExecutionError("Source \(sourceId) is not installed.")
        }
        
        // Try theme implementation first
        if let themeInstance = getThemeInstance(for: source) {
            return try await themeInstance.getChapterList(mangaId: mangaId)
        }
        
        // Fall back to WASM
        guard let wasmPath = source.wasmPath else {
            throw SourceError.wasmExecutionError("Source \(sourceId) has no implementation.")
        }
        
        return try await runtime.getChapterList(
            wasmPath: wasmPath,
            sourceId: source.id,
            baseURL: source.info.baseURL,
            mangaId: mangaId
        )
    }
    
    func getPages(sourceId: String, mangaId: String, chapterId: String) async throws -> [AidokuPage] {
        guard let source = SourceManager.shared.getInstalledSource(sourceId) else {
            throw SourceError.wasmExecutionError("Source \(sourceId) is not installed.")
        }
        
        // Try theme implementation first
        if let themeInstance = getThemeInstance(for: source) {
            return try await themeInstance.getPageList(mangaId: mangaId, chapterId: chapterId)
        }
        
        // Fall back to WASM
        guard let wasmPath = source.wasmPath else {
            throw SourceError.wasmExecutionError("Source \(sourceId) has no implementation.")
        }
        
        return try await runtime.getPageList(
            wasmPath: wasmPath,
            sourceId: source.id,
            baseURL: source.info.baseURL,
            mangaId: mangaId,
            chapterId: chapterId
        )
    }
}

// MARK: - MISSING MODELS (This fixes your compiler errors)

enum MangaStatus: Int, Codable {
    case unknown = 0
    case ongoing = 1
    case completed = 2
    case cancelled = 3
    case hiatus = 4
    
    var displayName: String {
        switch self {
        case .unknown: return "Unknown"
        case .ongoing: return "Ongoing"
        case .completed: return "Completed"
        case .cancelled: return "Cancelled"
        case .hiatus: return "Hiatus"
        }
    }
}

enum ContentRating: Int, Codable {
    case safe = 0
    case suggestive = 1
    case nsfw = 2
}

struct AidokuManga: Identifiable, Codable {
    let id: String
    let title: String
    let author: String?
    let artist: String?
    let description: String?
    let tags: [String]?
    let cover: String?
    let url: String?
    let status: MangaStatus?
    let nsfw: Int?
    let viewer: Int?
    
    var coverURL: URL? {
        guard let cover = cover, !cover.isEmpty else { return nil }
        return URL(string: cover)
    }
}

struct AidokuChapter: Identifiable, Codable {
    let id: String
    let title: String?
    let scanlator: String?
    let lang: String?
    let chapter: Float?
    let volume: Float?
    let dateUpload: TimeInterval?
    let url: String?
    
    var uploadDate: String? {
        guard let dateUpload = dateUpload else { return nil }
        let date = Date(timeIntervalSince1970: dateUpload)
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
    
    var displayTitle: String {
        if let title = title, !title.isEmpty {
            return title
        }
        if let chapter = chapter {
            return "Chapter \(chapter)"
        }
        return "Chapter"
    }
}

struct AidokuPage: Identifiable, Codable {
    let index: Int
    let url: String?
    let base64: String?
    let text: String?
    
    var id: Int { index }
    
    var imageURL: URL? {
        if let url = url {
            return URL(string: url)
        }
        if let base64 = base64, let data = Data(base64Encoded: base64) {
            // For base64 images, we'd need to handle them differently
            return nil
        }
        return nil
    }
}
