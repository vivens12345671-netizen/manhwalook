import SwiftUI

struct MangaListView: View {
    let source: HttpSource
    @State private var mangas: [AidokuManga] = []
    @State private var page = 1
    
    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))]) {
                ForEach(mangas) { manga in
                    NavigationLink(destination: MangaDetailView(manga: manga, source: source)) {
                        VStack {
                            AsyncImage(url: URL(string: manga.coverUrl)) { img in
                                img.resizable().aspectRatio(contentMode: .fill)
                            } placeholder: {
                                Color.gray
                            }
                            .frame(height: 150)
                            .cornerRadius(8)
                            
                            Text(manga.title)
                                .font(.caption)
                                .lineLimit(2)
                        }
                    }
                }
            }
            .padding()
            
            Button("Load More") {
                loadMore()
            }
            .padding()
        }
        .navigationTitle(source.name)
        .task {
            await loadData()
        }
    }
    
    func loadData() async {
        do {
            let result = try await source.fetchPopularManga(page: 1)
            mangas = result.mangas
        } catch {
            print("Error loading: \(error)")
        }
    }
    
    func loadMore() {
        page += 1
        Task {
            do {
                let result = try await source.fetchPopularManga(page: page)
                mangas.append(contentsOf: result.mangas)
            } catch {
                print("Error loading more: \(error)")
            }
        }
    }
}
