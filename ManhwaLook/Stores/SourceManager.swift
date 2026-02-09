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
    
    var apkDirectory: URL {
        let path = sourcesDirectory.appendingPathComponent("APK", isDirectory: true)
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
            // Default repositories: Keiyoushi (Tachiyomi extensions) and Aidoku Community
            sourceRepositories = [
                SourceRepository(
                    name: "Keiyoushi",
                    url: "https://raw.githubusercontent.com/keiyoushi/extensions/repo/index.min.json"
                ),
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
        
        // Try Keiyoushi format first (extensions with sources array)
        struct KeiyoushiExtension: Codable {
            let name: String
            let pkg: String
            let apk: String
            let lang: String
            let code: Int
            let version: String
            let nsfw: Int
            let sources: [KeiyoushiSource]
        }
        
        struct KeiyoushiSource: Codable {
            let name: String
            let lang: String
            let id: String
            let baseUrl: String
            let versionId: Int?
        }
        
        if let extensions = try? decoder.decode([KeiyoushiExtension].self, from: data) {
            // Convert Keiyoushi format to AidokuSourceInfo format
            var convertedSources: [AidokuSourceInfo] = []
            
            for ext in extensions {
                for source in ext.sources {
                    // Detect theme from APK if available
                    let theme = SourceTheme.unknown
                    
                    let aidokuSource = AidokuSourceInfo(
                        id: source.id,
                        name: source.name,
                        version: ext.code, // Use code as version number
                        iconURL: "icon/\(ext.pkg).png",
                        downloadURL: "apk/\(ext.apk)",
                        languages: [source.lang],
                        contentRating: ext.nsfw > 0 ? 2 : 0,
                        nsfw: ext.nsfw,
                        baseURL: source.baseUrl,
                        theme: theme,
                        apkFileName: ext.apk,
                        packageName: ext.pkg
                    )
                    convertedSources.append(aidokuSource)
                }
            }
            
            return convertedSources
        }
        
        // Fallback to Aidoku format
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
        
        let baseURL = URL(string: repoURL)!.deletingLastPathComponent()
        let downloadURL = baseURL.appendingPathComponent(downloadURLString)
        
        // Check if this is a Keiyoushi APK or Aidoku WASM
        let isAPK = downloadURLString.hasSuffix(".apk") || source.apkFileName != nil
        
        if isAPK {
            // Keiyoushi APK installation
            print("DEBUG: Downloading .apk from \(downloadURL)")
            
            let (apkData, _) = try await URLSession.shared.data(from: downloadURL)
            let apkDest = apkDirectory.appendingPathComponent(source.apkFileName ?? "\(source.id).apk")
            try apkData.write(to: apkDest)
            
            // Detect theme from APK
            let theme = DEXParser.detectTheme(
                apkPath: apkDest.path,
                pkg: source.packageName,
                baseURL: source.baseURL
            )
            
            // Download Icon
            var iconPath: String? = nil
            if let iconURLString = source.iconURL {
                let iconURL = baseURL.appendingPathComponent(iconURLString)
                if let (iconData, _) = try? await URLSession.shared.data(from: iconURL) {
                    let iconDest = iconsDirectory.appendingPathComponent("\(source.id).png")
                    try? iconData.write(to: iconDest)
                    iconPath = iconDest.path
                }
            }
            
            // Update source info with detected theme
            var updatedSource = source
            if updatedSource.theme == nil {
                updatedSource = AidokuSourceInfo(
                    id: source.id,
                    name: source.name,
                    version: source.version,
                    iconURL: source.iconURL,
                    downloadURL: source.downloadURL,
                    languages: source.languages,
                    contentRating: source.contentRating,
                    nsfw: source.nsfw,
                    baseURL: source.baseURL,
                    theme: theme,
                    apkFileName: source.apkFileName,
                    packageName: source.packageName
                )
            }
            
            let installed = InstalledSource(
                info: updatedSource,
                installedVersion: source.version,
                wasmPath: nil,
                apkPath: apkDest.path,
                iconPath: iconPath,
                installedAt: Date(),
                theme: theme
            )
            
            if let index = installedSources.firstIndex(where: { $0.info.id == source.id }) {
                installedSources[index] = installed
            } else {
                installedSources.append(installed)
            }
        } else {
            // Aidoku WASM installation
            print("DEBUG: Downloading .aix from \(downloadURL)")
            
            let (aixData, _) = try await URLSession.shared.data(from: downloadURL)
            let tempURL = fileManager.temporaryDirectory.appendingPathComponent("\(source.id).zip")
            try aixData.write(to: tempURL)
            
            let extractDir = wasmDirectory.appendingPathComponent(source.id)
            try? fileManager.removeItem(at: extractDir)
            try fileManager.createDirectory(at: extractDir, withIntermediateDirectories: true)
            
            try fileManager.unzipItem(at: tempURL, to: extractDir)
            
            guard let wasmPath = findWasmFile(in: extractDir) else {
                throw SourceError.missingWasmFile
            }
            
            var iconPath: String? = nil
            if let iconURLString = source.iconURL {
                let iconURL = baseURL.appendingPathComponent(iconURLString)
                if let (iconData, _) = try? await URLSession.shared.data(from: iconURL) {
                    let iconDest = iconsDirectory.appendingPathComponent("\(source.id).png")
                    try? iconData.write(to: iconDest)
                    iconPath = iconDest.path
                }
            }
            
            let installed = InstalledSource(
                info: source,
                installedVersion: source.version,
                wasmPath: wasmPath.path,
                apkPath: nil,
                iconPath: iconPath,
                installedAt: Date(),
                theme: nil
            )
            
            if let index = installedSources.firstIndex(where: { $0.info.id == source.id }) {
                installedSources[index] = installed
            } else {
                installedSources.append(installed)
            }
            
            try? fileManager.removeItem(at: tempURL)
        }
        
        saveInstalledSources()
    }
    
    func uninstallSource(_ source: InstalledSource) {
        // Remove WASM directory if exists
        if let wasmPath = source.wasmPath {
            let dir = wasmDirectory.appendingPathComponent(source.info.id)
            try? fileManager.removeItem(at: dir)
        }
        
        // Remove APK file if exists
        if let apkPath = source.apkPath {
            try? fileManager.removeItem(atPath: apkPath)
        }
        
        // Remove icon
        if let icon = source.iconPath {
            try? fileManager.removeItem(atPath: icon)
        }
        
        installedSources.removeAll { $0.info.id == source.info.id }
        saveInstalledSources()
    }
    
    func hasUpdate(_ source: AidokuSourceInfo) -> Bool {
        guard let installed = getInstalledSource(source.id) else {
            return false
        }
        return source.version > installed.installedVersion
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
    let theme: SourceTheme? // Detected theme for Keiyoushi sources
    let apkFileName: String? // APK filename for Keiyoushi sources
    let packageName: String? // Package name for Keiyoushi sources
    
    var isNSFW: Bool {
        return (nsfw ?? 0) > 0 || (contentRating ?? 0) == 2
    }
    
    var primaryLanguage: String {
        return languages.first ?? "en"
    }
    
    enum CodingKeys: String, CodingKey {
        case id, name, version, languages, nsfw
        case iconURL = "icon"
        case downloadURL = "file"
        case contentRating = "contentRating"
        case baseURL = "url"
        case theme, apkFileName, packageName
    }
    
    init(id: String, name: String, version: Int, iconURL: String? = nil, downloadURL: String? = nil, languages: [String] = [], contentRating: Int? = nil, nsfw: Int? = nil, baseURL: String? = nil, theme: SourceTheme? = nil, apkFileName: String? = nil, packageName: String? = nil) {
        self.id = id
        self.name = name
        self.version = version
        self.iconURL = iconURL
        self.downloadURL = downloadURL
        self.languages = languages
        self.contentRating = contentRating
        self.nsfw = nsfw
        self.baseURL = baseURL
        self.theme = theme
        self.apkFileName = apkFileName
        self.packageName = packageName
    }
}

struct InstalledSource: Codable, Identifiable {
    var id: String { info.id }
    let info: AidokuSourceInfo
    let installedVersion: Int
    let wasmPath: String? // For Aidoku WASM sources
    let apkPath: String? // For Keiyoushi APK sources
    let iconPath: String?
    let installedAt: Date
    let theme: SourceTheme? // Detected theme
    
    var name: String { info.name }
}

enum SourceError: LocalizedError {
    case invalidURL, missingDownloadURL, missingWasmFile, downloadFailed, extractionFailed
    case wasmExecutionError(String)
}
