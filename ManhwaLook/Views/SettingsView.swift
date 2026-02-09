import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject var settings: SettingsStore
    @EnvironmentObject var libraryStore: LibraryStore
    @EnvironmentObject var downloadStore: DownloadStore
    
    @State private var showClearCacheAlert = false
    @State private var showClearHistoryAlert = false
    @State private var showBackupExporter = false
    @State private var showBackupImporter = false
    @State private var showRestoreSuccessAlert = false
    @State private var showRestoreFailureAlert = false
    @State private var backupData: Data?
    
    var body: some View {
        NavigationStack {
            Form {
                appearanceSection
                readerSection
                contentSection
                serverSection
                storageSection
                backupSection
                aboutSection
            }
            .navigationTitle("Settings")
            .background(settings.backgroundColor)
            .scrollContentBackground(settings.isOLED ? .hidden : .automatic)
        }
        .alert("Clear Image Cache?", isPresented: $showClearCacheAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Clear", role: .destructive) {
                ImageCache.shared.clearCache()
                HapticManager.shared.success()
            }
        } message: {
            Text("This will clear all cached images. They will be re-downloaded as needed.")
        }
        .alert("Clear Search History?", isPresented: $showClearHistoryAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Clear", role: .destructive) {
                libraryStore.clearSearchHistory()
                HapticManager.shared.success()
            }
        } message: {
            Text("This will clear your search history.")
        }
        .alert("Restore Successful", isPresented: $showRestoreSuccessAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Your library has been restored from backup.")
        }
        .alert("Restore Failed", isPresented: $showRestoreFailureAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Failed to restore from backup. The file may be corrupted.")
        }
        .fileExporter(
            isPresented: $showBackupExporter,
            document: BackupDocument(data: backupData ?? Data()),
            contentType: .json,
            defaultFilename: "manhwalook_backup_\(formattedDate).json"
        ) { result in
            if case .success = result {
                HapticManager.shared.success()
            }
        }
        .fileImporter(
            isPresented: $showBackupImporter,
            allowedContentTypes: [.json]
        ) { result in
            handleBackupImport(result)
        }
    }
    
    private var appearanceSection: some View {
        Section("Appearance") {
            Picker("Theme", selection: $settings.appTheme) {
                ForEach(AppTheme.allCases, id: \.self) { theme in
                    Text(theme.rawValue).tag(theme)
                }
            }
            
            if settings.appTheme == .oled {
                HStack {
                    Image(systemName: "moon.fill")
                        .foregroundColor(.purple)
                    Text("True black for OLED displays")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }
    
    private var readerSection: some View {
        Section("Reader") {
            Picker("Reading Mode", selection: $settings.readingMode) {
                ForEach(ReadingMode.allCases, id: \.self) { mode in
                    Label(mode.rawValue, systemImage: mode.icon).tag(mode)
                }
            }
            
            Toggle("Keep Screen On While Reading", isOn: $settings.keepScreenOn)
        }
    }
    
    private var contentSection: some View {
        Section("Content") {
            Toggle("Show NSFW Sources", isOn: $settings.showNSFW)
            
            if settings.showNSFW {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text("Adult content sources will be visible")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }
    
    private var serverSection: some View {
        Section("Server") {
            HStack {
                Text("Server URL")
                Spacer()
                Text("10.0.0.17:4567")
                    .foregroundColor(.secondary)
            }
        }
    }
    
    private var storageSection: some View {
        Section("Storage") {
            HStack {
                Text("Downloaded Chapters")
                Spacer()
                Text("\(downloadStore.downloadedChapters.count)")
                    .foregroundColor(.secondary)
            }
            
            Button {
                HapticManager.shared.light()
                showClearCacheAlert = true
            } label: {
                HStack {
                    Text("Clear Image Cache")
                    Spacer()
                    Image(systemName: "trash")
                        .foregroundColor(.red)
                }
            }
            
            Button {
                HapticManager.shared.light()
                showClearHistoryAlert = true
            } label: {
                HStack {
                    Text("Clear Search History")
                    Spacer()
                    Image(systemName: "clock.arrow.circlepath")
                        .foregroundColor(.red)
                }
            }
        }
    }
    
    private var backupSection: some View {
        Section("Backup & Restore") {
            Button {
                HapticManager.shared.light()
                backupData = libraryStore.createBackup()
                showBackupExporter = true
            } label: {
                HStack {
                    Image(systemName: "square.and.arrow.up")
                        .foregroundColor(.blue)
                    Text("Create Backup")
                }
            }
            
            Button {
                HapticManager.shared.light()
                showBackupImporter = true
            } label: {
                HStack {
                    Image(systemName: "square.and.arrow.down")
                        .foregroundColor(.blue)
                    Text("Restore from Backup")
                }
            }
        }
    }
    
    private var aboutSection: some View {
        Section("About") {
            HStack {
                Text("Version")
                Spacer()
                Text("1.0.0")
                    .foregroundColor(.secondary)
            }
            
            HStack {
                Text("Developer")
                Spacer()
                Text("ManhwaLook")
                    .foregroundColor(.secondary)
            }
        }
    }
    
    private var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }
    
    private func handleBackupImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            guard url.startAccessingSecurityScopedResource() else { return }
            defer { url.stopAccessingSecurityScopedResource() }
            
            if let data = try? Data(contentsOf: url) {
                if libraryStore.restoreBackup(from: data) {
                    HapticManager.shared.success()
                    showRestoreSuccessAlert = true
                } else {
                    HapticManager.shared.error()
                    showRestoreFailureAlert = true
                }
            }
        case .failure:
            HapticManager.shared.error()
            showRestoreFailureAlert = true
        }
    }
}

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    
    var data: Data
    
    init(data: Data) {
        self.data = data
    }
    
    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }
    
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
