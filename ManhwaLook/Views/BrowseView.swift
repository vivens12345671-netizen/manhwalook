import SwiftUI

struct BrowseView: View {
    @StateObject private var sourceManager = SourceManager.shared
    @State private var selectedSource: InstalledSource?
    @State private var showExtensions = false
    
    var body: some View {
        NavigationStack {
            Group {
                if sourceManager.installedSources.isEmpty {
                    emptyView
                } else {
                    sourceGridView
                }
            }
            .navigationTitle("Browse")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showExtensions = true
                    } label: {
                        Image(systemName: "puzzlepiece.extension")
                    }
                }
            }
            .sheet(isPresented: $showExtensions) {
                ExtensionsView()
            }
            .navigationDestination(item: $selectedSource) { source in
                SourceBrowseView(source: source)
            }
        }
    }
    
    private var emptyView: some View {
        ContentUnavailableView {
            Label("No Sources", systemImage: "puzzlepiece.extension")
        } description: {
            Text("Install extensions to start browsing manga")
        } actions: {
            Button("Browse Extensions") {
                showExtensions = true
            }
            .buttonStyle(.borderedProminent)
        }
    }
    
    private var sourceGridView: some View {
        ScrollView {
            LazyVGrid(columns: [
                GridItem(.adaptive(minimum: 100, maximum: 120), spacing: 16)
            ], spacing: 16) {
                ForEach(sourceManager.installedSources) { source in
                    SourceCard(source: source, isSupported: SourceRouter.shared.isSupported(sourceId: source.info.id))
                        .onTapGesture {
                            selectedSource = source
                        }
                }
            }
            .padding()
        }
    }
}

// MARK: - Source Card
struct SourceCard: View {
    let source: InstalledSource
    let isSupported: Bool
    
