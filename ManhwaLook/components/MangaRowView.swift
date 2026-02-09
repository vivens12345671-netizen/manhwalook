import SwiftUI

struct MangaRowView: View {
    let title: String
    let genre: String?
    let coverURL: URL?
    let chapterCount: Int?
    var readProgress: Double? = nil
    
    var body: some View {
        HStack(spacing: 12) {
            // Cover with progress
            ZStack(alignment: .bottom) {
                CachedAsyncImage(url: coverURL, width: 60, height: 90)
                
                if let progress = readProgress, progress > 0 {
                    GeometryReader { geo in
                        VStack {
                            Spacer()
                            ZStack(alignment: .leading) {
                                Rectangle()
                                    .fill(Color.black.opacity(0.5))
                                    .frame(height: 3)
                                
                                Rectangle()
                                    .fill(progressColor(progress))
                                    .frame(width: geo.size.width * progress, height: 3)
                            }
                        }
                    }
                    .frame(width: 60, height: 90)
                    .cornerRadius(6)
                    .clipped()
                }
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .lineLimit(2)
                
                if let genre = genre, !genre.isEmpty {
                    Text(genre)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                
                if let count = chapterCount, count > 0 {
                    Text("\(count) chapters")
                        .font(.caption)
                        .foregroundColor(.blue)
                }
                
                // Progress text
                if let progress = readProgress, progress > 0 {
                    Text(progressText(progress))
                        .font(.caption2)
                        .foregroundColor(progressColor(progress))
                }
            }
            
            Spacer()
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
    
    private func progressText(_ progress: Double) -> String {
        if progress >= 1.0 {
            return "Completed"
        } else {
            return "\(Int(progress * 100))% read"
        }
    }
}
