import SwiftUI

struct ContentView: View {
    @EnvironmentObject var settings: SettingsStore
    
    var body: some View {
        TabView {
            LibraryView()
                .tabItem {
                    Label("Library", systemImage: "books.vertical")
                }
            
            BrowseView()
                .tabItem {
                    Label("Browse", systemImage: "globe")
                }
            
            ExtensionsView()
                .tabItem {
                    Label("Extensions", systemImage: "puzzlepiece.extension")
                }
            
            StatsView()
                .tabItem {
                    Label("Stats", systemImage: "chart.bar.fill")
                }
            
            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }
        }
        .tint(.blue)
    }
}
