import SwiftUI

struct LibraryMangaDetailView: View {
    let manga: LibraryManga
    
    @EnvironmentObject var libraryStore: LibraryStore
    @State private var chapters: [AidokuChapter] = []
    @State private var isLoading = true
    @State private var error: String?
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack(alignment: .top, spacing: 16) {
                    CachedAsyncImage(url: manga.coverURL, width: 100, height: 150)
                    
                    VStack(alignment: .leading, spacing: 8) {
                        Text(manga.title)
                            .font(.title3)
                            .fontWeight(.bold)
                        
                        if let author = manga.author {
                            Text(author)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        
                        Text("\(manga.totalChapters) Chapters")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding()
                
                Divider()
                
                // Chapters List
                if isLoading {
                    ProgressView().padding()
                } else if let error = error {
                    Text(error).foregroundStyle(.red).padding()
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(chapters) { chapter in
                            // NOTE: If you haven't created ReaderView yet, this will error.
                            // Replace 'ReaderView(...)' with 'Text("Reader")' if needed for now.
                            NavigationLink(destination: ReaderView(sourceId: manga.sourceId, mangaId: manga.id, chapter: chapter, allChapters: chapters)) {
                                ChapterRow(chapter: chapter, manga: manga)
                            }
                            .buttonStyle(.plain)
                            Divider()
                        }
                    }
                }
            }
        }
        .navigationTitle(manga.title)
        .task {
            await loadChapters()
        }
    }
    
    private func loadChapters() async {
        isLoading = true
        do {
            // FIX: Using the generic Router, not MangaDexSource
            chapters = try await SourceRouter.shared.getChapters(sourceId: manga.sourceId, mangaId: manga.id)
        } catch {
            self.error = error.localizedDescription
        }
        isLoading = false
    }
}

struct ChapterRow: View {
    let chapter: AidokuChapter
    let manga: LibraryManga
    @EnvironmentObject var libraryStore: LibraryStore
    
    var isRead: Bool {
        libraryStore.readChapters[chapter.id]?.mangaId == manga.id
    }
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(chapter.title ?? "Chapter \(chapter.chapter ?? 0)")
                    .font(.subheadline)
                    .foregroundStyle(isRead ? .secondary : .primary)
                if let date = chapter.uploadDate {
                    Text(date).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if isRead {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
        }
        .padding()
        .contentShape(Rectangle())
    }
}
