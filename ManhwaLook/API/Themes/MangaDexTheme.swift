import Foundation

// MARK: - MangaDex Theme Implementation
// Uses MangaDex API v5

class MangaDexTheme: HttpSource {
    let baseURL: String
    let name: String
    let id: String
    
    enum ListingType {
        case popular
        case latest
        case recent
    }
    
    init(baseURL: String = "https://api.mangadex.org", name: String = "MangaDex", id: String) {
        self.baseURL = baseURL
        self.name = name
        self.id = id
    }
    
    func getMangaList(filters: [Filter], page: Int) async throws -> [AidokuManga] {
        return try await getMangaList(type: .popular, page: page)
    }
    
    func getMangaList(type: ListingType, page: Int) async throws -> [AidokuManga] {
        var url = baseURL + "/manga"
        var queryItems: [String] = []
        
        queryItems.append("limit=20")
        queryItems.append("offset=\(page * 20)")
        queryItems.append("includes[]=cover_art")
        queryItems.append("includes[]=author")
        queryItems.append("contentRating[]=safe")
        queryItems.append("contentRating[]=suggestive")
        queryItems.append("contentRating[]=erotica")
        queryItems.append("contentRating[]=pornographic")
        
        switch type {
        case .popular:
            queryItems.append("order[followedCount]=desc")
        case .latest:
            queryItems.append("order[updatedAt]=desc")
        case .recent:
            queryItems.append("order[createdAt]=desc")
        }
        
        url += "?" + queryItems.joined(separator: "&")
        
        struct MangaDexResponse: Codable {
            let data: [MangaDexManga]
        }
        
        struct MangaDexManga: Codable {
            let id: String
            let type: String
            let attributes: MangaDexAttributes
            let relationships: [MangaDexRelationship]
        }
        
        struct MangaDexAttributes: Codable {
            let title: [String: String]
            let description: [String: String]?
            let tags: [MangaDexTag]?
            let status: String?
            let year: Int?
        }
        
        struct MangaDexTag: Codable {
            let id: String
            let attributes: MangaDexTagAttributes
        }
        
        struct MangaDexTagAttributes: Codable {
            let name: [String: String]
        }
        
        struct MangaDexRelationship: Codable {
            let id: String
            let type: String
            let attributes: MangaDexRelationshipAttributes?
        }
        
        struct MangaDexRelationshipAttributes: Codable {
            let fileName: String?
            let name: String?
        }
        
        let response: MangaDexResponse = try await getJSON(url: url, type: MangaDexResponse.self)
        
        return response.data.compactMap { mdManga -> AidokuManga? in
            let title = mdManga.attributes.title["en"] ?? mdManga.attributes.title.values.first ?? "Unknown"
            let description = mdManga.attributes.description?["en"] ?? mdManga.attributes.description?.values.first
            
            // Find cover art
            var coverURL: String? = nil
            if let coverRel = mdManga.relationships.first(where: { $0.type == "cover_art" }),
               let fileName = coverRel.attributes?.fileName {
                coverURL = "https://uploads.mangadex.org/covers/\(mdManga.id)/\(fileName).512.jpg"
            }
            
            // Extract tags
            let tags = mdManga.attributes.tags?.compactMap { tag -> String? in
                tag.attributes.name["en"] ?? tag.attributes.name.values.first
            }
            
            // Find author
            let author = mdManga.relationships.first(where: { $0.type == "author" })?.attributes?.name
            
            var status: MangaStatus? = nil
            if let mdStatus = mdManga.attributes.status {
                switch mdStatus {
                case "completed":
                    status = .completed
                case "ongoing":
                    status = .ongoing
                case "hiatus":
                    status = .hiatus
                case "cancelled":
                    status = .cancelled
                default:
                    status = .unknown
                }
            }
            
            return AidokuManga(
                id: mdManga.id,
                title: title,
                author: author,
                artist: nil,
                description: description,
                tags: tags,
                cover: coverURL,
                url: "https://mangadex.org/title/\(mdManga.id)",
                status: status,
                nsfw: nil,
                viewer: nil
            )
        }
    }
    
