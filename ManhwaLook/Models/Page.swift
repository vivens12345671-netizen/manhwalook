import Foundation

struct Page: Identifiable, Codable {
    let index: Int
    let urlString: String
    
    var id: Int { index }
    
    var imageURL: URL? {
        if urlString.hasPrefix("http") {
            return URL(string: urlString)
        } else if urlString.hasPrefix("file://") {
            return URL(string: urlString)
        } else {
            return URL(string: "http://10.0.0.17:4567\(urlString)")
        }
    }
    
    // Primary initializer
    init(index: Int, urlString: String) {
        self.index = index
        self.urlString = urlString
    }
}
