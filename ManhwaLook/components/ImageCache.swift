import UIKit

class ImageCache {
    static let shared = ImageCache()
    
    private var cache = NSCache<NSString, UIImage>()
    private var downloadingURLs = Set<URL>()
    private var failedURLs = Set<URL>()
    private let lock = NSLock()
    
    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        config.waitsForConnectivity = true
        config.urlCache = URLCache(memoryCapacity: 50_000_000, diskCapacity: 100_000_000)
        return URLSession(configuration: config)
    }()
    
    private init() {
        cache.countLimit = 200
        cache.totalCostLimit = 100 * 1024 * 1024 // 100MB
    }
    
    func get(url: URL) -> UIImage? {
        return cache.object(forKey: url.absoluteString as NSString)
    }
    
    func set(url: URL, image: UIImage) {
        cache.setObject(image, forKey: url.absoluteString as NSString)
    }
    
    func download(url: URL, priority: Bool = false, retryCount: Int = 2, completion: @escaping (UIImage?) -> Void) {
        // Check cache first
        if let cached = get(url: url) {
            completion(cached)
            return
        }
        
        // Check if URL previously failed too many times
        lock.lock()
        let hasFailed = failedURLs.contains(url)
        lock.unlock()
        
        if hasFailed && retryCount <= 0 {
            completion(nil)
            return
        }
        
        // Check if already downloading
        lock.lock()
        if downloadingURLs.contains(url) {
            lock.unlock()
            // Wait and check cache again
            DispatchQueue.global().asyncAfter(deadline: .now() + 1.0) { [weak self] in
                if let cached = self?.get(url: url) {
                    DispatchQueue.main.async {
                        completion(cached)
                    }
                } else {
                    // Try again after waiting
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        self?.download(url: url, priority: priority, retryCount: retryCount - 1, completion: completion)
                    }
                }
            }
            return
        }
        downloadingURLs.insert(url)
        lock.unlock()
        
        // Create request with headers
        var request = URLRequest(url: url)
        request.cachePolicy = .returnCacheDataElseLoad
        request.addValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
        request.addValue("image/*", forHTTPHeaderField: "Accept")
        
        // Download
        let task = session.dataTask(with: request) { [weak self] data, response, error in
            defer {
                self?.lock.lock()
                self?.downloadingURLs.remove(url)
                self?.lock.unlock()
            }
            
            // Handle errors
            if let error = error {
                print("DEBUG: Image download error for \(url.lastPathComponent): \(error.localizedDescription)")
                
                // Retry on timeout
                if (error as NSError).code == NSURLErrorTimedOut && retryCount > 0 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        self?.download(url: url, priority: priority, retryCount: retryCount - 1, completion: completion)
                    }
                    return
                }
                
                // Mark as failed
                self?.lock.lock()
                self?.failedURLs.insert(url)
                self?.lock.unlock()
                
                DispatchQueue.main.async {
                    completion(nil)
                }
                return
            }
            
            // Check response
            if let httpResponse = response as? HTTPURLResponse {
                guard (200...299).contains(httpResponse.statusCode) else {
                    print("DEBUG: Image HTTP error \(httpResponse.statusCode) for \(url.lastPathComponent)")
                    
                    // Retry on server errors
                    if httpResponse.statusCode >= 500 && retryCount > 0 {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                            self?.download(url: url, priority: priority, retryCount: retryCount - 1, completion: completion)
                        }
                        return
                    }
                    
                    DispatchQueue.main.async {
                        completion(nil)
                    }
                    return
                }
            }
            
            // Parse image
            guard let data = data, let image = UIImage(data: data) else {
                print("DEBUG: Failed to parse image data for \(url.lastPathComponent)")
                DispatchQueue.main.async {
                    completion(nil)
                }
                return
            }
            
            // Cache and return
            self?.set(url: url, image: image)
            
            // Remove from failed URLs if it was there
            self?.lock.lock()
            self?.failedURLs.remove(url)
            self?.lock.unlock()
            
            DispatchQueue.main.async {
                completion(image)
            }
        }
        
        if priority {
            task.priority = URLSessionTask.highPriority
        }
        
        task.resume()
    }
    
    func clearCache() {
        cache.removeAllObjects()
        lock.lock()
        failedURLs.removeAll()
        lock.unlock()
    }
    
    func clearFailedURLs() {
        lock.lock()
        failedURLs.removeAll()
        lock.unlock()
    }
    
    func retryFailedURL(_ url: URL, completion: @escaping (UIImage?) -> Void) {
        lock.lock()
        failedURLs.remove(url)
        lock.unlock()
        download(url: url, priority: true, retryCount: 3, completion: completion)
    }
}