    var body: some View {
        VStack(spacing: 8) {
            // Icon
            ZStack(alignment: .topTrailing) {
                Group {
                    if let iconPath = source.iconPath,
                       let uiImage = UIImage(contentsOfFile: iconPath) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                    } else {
                        Image(systemName: "doc.text")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 60, height: 60)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .opacity(isSupported ? 1.0 : 0.5)
                
                if isSupported {
                    Circle()
                        .fill(.green)
                        .frame(width: 12, height: 12)
                        .offset(x: 4, y: -4)
                }
            }
            
            // Name
            Text(source.name)
                .font(.caption)
                .fontWeight(.medium)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .foregroundStyle(isSupported ? .primary : .secondary)
            
            // Language
            Text(source.info.primaryLanguage.uppercased())
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

// MARK: - Source Browse View
struct SourceBrowseView: View {
    let source: InstalledSource
    
    @State private var manga: [AidokuManga] = []
    @State private var searchResults: [AidokuManga] = []
    @State private var searchText = ""
    @State private var isSearching = false
    @State private var isLoading = false
    @State private var currentPage = 1
    @State private var hasMorePages = true
    @State private var selectedListing: MangaDexTheme.ListingType = .popular
    @State private var error: String?
    
    private let router = SourceRouter.shared
    
    private var isSupported: Bool {
        router.isSupported(sourceId: source.info.id)
    }
    
    private var isMangaDex: Bool {
        source.info.id == "multi.mangadex" || 
        source.info.baseURL?.lowercased().contains("mangadex.org") == true ||
        source.theme == .mangaDex || source.info.theme == .mangaDex
    }
    
    var displayedManga: [AidokuManga] {
        isSearching && !searchResults.isEmpty ? searchResults : manga
    }
    
    var body: some View {
        ScrollView {
            if isLoading && manga.isEmpty {
                loadingView
            } else if let error = error {
                errorView(error)
            } else {
                mangaGridView
            }
        }
        .navigationTitle(source.name)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, isPresented: $isSearching, prompt: "Search \(source.name)...")
        .onSubmit(of: .search) {
            Task {
                await performSearch()
            }
        }
        .onChange(of: searchText) { _, newValue in
            if newValue.isEmpty && isSearching {
                searchResults = []
            }
        }
        .toolbar {
            if !isSearching && isMangaDex {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Listing", selection: $selectedListing) {
                            Text("Popular").tag(MangaDexTheme.ListingType.popular)
                            Text("Latest").tag(MangaDexTheme.ListingType.latest)
                            Text("Recently Added").tag(MangaDexTheme.ListingType.recent)
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                    }
                }
            }
        }
        .onChange(of: selectedListing) { _, _ in
            Task {
                await refresh()
            }
        }
        .task {
            await loadManga()
        }
    }
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading...")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 300)
    }
    
    private func errorView(_ message: String) -> some View {
        ContentUnavailableView {
            Label("Error", systemImage: "exclamationmark.triangle")
        } description: {
            Text(message)
        } actions: {
            Button("Retry") {
                Task {
                    await loadManga()
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }
    
    private var mangaGridView: some View {
        LazyVGrid(columns: [
            GridItem(.adaptive(minimum: 110, maximum: 140), spacing: 12)
        ], spacing: 16) {
            ForEach(displayedManga) { item in
                NavigationLink {
                    AidokuMangaDetailView(manga: item, sourceId: source.info.id)
                } label: {
                    MangaCard(manga: item)
                }
                .buttonStyle(.plain)
                .onAppear {
                    if item.id == displayedManga.last?.id && hasMorePages && !isSearching {
                        Task {
                            await loadMore()
                        }
                    }
                }
            }
            
            if isLoading && !manga.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding()
            }
        }
        .padding()
    }
    
    private func loadManga() async {
        guard !isLoading else { return }
        isLoading = true
        error = nil
        
        do {
            var loadedManga: [AidokuManga]
            if isMangaDex, let themeInstance = router.getThemeInstance(for: source) as? MangaDexTheme {
                loadedManga = try await themeInstance.getMangaList(type: selectedListing, page: 1)
            } else {
                loadedManga = try await router.getMangaList(sourceId: source.info.id, page: 1)
            }
            
            // Deduplicate by ID (keep first occurrence)
            var seenIds = Set<String>()
            manga = loadedManga.filter { item in
                if seenIds.contains(item.id) {
                    return false
                }
                seenIds.insert(item.id)
                return true
            }
        } catch {
            self.error = error.localizedDescription
        }
        
        isLoading = false
    }
    
    private func loadMore() async {
        guard !isLoading, hasMorePages, isSupported else { return }
        isLoading = true
        currentPage += 1
        
        do {
            let newManga: [AidokuManga]
            if isMangaDex, let themeInstance = router.getThemeInstance(for: source) as? MangaDexTheme {
                newManga = try await themeInstance.getMangaList(type: selectedListing, page: currentPage)
            } else {
                newManga = try await router.getMangaList(sourceId: source.info.id, page: currentPage)
            }
            
            // Deduplicate: only add manga that aren't already in the list
            let existingIds = Set(manga.map { $0.id })
            let uniqueNewManga = newManga.filter { !existingIds.contains($0.id) }
            manga.append(contentsOf: uniqueNewManga)
            
            hasMorePages = !newManga.isEmpty
        } catch {
            print("Failed to load more: \(error)")
        }
        
        isLoading = false
    }
    
    private func performSearch() async {
        guard !searchText.isEmpty, isSupported else { return }
        isLoading = true
        
        do {
            searchResults = try await router.searchManga(sourceId: source.info.id, query: searchText)
        } catch {
            print("Search failed: \(error)")
        }
        
        isLoading = false
    }
    
    private func refresh() async {
        currentPage = 1
        hasMorePages = true
        manga = []
        await loadManga()
    }
}

// MARK: - Manga Card
struct MangaCard: View {
    let manga: AidokuManga
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            AsyncImage(url: manga.coverURL) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                case .failure:
                    Rectangle()
                        .fill(Color(.systemGray5))
                        .overlay {
                            Image(systemName: "photo")
                                .foregroundStyle(.secondary)
                        }
                case .empty:
                    Rectangle()
                        .fill(Color(.systemGray5))
                        .overlay {
                            ProgressView()
                        }
                @unknown default:
                    Rectangle()
                        .fill(Color(.systemGray5))
                }
            }
            .frame(height: 160)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            
            Text(manga.title)
                .font(.caption)
                .fontWeight(.medium)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
    }
}