    func getMangaDetails(mangaId: String) async throws -> AidokuManga {
        let url = baseURL + "/manga/\(mangaId)?includes[]=cover_art&includes[]=author&includes[]=artist"
        
        struct MangaDexMangaResponse: Codable {
            let data: MangaDexMangaData
        }
        
        struct MangaDexMangaData: Codable {
            let id: String
            let attributes: MangaDexAttributes
            let relationships: [MangaDexRelationship]
        }
        
        struct MangaDexAttributes: Codable {
            let title: [String: String]
            let description: [String: String]?
            let tags: [MangaDexTag]?
            let status: String?
        }
        
        struct MangaDexTag: Codable {
            let id: String
            let attributes: MangaDexTagAttributes
        }
        
        struct MangaDexTagAttributes: Codable {
            let name: [String: String]
        }
        
        struct MangaDexRelationship: Codable {
            let id: String
            let type: String
            let attributes: MangaDexRelationshipAttributes?
        }
        
        struct MangaDexRelationshipAttributes: Codable {
            let fileName: String?
            let name: String?
        }
        
        let response: MangaDexMangaResponse = try await getJSON(url: url, type: MangaDexMangaResponse.self)
        let mdManga = response.data
        
        let title = mdManga.attributes.title["en"] ?? mdManga.attributes.title.values.first ?? "Unknown"
        let description = mdManga.attributes.description?["en"] ?? mdManga.attributes.description?.values.first
        
        var coverURL: String? = nil
        if let coverRel = mdManga.relationships.first(where: { $0.type == "cover_art" }),
           let fileName = coverRel.attributes?.fileName {
            coverURL = "https://uploads.mangadex.org/covers/\(mdManga.id)/\(fileName).512.jpg"
        }
        
        let tags = mdManga.attributes.tags?.compactMap { tag -> String? in
            tag.attributes.name["en"] ?? tag.attributes.name.values.first
        }
        
        let author = mdManga.relationships.first(where: { $0.type == "author" })?.attributes?.name
        let artist = mdManga.relationships.first(where: { $0.type == "artist" })?.attributes?.name
        
        var status: MangaStatus? = nil
        if let mdStatus = mdManga.attributes.status {
            switch mdStatus {
            case "completed":
                status = .completed
            case "ongoing":
                status = .ongoing
            case "hiatus":
                status = .hiatus
            case "cancelled":
                status = .cancelled
            default:
                status = .unknown
            }
        }
        
        return AidokuManga(
            id: mangaId,
            title: title,
            author: author,
            artist: artist,
            description: description,
            tags: tags,
            cover: coverURL,
            url: "https://mangadex.org/title/\(mangaId)",
            status: status,
            nsfw: nil,
            viewer: nil
        )
    }
    
    func getChapterList(mangaId: String) async throws -> [AidokuChapter] {
        var url = baseURL + "/manga/\(mangaId)/feed"
        url += "?limit=500&translatedLanguage[]=en&includes[]=scanlation_group&order[chapter]=asc"
        
        struct MangaDexFeedResponse: Codable {
            let data: [MangaDexChapter]
        }
        
        struct MangaDexChapter: Codable {
            let id: String
            let type: String
            let attributes: MangaDexChapterAttributes
            let relationships: [MangaDexRelationship]?
        }
        
        struct MangaDexChapterAttributes: Codable {
            let volume: String?
            let chapter: String?
            let title: String?
            let translatedLanguage: String?
            let publishAt: String?
        }
        
        struct MangaDexRelationship: Codable {
            let id: String
            let type: String
            let attributes: MangaDexRelationshipAttributes?
        }
        
        struct MangaDexRelationshipAttributes: Codable {
            let name: String?
        }
        
        let response: MangaDexFeedResponse = try await getJSON(url: url, type: MangaDexFeedResponse.self)
        
        return response.data.compactMap { mdChapter -> AidokuChapter? in
            let chapterNum = mdChapter.attributes.chapter.flatMap { Float($0) }
            let volumeNum = mdChapter.attributes.volume.flatMap { Float($0) }
            
            var dateUpload: TimeInterval? = nil
            if let publishAt = mdChapter.attributes.publishAt {
                let formatter = ISO8601DateFormatter()
                if let date = formatter.date(from: publishAt) {
                    dateUpload = date.timeIntervalSince1970
                }
            }
            
            let scanlator = mdChapter.relationships?.first(where: { $0.type == "scanlation_group" })?.attributes?.name
            
            return AidokuChapter(
                id: mdChapter.id,
                title: mdChapter.attributes.title,
                scanlator: scanlator,
                lang: mdChapter.attributes.translatedLanguage,
                chapter: chapterNum,
                volume: volumeNum,
                dateUpload: dateUpload,
                url: "https://mangadex.org/chapter/\(mdChapter.id)"
            )
        }
    }
    
