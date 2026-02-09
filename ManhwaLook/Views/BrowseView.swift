import SwiftUI

struct BrowseView: View {
    @ObservedObject var sourceManager = SourceManager.shared
    
    var body: some View {
        NavigationView {
            List(sourceManager.installedSources, id: \.id) { source in
                // Assuming you have a MangaListView that takes a source
                NavigationLink(destination: MangaListView(source: source)) {
                    VStack(alignment: .leading) {
                        Text(source.name)
                            .font(.headline)
                        Text(source.baseUrl)
                            .font(.caption)
                            .foregroundColor(.gray)
                    }
                }
            }
            .navigationTitle("Browse")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    NavigationLink(destination: ExtensionsView()) {
                        Image(systemName: "square.grid.2x2")
                    }
                }
            }
        }
    }
}
