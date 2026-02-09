import SwiftUI

struct ExtensionsView: View {
    @ObservedObject var sourceManager = SourceManager.shared
    
    var body: some View {
        List(sourceManager.availableExtensions) { ext in
            HStack {
                // AsyncImage for Icon
                // Pattern: https://raw.githubusercontent.com/keiyoushi/extensions/repo/icon/{pkg}.png
                AsyncImage(url: URL(string: "https://raw.githubusercontent.com/keiyoushi/extensions/repo/icon/\(ext.pkg).png")) { image in
                    image.resizable()
                } placeholder: {
                    Color.gray
                }
                .frame(width: 40, height: 40)
                .cornerRadius(8)
                
                VStack(alignment: .leading) {
                    Text(ext.name)
                        .font(.headline)
                    Text(ext.version)
                        .font(.caption)
                        .foregroundColor(.gray)
                }
                
                Spacer()
                
                Button("Install") {
                    Task {
                        await sourceManager.installExtension(extensionEntry: ext)
                    }
                }
                .buttonStyle(.bordered)
            }
        }
        .navigationTitle("Extensions")
        .task {
            await sourceManager.fetchRepo()
        }
    }
}
