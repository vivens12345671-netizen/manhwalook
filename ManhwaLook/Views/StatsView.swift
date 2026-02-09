import SwiftUI

struct StatsView: View {
    @EnvironmentObject var statsStore: StatsStore
    @EnvironmentObject var settings: SettingsStore
    @State private var showResetConfirmation = false
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    overviewSection
                    
                    goalsSection
                    
                    streakSection
                    
                    recentlyReadSection
                    
                    readingHistorySection
                }
                .padding()
            }
            .background(settings.backgroundColor)
            .navigationTitle("Statistics")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button(role: .destructive) {
                            showResetConfirmation = true
                        } label: {
                            Label("Reset Stats", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
            .alert("Reset Statistics", isPresented: $showResetConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Reset", role: .destructive) {
                    statsStore.resetStats()
                    HapticManager.shared.warning()
                }
            } message: {
                Text("This will reset all your reading statistics. This action cannot be undone.")
            }
        }
    }
    
    private var overviewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Overview")
                .font(.headline)
            
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                StatCard(title: "Manga Read", value: "\(statsStore.stats.totalMangaRead)", icon: "book.fill", color: .blue)
                StatCard(title: "Chapters Read", value: "\(statsStore.stats.totalChaptersRead)", icon: "doc.fill", color: .green)
                StatCard(title: "Pages Read", value: "\(statsStore.stats.totalPagesRead)", icon: "photo.fill", color: .orange)
                StatCard(title: "Time Reading", value: statsStore.stats.totalReadingTimeFormatted, icon: "clock.fill", color: .purple)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
    }
    
    private var goalsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Goals")
                .font(.headline)
            
            VStack(spacing: 16) {
                GoalProgressView(
                    title: "Weekly Goal",
                    current: statsStore.stats.chaptersThisWeek,
                    goal: statsStore.stats.weeklyGoal,
                    color: .blue
                )
                
                GoalProgressView(
                    title: "Monthly Goal",
                    current: statsStore.stats.chaptersThisMonth,
                    goal: statsStore.stats.monthlyGoal,
                    color: .green
                )
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
    }
    
    private var streakSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Reading Streak")
                .font(.headline)
            
            HStack(spacing: 20) {
                VStack {
                    Text("\(statsStore.stats.readingStreak)")
                        .font(.system(size: 48, weight: .bold))
                        .foregroundColor(.orange)
                    Text("Current Streak")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                
                VStack {
                    Text("\(statsStore.stats.longestStreak)")
                        .font(.system(size: 48, weight: .bold))
                        .foregroundColor(.blue)
                    Text("Longest Streak")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
    }
    
    private var recentlyReadSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recently Read")
                    .font(.headline)
                
                Spacer()
                
                if !statsStore.recentlyRead.isEmpty {
                    Button {
                        statsStore.clearRecentlyRead()
                        HapticManager.shared.light()
                    } label: {
                        Text("Clear")
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }
            }
            
            if statsStore.recentlyRead.isEmpty {
                Text("No recent reading history")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 20)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(statsStore.recentlyRead.prefix(10)) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                CachedAsyncImage(url: item.coverURL, width: 100, height: 150)
                                
                                Text(item.mangaTitle)
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .lineLimit(1)
                                    .frame(width: 100, alignment: .leading)
                                
                                Text(item.chapterName)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                                    .frame(width: 100, alignment: .leading)
                                
                                Text(item.timeAgo)
                                    .font(.caption2)
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                }
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
    }
    
    private var readingHistorySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Reading History (Last 7 Days)")
                .font(.headline)
            
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(last7Days, id: \.self) { date in
                    let dateString = ReadingStats.dateString(from: date)
                    let count = statsStore.stats.dailyReadingHistory[dateString] ?? 0
                    
                    VStack(spacing: 4) {
                        Text("\(count)")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        
                        RoundedRectangle(cornerRadius: 4)
                            .fill(count > 0 ? Color.blue : Color.gray.opacity(0.3))
                            .frame(height: max(CGFloat(count) * 10, 4))
                        
                        Text(dayAbbreviation(date))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 120)
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
    }
    
    private var last7Days: [Date] {
        let calendar = Calendar.current
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: -$0, to: Date()) }.reversed()
    }
    
    private func dayAbbreviation(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE"
        return formatter.string(from: date)
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(color)
                Spacer()
            }
            
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(color.opacity(0.1))
        .cornerRadius(12)
    }
}

struct GoalProgressView: View {
    let title: String
    let current: Int
    let goal: Int
    let color: Color
    
    var progress: Double {
        guard goal > 0 else { return 0 }
        return min(Double(current) / Double(goal), 1.0)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.subheadline)
                Spacer()
                Text("\(current)/\(goal) chapters")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 8)
                    
                    RoundedRectangle(cornerRadius: 4)
                        .fill(color)
                        .frame(width: geometry.size.width * progress, height: 8)
                }
            }
            .frame(height: 8)
        }
    }
}

#Preview {
    StatsView()
        .environmentObject(StatsStore())
        .environmentObject(SettingsStore())
}