    func getPageList(mangaId: String, chapterId: String) async throws -> [AidokuPage] {
        let url = baseURL + "/at-home/server/\(chapterId)"
        
        struct MangaDexAtHomeResponse: Codable {
            let baseUrl: String
            let chapter: MangaDexAtHomeChapter
        }
        
        struct MangaDexAtHomeChapter: Codable {
            let hash: String
            let data: [String]
            let dataSaver: [String]
        }
        
        let response: MangaDexAtHomeResponse = try await getJSON(url: url, type: MangaDexAtHomeResponse.self)
        
        return response.chapter.data.enumerated().map { index, fileName in
            let pageURL = "\(response.baseUrl)/data/\(response.chapter.hash)/\(fileName)"
            return AidokuPage(index: index, url: pageURL, base64: nil, text: nil)
        }
    }
    
    func searchManga(query: String, page: Int) async throws -> [AidokuManga] {
        var url = baseURL + "/manga"
        var queryItems: [String] = []
        
        queryItems.append("limit=20")
        queryItems.append("offset=\(page * 20)")
        queryItems.append("includes[]=cover_art")
        queryItems.append("includes[]=author")
        queryItems.append("title=\(query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query)")
        
        url += "?" + queryItems.joined(separator: "&")
        
        struct MangaDexResponse: Codable {
            let data: [MangaDexManga]
        }
        
        struct MangaDexManga: Codable {
            let id: String
            let attributes: MangaDexAttributes
            let relationships: [MangaDexRelationship]
        }
        
        struct MangaDexAttributes: Codable {
            let title: [String: String]
            let description: [String: String]?
            let tags: [MangaDexTag]?
            let status: String?
        }
        
        struct MangaDexTag: Codable {
            let id: String
            let attributes: MangaDexTagAttributes
        }
        
        struct MangaDexTagAttributes: Codable {
            let name: [String: String]
        }
        
        struct MangaDexRelationship: Codable {
            let id: String
            let type: String
            let attributes: MangaDexRelationshipAttributes?
        }
        
        struct MangaDexRelationshipAttributes: Codable {
            let fileName: String?
            let name: String?
        }
        
        let response: MangaDexResponse = try await getJSON(url: url, type: MangaDexResponse.self)
        
        return response.data.compactMap { mdManga -> AidokuManga? in
            let title = mdManga.attributes.title["en"] ?? mdManga.attributes.title.values.first ?? "Unknown"
            let description = mdManga.attributes.description?["en"] ?? mdManga.attributes.description?.values.first
            
            var coverURL: String? = nil
            if let coverRel = mdManga.relationships.first(where: { $0.type == "cover_art" }),
               let fileName = coverRel.attributes?.fileName {
                coverURL = "https://uploads.mangadex.org/covers/\(mdManga.id)/\(fileName).512.jpg"
            }
            
            let tags = mdManga.attributes.tags?.compactMap { tag -> String? in
                tag.attributes.name["en"] ?? tag.attributes.name.values.first
            }
            
            let author = mdManga.relationships.first(where: { $0.type == "author" })?.attributes?.name
            
            var status: MangaStatus? = nil
            if let mdStatus = mdManga.attributes.status {
                switch mdStatus {
                case "completed":
                    status = .completed
                case "ongoing":
                    status = .ongoing
                case "hiatus":
                    status = .hiatus
                case "cancelled":
                    status = .cancelled
                default:
                    status = .unknown
                }
            }
            
            return AidokuManga(
                id: mdManga.id,
                title: title,
                author: author,
                artist: nil,
                description: description,
                tags: tags,
                cover: coverURL,
                url: "https://mangadex.org/title/\(mdManga.id)",
                status: status,
                nsfw: nil,
                viewer: nil
            )
        }
    }
}

// Backward compatibility alias
typealias MangaDexSource = MangaDexTheme

// Extension for singleton access (for backward compatibility)
extension MangaDexTheme {
    static var shared: MangaDexTheme {
        return MangaDexTheme(baseURL: "https://api.mangadex.org", name: "MangaDex", id: "multi.mangadex")
    }
}
