import SwiftUI

struct LibraryView: View {
    @EnvironmentObject var libraryStore: LibraryStore
    @EnvironmentObject var settings: SettingsStore
    
    @State private var isGridView = true
    @State private var sortOrder: SortOrder = .lastRead
    @State private var searchText = ""
    @State private var selectedCategory: MangaCategory = .none
    @State private var isRefreshing = false
    @State private var showGenreFilter = false
    @State private var selectedGenres: Set<String> = []
    @State private var showCategoryPicker = false
    @State private var mangaToChangeCategory: LibraryManga?
    
    enum SortOrder: String, CaseIterable {
        case lastRead = "Last Read"
        case title = "Title"
        case dateAdded = "Date Added"
        case unread = "Unread"
        case progress = "Progress"
    }
    
    private let gridColumns = [
        GridItem(.adaptive(minimum: 120), spacing: 12)
    ]
    
    private var availableGenres: [String] {
        return [
            "Action", "Adventure", "Comedy", "Drama", "Fantasy",
            "Horror", "Isekai", "Martial Arts", "Mystery", "Psychological",
            "Romance", "Sci-Fi", "Slice of Life", "Sports", "Supernatural",
            "Thriller", "Tragedy", "Shounen", "Shoujo", "Seinen", "Josei",
            "Ecchi", "Harem", "Mecha", "Music", "School Life", "Historical"
        ].sorted()
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !libraryStore.library.isEmpty {
                    categoryTabsView
                    
                    if !selectedGenres.isEmpty {
                        selectedGenresBarView
                    }
                }
                
                contentView
            }
            .background(settings.backgroundColor)
            .navigationTitle("Library")
            .searchable(text: $searchText, prompt: "Search library...")
            .toolbar {
                toolbarContent
            }
            .sheet(isPresented: $showGenreFilter) {
                LibraryGenreFilterSheet(
                    availableGenres: availableGenres,
                    selectedGenres: $selectedGenres
                )
                .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showCategoryPicker) {
                if let manga = mangaToChangeCategory {
                    CategoryPickerSheet(
                        manga: manga,
                        currentCategory: manga.category,
                        onSelect: { category in
                            libraryStore.updateCategory(mangaId: manga.id, category: category)
                            HapticManager.shared.success()
                        }
                    )
                    .presentationDetents([.medium])
                }
            }
        }
    }
    
    @ViewBuilder
    private var contentView: some View {
        if libraryStore.library.isEmpty {
            emptyLibraryView
        } else if filteredLibrary.isEmpty {
            emptyFilterView
        } else if isGridView {
            gridView
        } else {
            listView
        }
    }
    
    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            HStack(spacing: 12) {
                Button {
                    HapticManager.shared.light()
                    Task {
                        await checkForUpdates()
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .rotationEffect(.degrees(isRefreshing ? 360 : 0))
                        .animation(isRefreshing ? .linear(duration: 1).repeatForever(autoreverses: false) : .default, value: isRefreshing)
                }
                .disabled(isRefreshing)
                
                Button {
                    HapticManager.shared.light()
                    showGenreFilter.toggle()
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                        
                        if !selectedGenres.isEmpty {
                            Circle()
                                .fill(Color.blue)
                                .frame(width: 8, height: 8)
                                .offset(x: 2, y: -2)
                        }
                    }
                }
                
                Menu {
                    ForEach(SortOrder.allCases, id: \.self) { order in
                        Button {
                            HapticManager.shared.selection()
                            sortOrder = order
                        } label: {
                            HStack {
                                Text(order.rawValue)
                                if sortOrder == order {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                }
                
                Button {
                    HapticManager.shared.light()
                    isGridView.toggle()
                } label: {
                    Image(systemName: isGridView ? "list.bullet" : "square.grid.2x2")
                }
            }
        }
    }
    
    private var categoryTabsView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(MangaCategory.allCases, id: \.self) { category in
                    categoryButton(for: category)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
        .background(settings.isOLED ? Color.black : Color(.systemBackground))
    }
    
    private func categoryButton(for category: MangaCategory) -> some View {
        let count = categoryCount(for: category)
        let isSelected = selectedCategory == category
        
        return Button {
            HapticManager.shared.selection()
            selectedCategory = category
        } label: {
            HStack(spacing: 4) {
                Image(systemName: category.icon)
                    .font(.caption)
                Text(category == .none ? "All" : category.rawValue)
                    .font(.caption)
                if count > 0 {
                    Text("\(count)")
                        .font(.caption2)
                        .foregroundColor(isSelected ? .white.opacity(0.8) : .secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(isSelected ? category.color : (settings.isOLED ? Color.white.opacity(0.1) : Color(.systemGray5)))
            .foregroundColor(isSelected ? .white : .primary)
            .cornerRadius(20)
        }
    }
    
    private func categoryCount(for category: MangaCategory) -> Int {
        if category == .none {
            return libraryStore.library.count
        }
        return libraryStore.library.filter { $0.category == category }.count
    }
    
    private var selectedGenresBarView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    HapticManager.shared.light()
                    selectedGenres.removeAll()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "xmark")
                        Text("Clear")
                    }
                    .font(.caption)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.red.opacity(0.2))
                    .foregroundColor(.red)
                    .cornerRadius(16)
                }
                
                ForEach(Array(selectedGenres).sorted(), id: \.self) { genre in
                    genreChip(genre: genre)
                }
            }
            .padding(.horizontal)
        }
        .padding(.vertical, 8)
        .background(settings.isOLED ? Color.black : Color(.systemBackground))
    }
    
    private func genreChip(genre: String) -> some View {
        Button {
            HapticManager.shared.selection()
            selectedGenres.remove(genre)
        } label: {
            HStack(spacing: 4) {
                Text(genre)
                Image(systemName: "xmark.circle.fill")
                    .font(.caption2)
            }
            .font(.caption)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(16)
        }
    }
    
    private var emptyLibraryView: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "books.vertical")
                .font(.system(size: 70))
                .foregroundColor(.secondary)
            Text("Your library is empty")
                .font(.title2)
                .fontWeight(.semibold)
            Text("Browse sources and add manga to your library")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(settings.backgroundColor)
    }
    
    private var emptyFilterView: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "magnifyingglass")
                .font(.system(size: 70))
                .foregroundColor(.secondary)
            Text("No matching manga")
                .font(.title2)
                .fontWeight(.semibold)
            Text("Try adjusting your filters")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            if !selectedGenres.isEmpty {
                Button {
                    HapticManager.shared.light()
                    selectedGenres.removeAll()
                } label: {
                    Text("Clear Genre Filters")
                        .font(.subheadline)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }
            }
            
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(settings.backgroundColor)
    }
    
    private var gridView: some View {
        ScrollView {
            if !selectedGenres.isEmpty {
                Text("\(filteredLibrary.count) manga matching filters")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.top, 8)
            }
            
            LazyVGrid(columns: gridColumns, spacing: 16) {
                ForEach(filteredLibrary) { manga in
                    gridItem(manga: manga)
                }
            }
            .padding()
        }
        .refreshable {
            await checkForUpdates()
        }
        .background(settings.backgroundColor)
    }
    
    private func gridItem(manga: LibraryManga) -> some View {
        NavigationLink(destination: LibraryMangaDetailView(manga: manga)) {
            MangaGridItemWithProgress(
                manga: manga,
                progress: libraryStore.getReadProgressForLibraryManga(manga)
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            categoryMenuContent(for: manga)
            Divider()
            Button(role: .destructive) {
                HapticManager.shared.warning()
                libraryStore.removeFromLibrary(mangaId: manga.id)
            } label: {
                Label("Remove from Library", systemImage: "trash")
            }
        }
    }
    
    private var listView: some View {
        List {
            if !selectedGenres.isEmpty {
                Section {
                    Text("\(filteredLibrary.count) manga matching filters")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .listRowBackground(Color.clear)
            }
            
            ForEach(filteredLibrary) { manga in
                listRow(manga: manga)
            }
        }
        .listStyle(.plain)
        .refreshable {
            await checkForUpdates()
        }
        .scrollContentBackground(settings.isOLED ? .hidden : .automatic)
        .background(settings.backgroundColor)
    }
    
    private func listRow(manga: LibraryManga) -> some View {
        NavigationLink(destination: LibraryMangaDetailView(manga: manga)) {
            LibraryListRow(
                manga: manga,
                progress: libraryStore.getReadProgressForLibraryManga(manga)
            )
        }
        .listRowBackground(settings.isOLED ? Color.black : nil)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                HapticManager.shared.warning()
                libraryStore.removeFromLibrary(mangaId: manga.id)
            } label: {
                Label("Remove", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                mangaToChangeCategory = manga
                showCategoryPicker = true
            } label: {
                Label("Category", systemImage: "folder")
            }
            .tint(.blue)
            
            // Quick category buttons based on current state
            if manga.category != .reading {
                Button {
                    HapticManager.shared.selection()
                    libraryStore.updateCategory(mangaId: manga.id, category: .reading)
                } label: {
                    Label("Reading", systemImage: "book")
                }
                .tint(.blue)
            }
            
            if manga.category != .completed {
                Button {
                    HapticManager.shared.selection()
                    libraryStore.updateCategory(mangaId: manga.id, category: .completed)
                } label: {
                    Label("Complete", systemImage: "checkmark.circle")
                }
                .tint(.green)
            }
        }
        .contextMenu {
            categoryMenuContent(for: manga)
            Divider()
            Button(role: .destructive) {
                HapticManager.shared.warning()
                libraryStore.removeFromLibrary(mangaId: manga.id)
            } label: {
                Label("Remove from Library", systemImage: "trash")
            }
        }
    }
    
    @ViewBuilder
    private func categoryMenuContent(for manga: LibraryManga) -> some View {
        Menu {
            ForEach(MangaCategory.allCases.filter { $0 != .none }, id: \.self) { category in
                Button {
                    HapticManager.shared.selection()
                    libraryStore.updateCategory(mangaId: manga.id, category: category)
                } label: {
                    HStack {
                        Label(category.rawValue, systemImage: category.icon)
                        if manga.category == category {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
            
            if manga.category != .none {
                Divider()
                Button {
                    HapticManager.shared.selection()
                    libraryStore.updateCategory(mangaId: manga.id, category: .none)
                } label: {
                    Label("Remove Category", systemImage: "xmark.circle")
                }
            }
        } label: {
            Label("Set Category", systemImage: "folder")
        }
        
        // Quick category picker in context menu
        Button {
            mangaToChangeCategory = manga
            showCategoryPicker = true
        } label: {
            Label("Change Category...", systemImage: "folder.badge.gearshape")
        }
    }
    
    private var filteredLibrary: [LibraryManga] {
        var result: [LibraryManga]
        
        if selectedCategory == .none {
            result = libraryStore.library
        } else {
            result = libraryStore.getMangaByCategory(selectedCategory)
        }
        
        if !searchText.isEmpty {
            result = result.filter { $0.title.localizedCaseInsensitiveContains(searchText) }
        }
        
        switch sortOrder {
        case .lastRead:
            result.sort { ($0.lastReadAt ?? .distantPast) > ($1.lastReadAt ?? .distantPast) }
        case .title:
            result.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .dateAdded:
            result.sort { $0.dateAdded > $1.dateAdded }
        case .unread:
            result.sort { $0.unreadCount > $1.unreadCount }
        case .progress:
            result.sort {
                libraryStore.getReadProgressForLibraryManga($0) > libraryStore.getReadProgressForLibraryManga($1)
            }
        }
        
        return result
    }
    
    private func checkForUpdates() async {
        isRefreshing = true
        await libraryStore.checkForUpdates()
        isRefreshing = false
        HapticManager.shared.success()
    }
}

// MARK: - Category Picker Sheet

struct CategoryPickerSheet: View {
    let manga: LibraryManga
    let currentCategory: MangaCategory
    let onSelect: (MangaCategory) -> Void
    
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        CachedAsyncImage(url: manga.coverURL, width: 50, height: 75)
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text(manga.title)
                                .font(.headline)
                                .lineLimit(2)
                            
                            if currentCategory != .none {
                                HStack(spacing: 4) {
                                    Text("Current:")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    CategoryBadge(category: currentCategory)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                
                Section("Select Category") {
                    ForEach(MangaCategory.allCases.filter { $0 != .none }, id: \.self) { category in
                        Button {
                            onSelect(category)
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: category.icon)
                                    .foregroundColor(category.color)
                                    .frame(width: 24)
                                
                                Text(category.rawValue)
                                    .foregroundColor(.primary)
                                
                                Spacer()
                                
                                if currentCategory == category {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
                
                if currentCategory != .none {
                    Section {
                        Button(role: .destructive) {
                            onSelect(.none)
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: "xmark.circle")
                                Text("Remove Category")
                            }
                        }
                    }
                }
            }
            .navigationTitle("Set Category")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Supporting Views

struct MangaGridItemWithProgress: View {
    let manga: LibraryManga
    let progress: Double
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ZStack(alignment: .topTrailing) {
                coverWithProgress
                unreadBadge
                completedBadge
            }
            .overlay(alignment: .bottomLeading) {
                if manga.category != .none {
                    CategoryBadge(category: manga.category)
                        .padding(4)
                }
            }
            
            Text(manga.title)
                .font(.caption)
                .fontWeight(.medium)
                .lineLimit(2)
                .frame(width: 120, alignment: .leading)
        }
    }
    
    private var coverWithProgress: some View {
        ZStack(alignment: .bottom) {
            CachedAsyncImage(url: manga.coverURL, width: 120, height: 180)
            
            if progress > 0 {
                progressBar
            }
        }
    }
    
    private var progressBar: some View {
        VStack {
            Spacer()
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.black.opacity(0.6))
                        .frame(height: 4)
                    
                    Rectangle()
                        .fill(progressColor)
                        .frame(width: geo.size.width * progress, height: 4)
                }
            }
            .frame(height: 4)
        }
        .frame(width: 120, height: 180)
        .cornerRadius(6)
        .clipped()
    }
    
    @ViewBuilder
    private var unreadBadge: some View {
        if manga.unreadCount > 0 {
            Text("\(manga.unreadCount)")
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.blue)
                .cornerRadius(8)
                .padding(4)
        }
    }
    
    @ViewBuilder
    private var completedBadge: some View {
        if progress >= 1.0 {
            Image(systemName: "checkmark.circle.fill")
                .font(.caption)
                .foregroundColor(.green)
                .background(Color.white.clipShape(Circle()))
                .padding(4)
                .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }
    
    private var progressColor: Color {
        if progress >= 1.0 {
            return .green
        } else if progress >= 0.5 {
            return .blue
        } else {
            return .orange
        }
    }
}

struct LibraryListRow: View {
    let manga: LibraryManga
    let progress: Double
    
    var body: some View {
        HStack(spacing: 12) {
            coverWithProgress
            infoStack
            Spacer()
            completedIcon
        }
        .padding(.vertical, 4)
    }
    
    private var coverWithProgress: some View {
        ZStack(alignment: .bottom) {
            CachedAsyncImage(url: manga.coverURL, width: 60, height: 90)
            
            if progress > 0 {
                VStack {
                    Spacer()
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Rectangle()
                                .fill(Color.black.opacity(0.6))
                                .frame(height: 3)
                            
                            Rectangle()
                                .fill(progressColor)
                                .frame(width: geo.size.width * progress, height: 3)
                        }
                    }
                    .frame(height: 3)
                }
                .frame(width: 60, height: 90)
                .cornerRadius(6)
                .clipped()
            }
        }
    }
    
    private var infoStack: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(manga.title)
                .font(.headline)
                .lineLimit(2)
            
            if let author = manga.author {
                Text(author)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            HStack(spacing: 8) {
                if manga.unreadCount > 0 {
                    Text("\(manga.unreadCount) unread")
                        .font(.caption)
                        .foregroundColor(.blue)
                }
                
                if manga.category != .none {
                    CategoryBadge(category: manga.category)
                }
            }
            
            HStack(spacing: 4) {
                ProgressView(value: progress)
                    .frame(width: 60)
                    .tint(progressColor)
                
                Text(progressText)
                    .font(.caption2)
                    .foregroundColor(progressColor)
            }
        }
    }
    
    @ViewBuilder
    private var completedIcon: some View {
        if progress >= 1.0 {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
        }
    }
    
    private var progressColor: Color {
        if progress >= 1.0 {
            return .green
        } else if progress >= 0.5 {
            return .blue
        } else {
            return .orange
        }
    }
    
    private var progressText: String {
        if progress >= 1.0 {
            return "Complete"
        } else {
            return "\(Int(progress * 100))%"
        }
    }
}