// MARK: - Manga Detail View
struct AidokuMangaDetailView: View {
    let manga: AidokuManga
    let sourceId: String
    
    @EnvironmentObject var libraryStore: LibraryStore
    @State private var chapters: [AidokuChapter] = []
    @State private var isLoading = true
    @State private var error: String?
    
    private let router = SourceRouter.shared
    
    private var isSupported: Bool {
        router.isSupported(sourceId: sourceId)
    }
    
    private var isInLibrary: Bool {
        libraryStore.isInLibrary(mangaId: manga.id)
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                headerView
                Divider()
                
                if let description = manga.description {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Synopsis")
                            .font(.headline)
                        Text(description)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal)
                }
                
                if let tags = manga.tags, !tags.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(tags, id: \.self) { tag in
                                Text(tag)
                                    .font(.caption)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color(.systemGray5))
                                    .clipShape(Capsule())
                            }
                        }
                        .padding(.horizontal)
                    }
                }
                
                Divider()
                chaptersSection
            }
        }
        .navigationTitle(manga.title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadChapters()
        }
    }
    
    private var headerView: some View {
        HStack(alignment: .top, spacing: 16) {
            AsyncImage(url: manga.coverURL) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } placeholder: {
                Rectangle()
                    .fill(Color(.systemGray5))
            }
            .frame(width: 120, height: 180)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            
            VStack(alignment: .leading, spacing: 8) {
                Text(manga.title)
                    .font(.title3)
                    .fontWeight(.bold)
                    .lineLimit(3)
                
                if let author = manga.author {
                    Label(author, systemImage: "person")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                
                if let status = manga.status {
                    Label(status.displayName, systemImage: "clock")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                Button {
                    if isInLibrary {
                        libraryStore.removeFromLibrary(mangaId: manga.id)
                    } else {
                        libraryStore.addToLibrary(manga: manga, sourceId: sourceId, totalChapters: chapters.count)
                    }
                } label: {
                    Label(isInLibrary ? "In Library" : "Add to Library",
                          systemImage: isInLibrary ? "checkmark" : "bookmark")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(isInLibrary ? .gray : .blue)
            }
        }
        .padding()
    }
    
    private var chaptersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Chapters")
                    .font(.headline)
                Spacer()
                Text("\(chapters.count) chapters")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 100)
            } else if let error = error {
                Text(error)
                    .foregroundStyle(.red)
                    .padding()
            } else if chapters.isEmpty {
                Text("No chapters available")
                    .foregroundStyle(.secondary)
                    .padding()
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(chapters) { chapter in
                        NavigationLink {
                            AidokuReaderView(
                                manga: manga,
                                chapter: chapter,
                                sourceId: sourceId,
                                allChapters: chapters
                            )
                        } label: {
                            ChapterRow(chapter: chapter, isRead: libraryStore.isChapterRead(chapterId: chapter.id))
                        }
                        .buttonStyle(.plain)
                        
                        Divider()
                            .padding(.leading)
                    }
                }
            }
        }
    }
    
    private func loadChapters() async {
        isLoading = true
        
        do {
            chapters = try await router.getChapters(sourceId: sourceId, mangaId: manga.id)
        } catch {
            self.error = error.localizedDescription
        }
        
        isLoading = false
    }
}

// MARK: - Chapter Row
struct ChapterRow: View {
    let chapter: AidokuChapter
    let isRead: Bool
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(chapter.displayTitle)
                    .font(.subheadline)
                    .foregroundStyle(isRead ? .secondary : .primary)
                
