import Foundation
import ZIPFoundation

class DEXParser {
    
    enum DetectedTheme: String {
        case madara = "madara"
        case mangaThemesia = "mangathemesia" // Also known as MangaReader
        case unknown
    }
    
    static func detectTheme(apkURL: URL) -> DetectedTheme {
        let fileManager = FileManager.default
        // Create a unique temp directory for this extraction
        let tempDir = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        
        do {
            try fileManager.createDirectory(at: tempDir, withIntermediateDirectories: true)
            // Extract the APK (which is just a ZIP)
            try fileManager.unzipItem(at: apkURL, to: tempDir)
            
            let dexUrl = tempDir.appendingPathComponent("classes.dex")
            guard fileManager.fileExists(atPath: dexUrl.path) else {
                // Cleanup
                try? fileManager.removeItem(at: tempDir)
                return .unknown
            }
            
            let dexData = try Data(contentsOf: dexUrl)
            
            // Heuristic scan: We look for specific package paths in the binary data.
            // This is much faster than writing a full DEX bytecode parser.
            // Converting data to string is risky for huge files, but classes.dex for extensions is usually small enough.
            let binaryString = String(decoding: dexData, as: UTF8.self)
            
            var theme: DetectedTheme = .unknown
            
            if binaryString.contains("eu/kanade/tachiyomi/multisrc/madara") {
                theme = .madara
            } else if binaryString.contains("eu/kanade/tachiyomi/multisrc/mangathemesia") {
                theme = .mangaThemesia
            }
            
            // Cleanup temp files
            try? fileManager.removeItem(at: tempDir)
            
            return theme
            
        } catch {
            print("DEX Parsing error: \(error)")
            try? fileManager.removeItem(at: tempDir)
            return .unknown
        }
    }
}
