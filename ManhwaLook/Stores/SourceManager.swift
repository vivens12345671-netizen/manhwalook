import Foundation
import SwiftUI
import Combine
import ZIPFoundation

// MARK: - Source Manager
@MainActor
class SourceManager: ObservableObject {
    static let shared = SourceManager()
    
    // MARK: - Published Properties
    @Published var sourceRepositories: [SourceRepository] = []
    @Published var availableSources: [AidokuSourceInfo] = []
    @Published var installedSources: [InstalledSource] = []
    @Published var isLoading = false
    @Published var error: String?
    
    // MARK: - Storage
    private let userDefaults = UserDefaults.standard
    private let fileManager = FileManager.default
    
    private var repositoriesKey = "source_repositories"
    private var installedSourcesKey = "installed_sources"
    
    // MARK: - Directories
    var sourcesDirectory: URL {
        let documentsPath = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let sourcesPath = documentsPath.appendingPathComponent("Sources", isDirectory: true)
        try? fileManager.createDirectory(at: sourcesPath, withIntermediateDirectories: true)
        return sourcesPath
    }
    
    var iconsDirectory: URL {
        let path = sourcesDirectory.appendingPathComponent("Icons", isDirectory: true)
        try? fileManager.createDirectory(at: path, withIntermediateDirectories: true)
        return path
    }
    
    var wasmDirectory: URL {
        let path = sourcesDirectory.appendingPathComponent("WASM", isDirectory: true)
        try? fileManager.createDirectory(at: path, withIntermediateDirectories: true)
        return path
    }
    
    // MARK: - Init
    init() {
        loadRepositories()
        loadInstalledSources()
    }
    
    // MARK: - Repository Management
    func loadRepositories() {
        if let data = userDefaults.data(forKey: repositoriesKey),
           let repos = try? JSONDecoder().decode([SourceRepository].self, from: data) {
            sourceRepositories = repos
        } else {
            // Default to the main Aidoku Community Source List
            // This contains .aix files (WASM) compatible with your runtime
            sourceRepositories = [
                SourceRepository(
                    name: "Aidoku Community",
                    url: "https://raw.githubusercontent.com/Skittyblock/aidoku-community-sources/gh-pages/index.min.json"
                )
            ]
            saveRepositories()
        }
    }
    
    func saveRepositories() {
        if let data = try? JSONEncoder().encode(sourceRepositories) {
            userDefaults.set(data, forKey: repositoriesKey)
        }
    }
    
    func addRepository(name: String, url: String) {
        let repo = SourceRepository(name: name, url: url)
        if !sourceRepositories.contains(where: { $0.url == url }) {
            sourceRepositories.append(repo)
            saveRepositories()
        }
    }
    
    func removeRepository(_ repo: SourceRepository) {
        sourceRepositories.removeAll { $0.id == repo.id }
        saveRepositories()
    }
    
    // MARK: - Fetch Sources from Repositories
    func fetchAllSources() async {
        isLoading = true
        error = nil
        
        var allSources: [AidokuSourceInfo] = []
        
        for repo in sourceRepositories {
            do {
                let sources = try await fetchSources(from: repo)
                allSources.append(contentsOf: sources)
            } catch {
                print("DEBUG: Failed to fetch from \(repo.name): \(error)")
                self.error = "Failed to fetch from \(repo.name)"
            }
        }
        
        // Deduplicate sources (keep highest version)
        var uniqueSources: [String: AidokuSourceInfo] = [:]
        for source in allSources {
            if let existing = uniqueSources[source.id] {
                if source.version > existing.version {
                    uniqueSources[source.id] = source
                }
            } else {
                uniqueSources[source.id] = source
            }
        }
        
        availableSources = Array(uniqueSources.values).sorted { $0.name < $1.name }
        isLoading = false
    }
    
    private func fetchSources(from repo: SourceRepository) async throws -> [AidokuSourceInfo] {
        guard let url = URL(string: repo.url) else { throw SourceError.invalidURL }
        
        let (data, _) = try await URLSession.shared.data(from: url)
        let decoder = JSONDecoder()
        
        // Aidoku JSON is typically just an array of source objects
        if let sources = try? decoder.decode([AidokuSourceInfo].self, from: data) {
            return sources
        }
        
        // Fallback: It might be wrapped in a "sources" object
        struct WrappedList: Codable { let sources: [AidokuSourceInfo] }
        if let list = try? decoder.decode(WrappedList.self, from: data) {
            return list.sources
        }
        
        throw SourceError.extractionFailed
    }
    
    // MARK: - Installed Sources Management
    func loadInstalledSources() {
        if let data = userDefaults.data(forKey: installedSourcesKey),
           let sources = try? JSONDecoder().decode([InstalledSource].self, from: data) {
            installedSources = sources
        }
    }
    
    func saveInstalledSources() {
        if let data = try? JSONEncoder().encode(installedSources) {
            userDefaults.set(data, forKey: installedSourcesKey)
        }
    }
    
    func isInstalled(_ source: AidokuSourceInfo) -> Bool {
        installedSources.contains { $0.info.id == source.id }
    }
    
    func getInstalledSource(_ id: String) -> InstalledSource? {
        installedSources.first { $0.info.id == id }
    }
    
