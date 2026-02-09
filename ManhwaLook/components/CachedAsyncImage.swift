import SwiftUI

struct CachedAsyncImage: View {
    let url: URL?
    let width: CGFloat
    let height: CGFloat
    
    @State private var image: UIImage?
    @State private var isLoading = true
    @State private var loadFailed = false
    @State private var opacity: Double = 0
    @State private var retryCount = 0
    
    var body: some View {
        Group {
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: width, height: height)
                    .clipped()
                    .cornerRadius(6)
                    .opacity(opacity)
                    .onAppear {
                        withAnimation(.easeIn(duration: 0.3)) {
                            opacity = 1
                        }
                    }
            } else if isLoading {
                SkeletonBox(width: width, height: height, cornerRadius: 6)
            } else {
                placeholderView
            }
        }
        .onAppear {
            loadImage()
        }
    }
    
    private var placeholderView: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6)
                .fill(Color.gray.opacity(0.2))
            
            VStack(spacing: 4) {
                Image(systemName: loadFailed ? "exclamationmark.triangle" : "book.closed")
                    .font(.title2)
                    .foregroundColor(.gray)
                
                if loadFailed {
                    Text("Failed")
                        .font(.caption2)
                        .foregroundColor(.gray)
                    
                    Button {
                        retryLoad()
                    } label: {
                        Text("Retry")
                            .font(.caption2)
                            .foregroundColor(.blue)
                    }
                }
            }
        }
        .frame(width: width, height: height)
    }
    
    private func loadImage() {
        guard let url = url else {
            isLoading = false
            return
        }
        
        // Check cache
        if let cached = ImageCache.shared.get(url: url) {
            image = cached
            isLoading = false
            opacity = 1
            return
        }
        
        // Download
        isLoading = true
        loadFailed = false
        
        ImageCache.shared.download(url: url, priority: true, retryCount: 2) { downloadedImage in
            if let downloadedImage = downloadedImage {
                self.image = downloadedImage
            } else {
                self.loadFailed = true
            }
            self.isLoading = false
        }
    }
    
    private func retryLoad() {
        guard let url = url else { return }
        
        retryCount += 1
        isLoading = true
        loadFailed = false
        
        ImageCache.shared.retryFailedURL(url) { downloadedImage in
            if let downloadedImage = downloadedImage {
                self.image = downloadedImage
            } else {
                self.loadFailed = true
            }
            self.isLoading = false
        }
    }
}
