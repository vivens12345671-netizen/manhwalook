import Foundation
import SwiftUI

// MARK: - Filter Preset Model

struct FilterPreset: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var icon: String
    var color: String
    var includeGenres: [String]
    var excludeGenres: [String]
    var requireMaleMC: Bool
    var createdAt: Date
    
    init(id: UUID = UUID(), name: String, icon: String = "slider.horizontal.3", color: String = "blue", includeGenres: [String] = [], excludeGenres: [String] = [], requireMaleMC: Bool = false) {
        self.id = id
        self.name = name
        self.icon = icon
        self.color = color
        self.includeGenres = includeGenres
        self.excludeGenres = excludeGenres
        self.requireMaleMC = requireMaleMC
        self.createdAt = Date()
    }
}

// MARK: - Filter Preset Store

@MainActor
class FilterPresetStore: ObservableObject {
    @Published var presets: [FilterPreset] = []
    @Published var activePreset: FilterPreset?
    
    private let storageKey = "filter_presets_v2"
    
    // Comprehensive tag lists for filtering
    // BL/Yaoi tags to exclude
    static let blTags: Set<String> = [
        "boys' love", "boys love", "bl", "yaoi", "shounen ai", "shounen-ai",
        "male/male", "m/m", "boy love", "boy's love", "shonen ai", "shonen-ai",
        "mlm", "gay", "bara"
    ]
    
    // GL/Yuri tags to exclude
    static let glTags: Set<String> = [
        "girls' love", "girls love", "gl", "yuri", "shoujo ai", "shoujo-ai",
        "female/female", "f/f", "girl love", "girl's love", "shojo ai", "shojo-ai",
        "wlw", "lesbian"
    ]
    
    // Female MC/POV tags (to exclude when wanting male POV)
    static let femaleMCTags: Set<String> = [
        "female protagonist", "female lead", "female mc", "heroine",
        "villainess", "otome", "otome game", "josei", "shoujo",
        "female pov", "reincarnated as a villainess", "villainess novel",
        "reverse harem", "female main character"
    ]
    
    // Male MC/POV tags (to include when wanting male POV)
    static let maleMCTags: Set<String> = [
        "male protagonist", "male lead", "male mc", "hero",
        "shounen", "seinen", "male pov", "male main character",
        "harem" // typically male MC
    ]
    
    init() {
        loadPresets()
        
        // Add default presets if none exist
        if presets.isEmpty {
            presets = [
                FilterPreset(
                    name: "Romance (Male POV)",
                    icon: "heart.fill",
                    color: "pink",
                    includeGenres: ["Romance"],
                    excludeGenres: Array(Self.blTags.union(Self.glTags).union(Self.femaleMCTags)),
                    requireMaleMC: true
                ),
                FilterPreset(
                    name: "Action (Male MC)",
                    icon: "flame.fill",
                    color: "orange",
                    includeGenres: ["Action"],
                    excludeGenres: Array(Self.blTags.union(Self.glTags)),
                    requireMaleMC: true
                ),
                FilterPreset(
                    name: "Fantasy/Isekai",
                    icon: "sparkles",
                    color: "purple",
                    includeGenres: ["Fantasy", "Isekai"],
                    excludeGenres: [],
                    requireMaleMC: false
                )
            ]
            savePresets()
        }
    }
    
    func addPreset(_ preset: FilterPreset) {
        presets.append(preset)
        savePresets()
    }
    
    func updatePreset(_ preset: FilterPreset) {
        if let index = presets.firstIndex(where: { $0.id == preset.id }) {
            presets[index] = preset
            savePresets()
        }
    }
    
    func deletePreset(_ preset: FilterPreset) {
        presets.removeAll { $0.id == preset.id }
        if activePreset?.id == preset.id {
            activePreset = nil
        }
        savePresets()
    }
    
    func setActivePreset(_ preset: FilterPreset?) {
        activePreset = preset
    }
    
    func clearActivePreset() {
        activePreset = nil
    }
    
    // MARK: - Client-Side Filtering
    
