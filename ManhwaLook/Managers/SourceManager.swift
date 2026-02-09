import Foundation
import Combine

// --- Models for Keiyoushi JSON ---
struct KeiyoushiExtension: Codable, Identifiable {
    var id: String { pkg }
    let name: String
    let pkg: String
    let apk: String
    let lang: String
    let code: Int
    let version: String
    let nsfw: Int
    let sources: [KeiyoushiSource]?
}

struct KeiyoushiSource: Codable {
    let name: String
    let lang: String
    let id: String
    let baseUrl: String
}

// --- Manager ---
class SourceManager: ObservableObject {
    static let shared = SourceManager()
    
    @Published var availableExtensions: [KeiyoushiExtension] = []
    @Published var installedSources: [HttpSource] = []
    
    // Keiyoushi Repo URL
    private let repoUrl = "https://raw.githubusercontent.com/keiyoushi/extensions/repo/index.min.json"
    private let repoBase = "https://raw.githubusercontent.com/keiyoushi/extensions/repo/"
    
    private let fileManager = FileManager.default
    
    init() {
        // Load installed sources from disk on startup
        loadInstalledSources()
    }
    
    // 1. Fetch the list of extensions from GitHub
    func fetchRepo() async {
        guard let url = URL(string: repoUrl) else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            // The JSON is an array of extension objects
            let extensions = try JSONDecoder().decode([KeiyoushiExtension].self, from: data)
            DispatchQueue.main.async {
                self.availableExtensions = extensions
            }
        } catch {
            print("Failed to fetch Keiyoushi repo: \(error)")
        }
    }
    
    // 2. Download and Install an Extension
    func installExtension(extensionEntry: KeiyoushiExtension) async {
        guard let url = URL(string: "\(repoBase)/apk/\(extensionEntry.apk)") else { return }
        
        do {
            print("Downloading APK from: \(url)")
            let (data, _) = try await URLSession.shared.data(from: url)
            
            let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let apkPath = documents.appendingPathComponent(extensionEntry.apk)
            
            try data.write(to: apkPath)
            print("APK saved to: \(apkPath.path)")
            
            // Register it immediately
            registerSourceFromAPK(apkPath: apkPath, entry: extensionEntry)
            
            // Save metadata to disk so we remember it next launch
            saveInstalledExtensionMetadata(entry: extensionEntry)
            
        } catch {
            print("Installation failed: \(error)")
        }
    }
    
    // 3. Logic to register the source
    private func registerSourceFromAPK(apkPath: URL, entry: KeiyoushiExtension) {
        // Detect theme
        let theme = DEXParser.detectTheme(apkURL: apkPath)
        print("Detected theme for \(entry.name): \(theme)")
        
        // We usually take the first source defined in the extension for now
        guard let sourceInfo = entry.sources?.first else { return }
        
        var newSource: HttpSource?
        
        switch theme {
        case .madara:
            newSource = MadaraSource(id: sourceInfo.id, name: sourceInfo.name, baseUrl: sourceInfo.baseUrl, lang: sourceInfo.lang)
        // Add MangaThemesia here when implemented
        // case .mangaThemesia:
        //    newSource = MangaThemesiaSource(...)
        default:
            print("Theme \(theme) not yet supported or unknown.")
        }
        
        if let source = newSource {
            DispatchQueue.main.async {
                // Remove existing if updating
                self.installedSources.removeAll { $0.id == source.id }
                self.installedSources.append(source)
            }
        }
    }
    
    // --- Persistence ---
    
    private func extensionsMetadataPath() -> URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("installed_extensions.json")
    }
    
    private func saveInstalledExtensionMetadata(entry: KeiyoushiExtension) {
        var current = loadSavedMetadata()
        current.removeAll { $0.pkg == entry.pkg }
        current.append(entry)
        
        if let data = try? JSONEncoder().encode(current) {
            try? data.write(to: extensionsMetadataPath())
        }
    }
    
    private func loadSavedMetadata() -> [KeiyoushiExtension] {
        guard let data = try? Data(contentsOf: extensionsMetadataPath()),
              let entries = try? JSONDecoder().decode([KeiyoushiExtension].self, from: data) else {
            return []
        }
        return entries
    }
    
    private func loadInstalledSources() {
        let entries = loadSavedMetadata()
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        
        for entry in entries {
            let apkPath = docs.appendingPathComponent(entry.apk)
            if fileManager.fileExists(atPath: apkPath.path) {
                registerSourceFromAPK(apkPath: apkPath, entry: entry)
            }
        }
    }
}