    // MARK: - Install/Uninstall
    func installSource(_ source: AidokuSourceInfo, from repoURL: String) async throws {
        guard let downloadURLString = source.downloadURL else {
            throw SourceError.missingDownloadURL
        }
        
        // Aidoku download URLs are relative to the repository index
        // e.g. "params/source.aix" relative to "https://.../index.min.json"
        let baseURL = URL(string: repoURL)!.deletingLastPathComponent()
        let downloadURL = baseURL.appendingPathComponent(downloadURLString)
        
        print("DEBUG: Downloading .aix from \(downloadURL)")
        
        // 1. Download .aix (which is just a ZIP file)
        let (aixData, _) = try await URLSession.shared.data(from: downloadURL)
        let tempURL = fileManager.temporaryDirectory.appendingPathComponent("\(source.id).zip")
        try aixData.write(to: tempURL)
        
        // 2. Prepare extraction directory
        let extractDir = wasmDirectory.appendingPathComponent(source.id)
        try? fileManager.removeItem(at: extractDir)
        try fileManager.createDirectory(at: extractDir, withIntermediateDirectories: true)
        
        // 3. Unzip
        try fileManager.unzipItem(at: tempURL, to: extractDir)
        
        // 4. Find main.wasm (Aidoku packages usually have it in Payload/main.wasm or root)
        guard let wasmPath = findWasmFile(in: extractDir) else {
            throw SourceError.missingWasmFile
        }
        
        // 5. Download Icon (Optional)
        var iconPath: String? = nil
        if let iconURLString = source.iconURL {
            let iconURL = baseURL.appendingPathComponent(iconURLString)
            if let (iconData, _) = try? await URLSession.shared.data(from: iconURL) {
                let iconDest = iconsDirectory.appendingPathComponent("\(source.id).png")
                try? iconData.write(to: iconDest)
                iconPath = iconDest.path
            }
        }
        
        // 6. Register Source
        let installed = InstalledSource(
            info: source,
            installedVersion: source.version,
            wasmPath: wasmPath.path,
            iconPath: iconPath,
            installedAt: Date()
        )
        
        if let index = installedSources.firstIndex(where: { $0.info.id == source.id }) {
            installedSources[index] = installed
        } else {
            installedSources.append(installed)
        }
        
        saveInstalledSources()
        try? fileManager.removeItem(at: tempURL)
    }
    
    func uninstallSource(_ source: InstalledSource) {
        let dir = wasmDirectory.appendingPathComponent(source.info.id)
        try? fileManager.removeItem(at: dir)
        
        if let icon = source.iconPath {
            try? fileManager.removeItem(atPath: icon)
        }
        
        installedSources.removeAll { $0.info.id == source.info.id }
        saveInstalledSources()
    }
    
    private func findWasmFile(in directory: URL) -> URL? {
        // Standard locations in .aix package
        let checks = ["Payload/main.wasm", "main.wasm", "source.wasm"]
        
        for check in checks {
            let path = directory.appendingPathComponent(check)
            if fileManager.fileExists(atPath: path.path) {
                return path
            }
        }
        
        // Deep search fallback
        if let enumerator = fileManager.enumerator(at: directory, includingPropertiesForKeys: nil) {
            while let fileURL = enumerator.nextObject() as? URL {
                if fileURL.pathExtension == "wasm" {
                    return fileURL
                }
            }
        }
        
        return nil
    }
    
    // MARK: - Filtering
    func filterSources(searchText: String = "", languages: Set<String> = [], showNSFW: Bool = false, installedOnly: Bool = false) -> [AidokuSourceInfo] {
        var filtered = availableSources
        
        if installedOnly {
            let installedIds = Set(installedSources.map { $0.info.id })
            filtered = filtered.filter { installedIds.contains($0.id) }
        }
        
        if !searchText.isEmpty {
            filtered = filtered.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        }
        
        if !languages.isEmpty {
            filtered = filtered.filter { source in
                // Aidoku sources use ["en", "jp"] arrays
                !Set(source.languages).isDisjoint(with: languages) || languages.contains("All")
            }
        }
        
        if !showNSFW {
            filtered = filtered.filter { !$0.isNSFW }
        }
        
        return filtered
    }
}

// MARK: - Models
struct SourceRepository: Codable, Identifiable {
    var id: String { url }
    let name: String
    let url: String
}

struct AidokuSourceInfo: Codable, Identifiable {
    let id: String
    let name: String
    let version: Int
    let iconURL: String?
    let downloadURL: String?
    let languages: [String]
    let contentRating: Int?
    let nsfw: Int? // 0 = Safe, 1 = Age 17+, 2 = NSFW
    let baseURL: String? // Some JSONs include this
    
    var isNSFW: Bool {
        return (nsfw ?? 0) > 0 || (contentRating ?? 0) == 2
    }
    
    enum CodingKeys: String, CodingKey {
        case id, name, version, languages, nsfw
        case iconURL = "icon"
        case downloadURL = "file"
        case contentRating = "contentRating"
        case baseURL = "url"
    }
}

struct InstalledSource: Codable, Identifiable {
    var id: String { info.id }
    let info: AidokuSourceInfo
    let installedVersion: Int
    let wasmPath: String
    let iconPath: String?
    let installedAt: Date
}

enum SourceError: LocalizedError {
    case invalidURL, missingDownloadURL, missingWasmFile, downloadFailed, extractionFailed
    case wasmExecutionError(String)
}
