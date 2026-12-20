import Foundation

struct Category: Identifiable, Codable {
    let id: Int
    let name: String
    let icon: String?
    
    var iconName: String {
        icon ?? "mappin"
    }
    
    enum CodingKeys: String, CodingKey {
        case id, name, icon
    }
}

struct Place: Identifiable, Codable {
    let id: Int
    let name: String
    let description: String?
    let history: String?
    let latitude: Double?
    let longitude: Double?
    let categoryId: Int?
    let imageUrl: String?
    var photos: [String] = []
    var analyses: [WaterAnalysis] = []
    
    enum CodingKeys: String, CodingKey {
        case id, name, description, history, latitude, longitude
        case categoryId = "category_id"
        case imageUrl = "image_url"
        case photos, analyses
    }
    

    init(id: Int, name: String, description: String? = nil, history: String? = nil, latitude: Double? = nil, longitude: Double? = nil, categoryId: Int? = nil, imageUrl: String? = nil) {
        self.id = id
        self.name = name
        self.description = description
        self.history = history
        self.latitude = latitude
        self.longitude = longitude
        self.categoryId = categoryId
        self.imageUrl = imageUrl
        self.photos = []
        self.analyses = []
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        history = try container.decodeIfPresent(String.self, forKey: .history)
        categoryId = try container.decodeIfPresent(Int.self, forKey: .categoryId)
        imageUrl = try container.decodeIfPresent(String.self, forKey: .imageUrl)
        
        if let latString = try? container.decode(String.self, forKey: .latitude) {
            latitude = Double(latString)
        } else {
            latitude = try container.decodeIfPresent(Double.self, forKey: .latitude)
        }
        
        if let lonString = try? container.decode(String.self, forKey: .longitude) {
            longitude = Double(lonString)
        } else {
            longitude = try container.decodeIfPresent(Double.self, forKey: .longitude)
        }
        
        photos = (try? container.decode([String].self, forKey: .photos)) ?? []
        analyses = (try? container.decode([WaterAnalysis].self, forKey: .analyses)) ?? []
    }
    
    var allPhotos: [String] {
        var result: [String] = []
        if let imageUrl, !imageUrl.isEmpty {
            result.append(imageUrl)
        }
        result.append(contentsOf: photos.filter { !$0.isEmpty })
        return result
    }
    
    var thumbnailUrl: String? {
        allPhotos.first
    }
}

struct WaterAnalysis: Identifiable, Codable {
    let id: Int
    let sourceId: Int
    let date: String?
    let ph: Double?
    let conductivity: Double?
    let notes: String?
    
    enum CodingKeys: String, CodingKey {
        case id
        case sourceId = "source_id"
        case date, ph, conductivity, notes
    }
}

struct PhotoItem: Codable {
    let url: String
}

struct PhotoGroup: Identifiable, Codable {
    let userId: Int
    let nickname: String
    let photos: [PlacePhoto]
    
    var id: Int { userId }
    
    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case nickname, photos
    }
}

struct PlacePhoto: Identifiable, Codable {
    let id: Int
    let url: String
    let createdAt: String?
    
    enum CodingKeys: String, CodingKey {
        case id, url
        case createdAt = "created_at"
    }
}

struct UserGallery: Identifiable, Codable {
    let placeId: Int
    let placeName: String
    let photoCount: Int
    
    var id: Int { placeId }
    
    enum CodingKeys: String, CodingKey {
        case placeId = "place_id"
        case placeName = "place_name"
        case photoCount = "photo_count"
    }
}

struct UserGalleryCategory: Identifiable, Codable {
    let categoryId: Int
    let categoryName: String
    let places: [UserGalleryPlace]
    
    var id: Int { categoryId }
    
    enum CodingKeys: String, CodingKey {
        case categoryId = "category_id"
        case categoryName = "category_name"
        case places
    }
}

struct UserGalleryPlace: Identifiable, Codable {
    let placeId: Int
    let placeName: String
    let photoCount: Int
    
    var id: Int { placeId }
    
    enum CodingKeys: String, CodingKey {
        case placeId = "place_id"
        case placeName = "place_name"
        case photoCount = "photo_count"
    }
}

struct Comment: Identifiable, Codable {
    let id: Int
    let text: String
    let createdAt: String?
    let userId: Int
    let nickname: String?
    
    enum CodingKeys: String, CodingKey {
        case id, text
        case createdAt = "created_at"
        case userId = "user_id"
        case nickname
    }
}

struct RatingInfo: Codable {
    let average: Double
    let count: Int
    let userStars: Int?
    
    enum CodingKeys: String, CodingKey {
        case average, count
        case userStars = "user_stars"
    }
}
