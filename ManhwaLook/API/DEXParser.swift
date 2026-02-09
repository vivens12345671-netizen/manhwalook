import Foundation
import ZIPFoundation

// MARK: - Source Theme Detection

enum SourceTheme: String, Codable {
    case mangaDex = "MangaDex"
    case madara = "Madara"
    case mangaThemesia = "MangaThemesia"
    case unknown = "Unknown"
}

struct DEXParser {
    /// Best-effort theme detection for a Tachiyomi / Keiyoushi extension APK.
    ///
    /// This works by:
    /// - Opening the APK (ZIP archive)
    /// - Scanning all `.dex` files for well-known multisrc markers
    /// - Falling back to heuristics based on package or base URL (e.g. MangaDex)
    static func detectTheme(
        apkPath: String,
        pkg: String? = nil,
        baseURL: String? = nil
    ) -> SourceTheme {
        // Fast-path: MangaDex can be inferred from package or URL alone.
        if let pkg, pkg.lowercased().contains("mangadex") {
            return .mangaDex
        }
        if let baseURL, baseURL.lowercased().contains("mangadex.org") {
            return .mangaDex
        }
        
        let fileURL = URL(fileURLWithPath: apkPath)
        guard let archive = Archive(url: fileURL, accessMode: .read) else {
            return .unknown
        }
        
        // Multisrc markers taken from Tachiyomi's multisrc packages.
        let madaraMarker = Data("multisrc/madara".utf8)
        let themesiaMarker = Data("multisrc/mangathemesia".utf8)
        
        for entry in archive where entry.path.hasSuffix(".dex") {
            var dexData = Data()
            do {
                _ = try archive.extract(entry) { data in
                    dexData.append(data)
                }
            } catch {
                continue
            }
            
            if dexData.range(of: madaraMarker) != nil {
                return .madara
            }
            
            if dexData.range(of: themesiaMarker) != nil {
                return .mangaThemesia
            }
        }
        
        return .unknown
    }
}

