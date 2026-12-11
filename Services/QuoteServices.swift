import Foundation

enum QuoteError: LocalizedError {
    case badURL
    case badStatus(Int)
    case translationLimit

    var errorDescription: String? {
        switch self {
        case .badURL: return "Некоректна адреса запиту."
        case .badStatus(401), .badStatus(403): return "Потрібна авторизація. Перевірте доступ до API."
        case .badStatus(404): return "Категорію не знайдено."
        case .badStatus(429): return "Забагато запитів. Спробуйте пізніше."
        case .badStatus(let code): return "Помилка сервера (код \(code))."
        case .translationLimit: return "Денний ліміт перекладів вичерпано. Спробуйте завтра."
        }
    }
}

protocol QuoteServiceProtocol {
    func fetchRandomFact(category: String?) async throws -> Quote
    func fetchCategories() async throws -> [String]
    func translate(_ text: String, to languageCode: String) async throws -> String
}

final class QuoteService: QuoteServiceProtocol {
    private let baseURL = "https://api.chucknorris.io"
    private let translateURL = "https://api.mymemory.translated.net/get"

    func fetchRandomFact(category: String?) async throws -> Quote {
        var components = URLComponents(string: baseURL + "/jokes/random")
        if let category, !category.isEmpty {
            components?.queryItems = [URLQueryItem(name: "category", value: category)]
        }
        guard let url = components?.url else { throw QuoteError.badURL }
        return try await get(url)
    }

    func fetchCategories() async throws -> [String] {
        guard let url = URL(string: baseURL + "/jokes/categories") else {
            throw QuoteError.badURL
        }
        return try await get(url)
    }

    // GET https://api.mymemory.translated.net/get?q=<текст>&langpair=en|uk
    func translate(_ text: String, to languageCode: String) async throws -> String {
        var components = URLComponents(string: translateURL)
        components?.queryItems = [
            URLQueryItem(name: "q", value: String(text.prefix(500))),   // ліміт API: 500 байт
            URLQueryItem(name: "langpair", value: "en|\(languageCode)")
            // , URLQueryItem(name: "de", value: "your@email.com")      // збільшує денний ліміт
        ]
        guard let url = components?.url else { throw QuoteError.badURL }

        let response: TranslationResponse = try await get(url)
        let result = response.responseData.translatedText

        // Коли ліміт вичерпано, API повертає службове повідомлення замість перекладу
        if result.uppercased().hasPrefix("MYMEMORY WARNING") {
            throw QuoteError.translationLimit
        }
        return result
    }

    private func get<T: Decodable>(_ url: URL) async throws -> T {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "accept")

        let (data, response) = try await URLSession.shared.data(for: request)

        if let http = response as? HTTPURLResponse,
           !(200..<300).contains(http.statusCode) {
            throw QuoteError.badStatus(http.statusCode)
        }
        return try JSONDecoder().decode(T.self, from: data)
        
        
    }
}

final class FavoritesStorage {
    private let url = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("favorites.json")

    func load() -> [Quote] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Quote].self, from: data)) ?? []
    }

    func save(_ items: [Quote]) {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
