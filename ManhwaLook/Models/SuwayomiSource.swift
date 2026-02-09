import Foundation

struct SuwayomiSource: Identifiable, Hashable, Decodable {
    let id: String
    let name: String
    let lang: String
    let isNsfw: Bool
    let iconUrl: String?
    
    var iconURL: URL? {
        guard let iconUrl = iconUrl else { return nil }
        if iconUrl.hasPrefix("http") {
            return URL(string: iconUrl)
        } else {
            return URL(string: "http://10.0.0.17:4567\(iconUrl)")
        }
    }
}
