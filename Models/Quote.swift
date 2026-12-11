import Foundation

// Один факт про Чака Норріса.
// Приклад JSON: { "id": "...", "value": "Chuck Norris finished World of Warcraft.",
//                 "categories": ["dev"], "icon_url": "...", "url": "..." }
struct Quote: Codable, Identifiable {
    let id: String
    let value: String
    let categories: [String]
    let iconURL: String?
    let url: String?

    // Ключ у JSON називається icon_url, а в Swift ми хочемо iconURL
    enum CodingKeys: String, CodingKey {
        case id, value, categories, url
        case iconURL = "icon_url"
    }
}


// Відповідь MyMemory: { "responseData": { "translatedText": "..." }, ... }
struct TranslationResponse: Decodable {
    let responseData: ResponseData

    struct ResponseData: Decodable {
        let translatedText: String
    }
}