    /// Filters manga array based on preset rules (client-side backup filter)
    static func filterManga(_ mangas: [Manga], with preset: FilterPreset) -> [Manga] {
        return mangas.filter { manga in
            !shouldExclude(manga: manga, preset: preset)
        }
    }
    
    /// Check if a single manga should be excluded
    static func shouldExclude(manga: Manga, preset: FilterPreset) -> Bool {
        let genresLower: Set<String>
        if let genres = manga.genre {
            genresLower = Set(genres.map { $0.lowercased() })
        } else {
            genresLower = []
        }
        
        let titleLower = manga.title.lowercased()
        
        // Check exclude tags in genres
        for excludeTag in preset.excludeGenres {
            let tagLower = excludeTag.lowercased()
            for genre in genresLower {
                if genre.contains(tagLower) || tagLower.contains(genre) {
                    return true
                }
            }
        }
        
        // Check BL in genres and title
        for blTag in blTags {
            if genresLower.contains(where: { $0.contains(blTag) || blTag.contains($0) }) {
                return true
            }
            if titleLower.contains(blTag) {
                return true
            }
        }
        
        // Check GL in genres and title
        for glTag in glTags {
            if genresLower.contains(where: { $0.contains(glTag) || glTag.contains($0) }) {
                let excludingGL = preset.excludeGenres.contains { glTags.contains($0.lowercased()) }
                if excludingGL {
                    return true
                }
            }
        }
        
        // Check female MC when requiring male MC
        if preset.requireMaleMC {
            // Check genres for female MC tags
            for femaleTag in femaleMCTags {
                if genresLower.contains(where: { $0.contains(femaleTag) || femaleTag.contains($0) }) {
                    return true
                }
            }
            
            // Check title for female protagonist patterns
            if titleSuggestsFemaleProtagonist(titleLower) {
                return true
            }
        }
        
        return false
    }
    
    // Check manga title for common patterns
    static func titleSuggestsFemaleProtagonist(_ title: String) -> Bool {
        let femalePatterns = [
            "villainess", "duchess", "princess consort", "lady", "queen",
            "her majesty", "reincarnated as a lady", "became a lady",
            "otome game", "reverse harem", "the princess", "crown princess",
            "empress", "concubine", "female lead", "i became the", "i'm a villainess",
            "the villainess", "reborn as a", "transmigrated into"
        ]
        // Be more careful - only match clear patterns
        for pattern in femalePatterns {
            if title.contains(pattern) {
                // Additional check - some titles have male MC despite these words
                let malePatterns = ["prince", "duke", "emperor", "king", "lord", "master", "his"]
                let hasMalePattern = malePatterns.contains { title.contains($0) && !title.contains("princess") }
                if !hasMalePattern {
                    return true
                }
            }
        }
        return false
    }
    
    static func titleSuggestsBL(_ title: String) -> Bool {
        let blPatterns = ["bl", "yaoi", "boy's love", "boys love", "boys' love", "male wife"]
        return blPatterns.contains { title.contains($0) }
    }
    
    private func savePresets() {
        if let data = try? JSONEncoder().encode(presets) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
    
    private func loadPresets() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([FilterPreset].self, from: data) {
            presets = decoded
        }
    }
}

// MARK: - Color Extension for Presets

extension FilterPreset {
    var swiftUIColor: Color {
        switch color {
        case "pink": return .pink
        case "orange": return .orange
        case "purple": return .purple
        case "blue": return .blue
        case "green": return .green
        case "red": return .red
        case "yellow": return .yellow
        case "teal": return .teal
        case "indigo": return .indigo
        default: return .blue
        }
    }
    
    static let availableColors = ["blue", "pink", "orange", "purple", "green", "red", "yellow", "teal", "indigo"]
    static let availableIcons = [
        "slider.horizontal.3", "heart.fill", "flame.fill", "sparkles", "star.fill",
        "bolt.fill", "moon.fill", "sun.max.fill", "leaf.fill", "drop.fill",
        "figure.walk", "person.fill", "crown.fill", "shield.fill", "wand.and.stars"
    ]
}