                HStack(spacing: 8) {
                    if let scanlator = chapter.scanlator {
                        Text(scanlator)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    if let date = chapter.uploadDate {
                        Text(date, style: .relative)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            
            Spacer()
            
            if isRead {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
            
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding()
        .contentShape(Rectangle())
    }
}

// MARK: - Reader View
struct AidokuReaderView: View {
    let manga: AidokuManga
    let chapter: AidokuChapter
    let sourceId: String
    let allChapters: [AidokuChapter]
    
    @EnvironmentObject var libraryStore: LibraryStore
    @EnvironmentObject var statsStore: StatsStore
    @State private var pages: [AidokuPage] = []
    @State private var isLoading = true
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss
    
    private let router = SourceRouter.shared
    
    var body: some View {
        Group {
            if isLoading {
                ProgressView("Loading pages...")
            } else if let error = error {
                ContentUnavailableView("Error", systemImage: "exclamationmark.triangle", description: Text(error))
            } else {
                readerContent
            }
        }
        .navigationTitle(chapter.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if let prevChapter = getPreviousChapter() {
                        NavigationLink {
                            AidokuReaderView(manga: manga, chapter: prevChapter, sourceId: sourceId, allChapters: allChapters)
                        } label: {
                            Label("Previous Chapter", systemImage: "chevron.left")
                        }
                    }
                    
                    if let nextChapter = getNextChapter() {
                        NavigationLink {
                            AidokuReaderView(manga: manga, chapter: nextChapter, sourceId: sourceId, allChapters: allChapters)
                        } label: {
                            Label("Next Chapter", systemImage: "chevron.right")
                        }
                    }
                    
                    Divider()
                    
                    Button {
                        libraryStore.markChapterRead(chapterId: chapter.id, mangaId: manga.id)
                    } label: {
                        Label("Mark as Read", systemImage: "checkmark.circle")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .task {
            await loadPages()
        }
        .onDisappear {
            libraryStore.markChapterRead(chapterId: chapter.id, mangaId: manga.id)
            statsStore.recordChapterRead(
                mangaId: manga.id,
                mangaTitle: manga.title,
                thumbnailUrl: manga.cover,
                chapterId: chapter.id,
                chapterName: chapter.displayTitle,
                pageCount: pages.count
            )
        }
    }
    
    private var readerContent: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(pages) { page in
                    AsyncImage(url: page.imageURL) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                        case .failure:
                            Rectangle()
                                .fill(Color(.systemGray5))
                                .frame(height: 400)
                                .overlay {
                                    VStack {
                                        Image(systemName: "exclamationmark.triangle")
                                        Text("Failed to load page \(page.index + 1)")
                                    }
                                    .foregroundStyle(.secondary)
                                }
                        case .empty:
                            Rectangle()
                                .fill(Color(.systemGray6))
                                .frame(height: 400)
                                .overlay {
                                    ProgressView()
                                }
                        @unknown default:
                            EmptyView()
                        }
                    }
                }
                
                chapterEndView
            }
        }
    }
    
    private var chapterEndView: some View {
        VStack(spacing: 16) {
            Text("End of \(chapter.displayTitle)")
                .font(.headline)
                .padding(.top, 32)
            
            HStack(spacing: 16) {
                if let prevChapter = getPreviousChapter() {
                    NavigationLink {
                        AidokuReaderView(manga: manga, chapter: prevChapter, sourceId: sourceId, allChapters: allChapters)
                    } label: {
                        Label("Previous", systemImage: "chevron.left")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                
                if let nextChapter = getNextChapter() {
                    NavigationLink {
                        AidokuReaderView(manga: manga, chapter: nextChapter, sourceId: sourceId, allChapters: allChapters)
                    } label: {
                        Label("Next", systemImage: "chevron.right")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 32)
        }
    }
    
    private func loadPages() async {
        isLoading = true
        
        do {
            pages = try await router.getPages(sourceId: sourceId, mangaId: manga.id, chapterId: chapter.id)
        } catch {
            self.error = error.localizedDescription
        }
        
        isLoading = false
    }
    
    private func getNextChapter() -> AidokuChapter? {
        let sorted = allChapters.sorted { ($0.chapter ?? 0) < ($1.chapter ?? 0) }
        guard let currentIndex = sorted.firstIndex(where: { $0.id == chapter.id }) else { return nil }
        let nextIndex = currentIndex + 1
        guard nextIndex < sorted.count else { return nil }
        return sorted[nextIndex]
    }
    
    private func getPreviousChapter() -> AidokuChapter? {
        let sorted = allChapters.sorted { ($0.chapter ?? 0) < ($1.chapter ?? 0) }
        guard let currentIndex = sorted.firstIndex(where: { $0.id == chapter.id }) else { return nil }
        let prevIndex = currentIndex - 1
        guard prevIndex >= 0 else { return nil }
        return sorted[prevIndex]
    }
}

#Preview {
    BrowseView()
}
