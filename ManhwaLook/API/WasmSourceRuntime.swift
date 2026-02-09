import Foundation

// MARK: - Source Router (WASM Bridge)
class SourceRouter {
    static let shared = SourceRouter()
    
    // We strictly use the AidokuWasmRuntime engine now.
    private let runtime = AidokuWasmRuntime.shared
    
    // MARK: - Validation
    func isSupported(sourceId: String) -> Bool {
        return SourceManager.shared.getInstalledSource(sourceId) != nil
    }
    
    func hasNativeImplementation(sourceId: String) -> Bool {
        return false
    }
    
    // MARK: - Execution Methods
    
    func getMangaList(sourceId: String, page: Int = 1) async throws -> [AidokuManga] {
        guard let source = SourceManager.shared.getInstalledSource(sourceId) else {
            throw SourceError.wasmExecutionError("Source \(sourceId) is not installed.")
        }
        
        let filters: [[String: Any]] = []
        return try await runtime.getMangaList(
            wasmPath: source.wasmPath,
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
        
        return try await runtime.getMangaListing(
            wasmPath: source.wasmPath,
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
        
        let filters: [[String: Any]] = [["type": "title", "value": query]]
        return try await runtime.getMangaList(
            wasmPath: source.wasmPath,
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
        
        guard let manga = try await runtime.getMangaDetails(
            wasmPath: source.wasmPath,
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
        
        return try await runtime.getChapterList(
            wasmPath: source.wasmPath,
            sourceId: source.id,
            baseURL: source.info.baseURL,
            mangaId: mangaId
        )
    }
    
    func getPages(sourceId: String, mangaId: String, chapterId: String) async throws -> [AidokuPage] {
        guard let source = SourceManager.shared.getInstalledSource(sourceId) else {
            throw SourceError.wasmExecutionError("Source \(sourceId) is not installed.")
        }
        
        return try await runtime.getPageList(
            wasmPath: source.wasmPath,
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
}

struct AidokuPage: Identifiable, Codable {
    let index: Int
    let url: String?
    let base64: String?
    let text: String?
    
    var id: Int { index }
}
