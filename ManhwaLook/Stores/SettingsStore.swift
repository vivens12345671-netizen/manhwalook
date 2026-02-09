import SwiftUI

enum AppTheme: String, CaseIterable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"
    case oled = "OLED"
}

enum ReadingMode: String, CaseIterable {
    case vertical = "Vertical"
    case horizontalLTR = "Horizontal (LTR)"
    case horizontalRTL = "Horizontal (RTL)"
    
    var icon: String {
        switch self {
        case .vertical: return "arrow.up.arrow.down"
        case .horizontalLTR: return "arrow.left.arrow.right"
        case .horizontalRTL: return "arrow.right.arrow.left"
        }
    }
}

class SettingsStore: ObservableObject {
    @AppStorage("appTheme") var appTheme: AppTheme = .system
    @AppStorage("readingMode") var readingMode: ReadingMode = .vertical
    @AppStorage("keepScreenOn") var keepScreenOn: Bool = true
    @AppStorage("showNSFW") var showNSFW: Bool = false
    
    var isOLED: Bool {
        appTheme == .oled
    }
    
    var backgroundColor: Color {
        isOLED ? .black : Color(.systemBackground)
    }
}
