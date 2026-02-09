import Foundation
import SwiftSoup

extension Element {
    // Helper to safely get text or return nil
    func textOrNil() -> String? {
        if let t = try? self.text(), !t.isEmpty {
            return t
        }
        return nil
    }
}

extension String {
    // Clean up strings (remove newlines/tabs often found in scraped text)
    func clean() -> String {
        return self.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
