import SwiftUI

struct MangaGridItem: View {
    let title: String
    let coverURL: URL?
    let unreadCount: Int?
    let isInLibrary: Bool
    var readProgress: Double? = nil // 0.0 to 1.0
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ZStack(alignment: .topTrailing) {
                // Cover image with progress bar
                ZStack(alignment: .bottom) {
                    CachedAsyncImage(url: coverURL, width: 120, height: 180)
                    
                    // Progress bar at bottom
                    if let progress = readProgress, progress > 0 {
                        GeometryReader { geo in
                            VStack {
                                Spacer()
                                ZStack(alignment: .leading) {
                                    // Background
                                    Rectangle()
                                        .fill(Color.black.opacity(0.5))
                                        .frame(height: 4)
                                    
                                    // Progress
                                    Rectangle()
                                        .fill(progressColor(progress))
                                        .frame(width: geo.size.width * progress, height: 4)
                                }
                            }
                        }
                        .frame(width: 120, height: 180)
                        .cornerRadius(6)
                        .clipped()
                    }
                }
                
                // Unread badge
                if let count = unreadCount, count > 0 {
                    Text("\(count)")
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
            
            Text(title)
                .font(.caption)
                .fontWeight(.medium)
                .lineLimit(2)
                .frame(width: 120, alignment: .leading)
        }
    }
    
    private func progressColor(_ progress: Double) -> Color {
        if progress >= 1.0 {
            return .green
        } else if progress >= 0.5 {
            return .blue
        } else {
            return .orange
        }
    }
}
