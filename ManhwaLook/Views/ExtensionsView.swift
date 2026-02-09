import SwiftUI

struct ExtensionsView: View {
    @StateObject private var sourceManager = SourceManager.shared
    @State private var searchText = ""
    @State private var selectedLanguages: Set<String> = [] // Empty = show all languages
    @State private var showNSFW = false
    @State private var showInstalledOnly = false
    @State private var showLanguageFilter = false
    @State private var showAddRepository = false
    @State private var installingSourceId: String?
    
    private let availableLanguages = [
        "en": "English",
        "ja": "Japanese",
        "ko": "Korean",
        "zh": "Chinese",
        "zh-Hans": "Chinese (Simplified)",
        "zh-Hant": "Chinese (Traditional)",
        "es": "Spanish",
        "es-419": "Spanish (Latin America)",
        "fr": "French",
        "pt": "Portuguese",
        "pt-BR": "Portuguese (Brazil)",
        "ru": "Russian",
        "id": "Indonesian",
        "vi": "Vietnamese",
        "th": "Thai",
        "ar": "Arabic",
        "de": "German",
        "it": "Italian",
        "pl": "Polish",
        "tr": "Turkish",
        "uk": "Ukrainian",
        "multi": "Multi-language",
        "All": "All Languages"
    ]
    
    var filteredSources: [AidokuSourceInfo] {
        let sources = sourceManager.filterSources(
            searchText: searchText,
            languages: selectedLanguages,
            showNSFW: showNSFW,
            installedOnly: showInstalledOnly
        )
        // Sort: supported sources first, then alphabetically
        return sources.sorted { a, b in
            let aSupported = SourceRouter.shared.hasNativeImplementation(sourceId: a.id)
            let bSupported = SourceRouter.shared.hasNativeImplementation(sourceId: b.id)
            if aSupported != bSupported {
                return aSupported // Supported sources come first
            }
            return a.name < b.name
        }
    }
    
