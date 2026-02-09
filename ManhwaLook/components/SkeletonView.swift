import SwiftUI

// MARK: - Shimmer Effect

struct ShimmerEffect: ViewModifier {
    @State private var phase: CGFloat = 0
    
    func body(content: Content) -> some View {
        content
            .overlay(
                GeometryReader { geometry in
                    LinearGradient(
                        gradient: Gradient(colors: [
                            Color.white.opacity(0),
                            Color.white.opacity(0.3),
                            Color.white.opacity(0)
                        ]),
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geometry.size.width * 2)
                    .offset(x: -geometry.size.width + (geometry.size.width * 2 * phase))
                }
            )
            .clipped()
            .onAppear {
                withAnimation(
                    Animation.linear(duration: 1.5)
                        .repeatForever(autoreverses: false)
                ) {
                    phase = 1
                }
            }
    }
}

extension View {
    func shimmer() -> some View {
        modifier(ShimmerEffect())
    }
}

// MARK: - Skeleton Shapes

struct SkeletonBox: View {
    let width: CGFloat?
    let height: CGFloat
    let cornerRadius: CGFloat
    
    @Environment(\.colorScheme) var colorScheme
    
    init(width: CGFloat? = nil, height: CGFloat, cornerRadius: CGFloat = 8) {
        self.width = width
        self.height = height
        self.cornerRadius = cornerRadius
    }
    
    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.1))
            .frame(width: width, height: height)
            .shimmer()
    }
}

struct SkeletonCircle: View {
    let size: CGFloat
    
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        Circle()
            .fill(colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.1))
            .frame(width: size, height: size)
            .shimmer()
    }
}

// MARK: - Skeleton Templates

struct MangaGridSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SkeletonBox(width: 120, height: 180, cornerRadius: 6)
            SkeletonBox(width: 100, height: 12)
            SkeletonBox(width: 70, height: 10)
        }
    }
}

struct MangaRowSkeleton: View {
    var body: some View {
        HStack(spacing: 12) {
            SkeletonBox(width: 60, height: 90, cornerRadius: 6)
            
            VStack(alignment: .leading, spacing: 8) {
                SkeletonBox(width: 180, height: 16)
                SkeletonBox(width: 120, height: 12)
                SkeletonBox(width: 80, height: 10)
            }
            
            Spacer()
        }
        .padding(.vertical, 8)
    }
}

struct ChapterRowSkeleton: View {
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                SkeletonBox(width: 200, height: 14)
                SkeletonBox(width: 120, height: 10)
            }
            
            Spacer()
            
            SkeletonBox(width: 20, height: 20, cornerRadius: 10)
        }
        .padding()
    }
}

struct SourceRowSkeleton: View {
    var body: some View {
        HStack(spacing: 12) {
            SkeletonBox(width: 40, height: 40, cornerRadius: 8)
            
            VStack(alignment: .leading, spacing: 6) {
                SkeletonBox(width: 140, height: 14)
                SkeletonBox(width: 60, height: 10)
            }
            
            Spacer()
            
            SkeletonBox(width: 16, height: 16)
        }
        .padding(.vertical, 8)
    }
}

struct MangaDetailSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack(alignment: .top, spacing: 16) {
                SkeletonBox(width: 130, height: 195, cornerRadius: 8)
                
                VStack(alignment: .leading, spacing: 12) {
                    SkeletonBox(width: 180, height: 20)
                    SkeletonBox(width: 120, height: 14)
                    SkeletonBox(width: 100, height: 14)
                    SkeletonBox(width: 160, height: 12)
                    SkeletonBox(width: 80, height: 12)
                }
                
                Spacer()
            }
            .padding()
            
            // Action buttons
            HStack(spacing: 8) {
                SkeletonBox(height: 50, cornerRadius: 10)
                SkeletonBox(height: 50, cornerRadius: 10)
                SkeletonBox(height: 50, cornerRadius: 10)
            }
            .padding(.horizontal)
            
            // Description
            VStack(alignment: .leading, spacing: 8) {
                SkeletonBox(width: 100, height: 16)
                SkeletonBox(height: 12)
                SkeletonBox(height: 12)
                SkeletonBox(width: 200, height: 12)
            }
            .padding()
            
            // Chapters
            VStack(alignment: .leading, spacing: 0) {
                SkeletonBox(width: 100, height: 16)
                    .padding()
                
                ForEach(0..<5, id: \.self) { _ in
                    ChapterRowSkeleton()
                    Divider()
                }
            }
        }
    }
}

// MARK: - Loading Grid

struct SkeletonGrid: View {
    let columns: [GridItem]
    let count: Int
    
    init(columns: [GridItem] = [GridItem(.adaptive(minimum: 120), spacing: 12)], count: Int = 12) {
        self.columns = columns
        self.count = count
    }
    
    var body: some View {
        LazyVGrid(columns: columns, spacing: 16) {
            ForEach(0..<count, id: \.self) { _ in
                MangaGridSkeleton()
            }
        }
        .padding()
    }
}

struct SkeletonList: View {
    let count: Int
    
    init(count: Int = 8) {
        self.count = count
    }
    
    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { _ in
                MangaRowSkeleton()
                    .padding(.horizontal)
                Divider()
            }
        }
    }
}