struct CategoryBadge: View {
    let category: MangaCategory
    
    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: category.icon)
                .font(.system(size: 8))
            Text(category.rawValue)
                .font(.system(size: 8))
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .background(category.color.opacity(0.9))
        .foregroundColor(.white)
        .cornerRadius(4)
    }
}

struct LibraryGenreFilterSheet: View {
    let availableGenres: [String]
    @Binding var selectedGenres: Set<String>
    
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var tempSelected: Set<String> = []
    
    var filteredGenres: [String] {
        if searchText.isEmpty {
            return availableGenres
        }
        return availableGenres.filter { $0.localizedCaseInsensitiveContains(searchText) }
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !tempSelected.isEmpty {
                    HStack {
                        Text("\(tempSelected.count) selected")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        Spacer()
                        Button("Clear All") {
                            HapticManager.shared.light()
                            tempSelected.removeAll()
                        }
                        .font(.subheadline)
                        .foregroundColor(.red)
                    }
                    .padding()
                    .background(Color(.systemGray6))
                }
                
                List {
                    ForEach(filteredGenres, id: \.self) { genre in
                        Button {
                            HapticManager.shared.selection()
                            if tempSelected.contains(genre) {
                                tempSelected.remove(genre)
                            } else {
                                tempSelected.insert(genre)
                            }
                        } label: {
                            HStack {
                                Text(genre)
                                    .foregroundColor(.primary)
                                Spacer()
                                if tempSelected.contains(genre) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.blue)
                                } else {
                                    Image(systemName: "circle")
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
            .navigationTitle("Filter by Genre")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Search genres...")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Apply") {
                        HapticManager.shared.medium()
                        selectedGenres = tempSelected
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                tempSelected = selectedGenres
            }
        }
    }
}
