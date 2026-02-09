import Foundation

// MARK: - HttpSource Protocol
// Swift equivalent of Tachiyomi's source interface

protocol HttpSource {
    var baseURL: String { get }
    var name: String { get }
    var id: String { get }
    
    /// Fetch manga list with optional filters and pagination
    func getMangaList(filters: [Filter], page: Int) async throws -> [AidokuManga]
    
    /// Get manga details by ID
    func getMangaDetails(mangaId: String) async throws -> AidokuManga
    
    /// Get chapter list for a manga
    func getChapterList(mangaId: String) async throws -> [AidokuChapter]
    
    /// Get page list for a chapter
    func getPageList(mangaId: String, chapterId: String) async throws -> [AidokuPage]
    
    /// Search manga with query
    func searchManga(query: String, page: Int) async throws -> [AidokuManga]
}

// MARK: - Filter Support
enum Filter {
    case text(name: String, value: String)
    case select(name: String, options: [String], selected: String?)
    case triState(name: String, state: TriState)
    case group(name: String, filters: [Filter])
}

enum TriState {
    case ignored
    case included
    case excluded
}

// MARK: - HTTP Helper
extension HttpSource {
    func performRequest(url: String, method: String = "GET", headers: [String: String] = [:], body: Data? = nil) async throws -> (Data, HTTPURLResponse) {
        guard let requestURL = URL(string: url) else {
            throw SourceError.invalidURL
        }
        
        var request = URLRequest(url: requestURL)
        request.httpMethod = method
        request.httpBody = body
        
        // Default headers
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
        request.setValue("text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8", forHTTPHeaderField: "Accept")
        
        // Custom headers
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SourceError.wasmExecutionError("Invalid response")
        }
        
        return (data, httpResponse)
    }
    
    func getHTML(url: String) async throws -> String {
        let (data, response) = try await performRequest(url: url)
        
        guard response.statusCode == 200 else {
            throw SourceError.wasmExecutionError("HTTP \(response.statusCode)")
        }
        
        guard let html = String(data: data, encoding: .utf8) else {
            throw SourceError.wasmExecutionError("Failed to decode HTML")
        }
        
        return html
    }
    
    func getJSON<T: Decodable>(url: String, type: T.Type) async throws -> T {
        let (data, response) = try await performRequest(url: url)
        
        guard response.statusCode == 200 else {
            throw SourceError.wasmExecutionError("HTTP \(response.statusCode)")
        }
        
        let decoder = JSONDecoder()
        return try decoder.decode(type, from: data)
    }
}