    var body: some View {
        NavigationStack {
            Group {
                if sourceManager.isLoading && sourceManager.availableSources.isEmpty {
                    loadingView
                } else if sourceManager.availableSources.isEmpty {
                    emptyView
                } else {
                    sourceListView
                }
            }
            .navigationTitle("Extensions (\(sourceManager.availableSources.count))")
            .searchable(text: $searchText, prompt: "Search sources...")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Toggle("Installed Only", isOn: $showInstalledOnly)
                        Toggle("Show NSFW", isOn: $showNSFW)
                        Divider()
                        Button {
                            showLanguageFilter = true
                        } label: {
                            Label("Filter Languages", systemImage: "globe")
                        }
                        Divider()
                        Button {
                            showAddRepository = true
                        } label: {
                            Label("Add Repository", systemImage: "plus")
                        }
                        Button {
                            Task {
                                await sourceManager.fetchAllSources()
                            }
                        } label: {
                            Label("Refresh", systemImage: "arrow.clockwise")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .sheet(isPresented: $showLanguageFilter) {
                LanguageFilterSheet(
                    selectedLanguages: $selectedLanguages,
                    availableLanguages: availableLanguages
                )
            }
            .sheet(isPresented: $showAddRepository) {
                AddRepositorySheet(sourceManager: sourceManager)
            }
            .task {
                if sourceManager.availableSources.isEmpty {
                    await sourceManager.fetchAllSources()
                }
            }
        }
    }
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading sources...")
                .foregroundStyle(.secondary)
        }
    }
    
    private var emptyView: some View {
        ContentUnavailableView {
            Label("No Sources", systemImage: "square.stack.3d.up.slash")
        } description: {
            Text("Add a repository to get started with extensions")
        } actions: {
            Button("Add Repository") {
                showAddRepository = true
            }
            .buttonStyle(.borderedProminent)
        }
    }
    
    private var sourceListView: some View {
        List {
            // Installed section
            if !showInstalledOnly {
                let installedSources = filteredSources.filter { sourceManager.isInstalled($0) }
                if !installedSources.isEmpty {
                    Section("Installed") {
                        ForEach(installedSources) { source in
                            SourceRow(
                                source: source,
                                isInstalled: true,
                                hasUpdate: sourceManager.hasUpdate(source),
                                isInstalling: installingSourceId == source.id,
                                onInstall: { await installSource(source) },
                                onUninstall: { uninstallSource(source) }
                            )
                        }
                    }
                }
            }
            
            // Available section
            let availableSources = showInstalledOnly
                ? filteredSources
                : filteredSources.filter { !sourceManager.isInstalled($0) }
            
            if !availableSources.isEmpty {
                Section(showInstalledOnly ? "Installed" : "Available") {
                    ForEach(availableSources) { source in
                        SourceRow(
                            source: source,
                            isInstalled: sourceManager.isInstalled(source),
                            hasUpdate: sourceManager.hasUpdate(source),
                            isInstalling: installingSourceId == source.id,
                            onInstall: { await installSource(source) },
                            onUninstall: { uninstallSource(source) }
                        )
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .refreshable {
            await sourceManager.fetchAllSources()
        }
    }
    
    private func installSource(_ source: AidokuSourceInfo) async {
        installingSourceId = source.id
        
        // Find the repository URL for this source
        let repoURL = sourceManager.sourceRepositories.first?.url ?? ""
        
        do {
            try await sourceManager.installSource(source, from: repoURL)
        } catch {
            print("Failed to install source: \(error)")
        }
        
        installingSourceId = nil
    }
    
    private func uninstallSource(_ source: AidokuSourceInfo) {
        if let installed = sourceManager.getInstalledSource(source.id) {
            sourceManager.uninstallSource(installed)
        }
    }
}

// MARK: - Source Row
struct SourceRow: View {
    let source: AidokuSourceInfo
    let isInstalled: Bool
    let hasUpdate: Bool
    let isInstalling: Bool
    let onInstall: () async -> Void
    let onUninstall: () -> Void
    
    private var isNativelySupported: Bool {
        SourceRouter.shared.hasNativeImplementation(sourceId: source.id)
    }
    
    var body: some View {
        HStack(spacing: 12) {
            // Icon
            AsyncImage(url: iconURL) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } placeholder: {
                Image(systemName: "doc.text")
                    .font(.title2)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 44, height: 44)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .opacity(isNativelySupported ? 1.0 : 0.6)
            
            // Info
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(source.name)
                        .font(.headline)
                        .foregroundStyle(isNativelySupported ? .primary : .secondary)
                    
                    if isNativelySupported {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                    
                    if source.isNSFW {
                        Text("18+")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.red)
                            .clipShape(Capsule())
                    }
                }
                
                HStack(spacing: 8) {
                    Text(source.primaryLanguage.uppercased())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    Text("v\(source.version)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    if !isNativelySupported {
                        Text("Not Supported")
                            .font(.caption2)
                            .fontWeight(.medium)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.orange)
                            .clipShape(Capsule())
                    }
                    
                    if hasUpdate {
                        Text("Update")
                            .font(.caption2)
                            .fontWeight(.medium)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.blue)
                            .clipShape(Capsule())
                    }
                }
            }
            
            Spacer()
            
            // Action button
            if isInstalling {
                ProgressView()
                    .frame(width: 32, height: 32)
            } else if isInstalled && !hasUpdate {
                Menu {
                    Button(role: .destructive) {
                        onUninstall()
                    } label: {
                        Label("Uninstall", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.green)
                }
            } else {
                Button {
                    Task {
                        await onInstall()
                    }
                } label: {
                    Image(systemName: hasUpdate ? "arrow.down.circle" : "plus.circle")
                        .font(.title2)
                        .foregroundStyle(hasUpdate ? .blue : .accentColor)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
    }
    
    private var iconURL: URL? {
        // If installed, try to load local icon
        if let installed = SourceManager.shared.getInstalledSource(source.id),
           let iconPath = installed.iconPath {
            return URL(fileURLWithPath: iconPath)
        }
        
        // Otherwise, try to construct URL from repository
        guard let iconURLString = source.iconURL else { return nil }
        
        // Try to construct full URL from the first repository
        if let repo = SourceManager.shared.sourceRepositories.first,
           let baseURL = URL(string: repo.url)?.deletingLastPathComponent() {
            return baseURL.appendingPathComponent(iconURLString)
        }
        
        // If it's already a full URL, use it directly
        return URL(string: iconURLString)
    }
}

// MARK: - Language Filter Sheet
struct LanguageFilterSheet: View {
    @Binding var selectedLanguages: Set<String>
    let availableLanguages: [String: String]
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            List {
                ForEach(availableLanguages.sorted(by: { $0.value < $1.value }), id: \.key) { code, name in
                    HStack {
                        Text(name)
                        Spacer()
                        if selectedLanguages.contains(code) {
                            Image(systemName: "checkmark")
                                .foregroundStyle(.blue)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if selectedLanguages.contains(code) {
                            selectedLanguages.remove(code)
                        } else {
                            selectedLanguages.insert(code)
                        }
                    }
                }
            }
            .navigationTitle("Languages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("Clear") {
                        selectedLanguages.removeAll()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Add Repository Sheet
struct AddRepositorySheet: View {
    @ObservedObject var sourceManager: SourceManager
    @Environment(\.dismiss) private var dismiss
    
    @State private var name = ""
    @State private var url = ""
    @State private var isLoading = false
    @State private var error: String?
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Repository Name", text: $name)
                    TextField("Repository URL", text: $url)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                } footer: {
                    Text("Enter the URL to an Aidoku-compatible source list (index.min.json)")
                }
                
                if let error = error {
                    Section {
                        Text(error)
                            .foregroundStyle(.red)
                    }
                }
                
                Section {
                    ForEach(sourceManager.sourceRepositories) { repo in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(repo.name)
                                    .font(.headline)
                                Text(repo.url)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                        }
                    }
                    .onDelete { indexSet in
                        for index in indexSet {
                            sourceManager.removeRepository(sourceManager.sourceRepositories[index])
                        }
                    }
                } header: {
                    Text("Current Repositories")
                }
            }
            .navigationTitle("Repositories")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add") {
                        addRepository()
                    }
                    .disabled(name.isEmpty || url.isEmpty || isLoading)
                }
            }
        }
    }
    
    private func addRepository() {
        guard !name.isEmpty, !url.isEmpty else { return }
        
        // Validate URL
        guard URL(string: url) != nil else {
            error = "Invalid URL"
            return
        }
        
        sourceManager.addRepository(name: name, url: url)
        
        Task {
            await sourceManager.fetchAllSources()
        }
        
        dismiss()
    }
}

#Preview {
    ExtensionsView()
}
