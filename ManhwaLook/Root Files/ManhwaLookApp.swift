import SwiftUI

@main
struct ManhwaLookApp: App {
    @StateObject private var settings = SettingsStore()
    @StateObject private var libraryStore = LibraryStore()
    @StateObject private var downloadStore = DownloadStore()
    @StateObject private var statsStore = StatsStore()
    @StateObject private var presetStore = FilterPresetStore()
    @StateObject private var sourceManager = SourceManager.shared
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(settings)
                .environmentObject(libraryStore)
                .environmentObject(downloadStore)
                .environmentObject(statsStore)
                .environmentObject(presetStore)
                .environmentObject(sourceManager)
                .preferredColorScheme(colorScheme)
        }
    }
    
    private var colorScheme: ColorScheme? {
        switch settings.appTheme {
        case .system:
            return nil
        case .light:
            return .light
        case .dark, .oled:
            return .dark
        }
    }
}
