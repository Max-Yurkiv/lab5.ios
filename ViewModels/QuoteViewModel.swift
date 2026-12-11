import Foundation
import Combine

@MainActor
final class QuoteViewModel: ObservableObject {
    @Published var quote: Quote?
    @Published var favorites: [Quote] = []
    private let storage = FavoritesStorage()
    @Published var translatedText: String?    // nil означає «показуємо оригінал»
    @Published var isTranslating = false
    @Published var categories: [String] = []
    @Published var favoriteTranslations: [String: String] = [:]
    @Published var originalIDs: Set<String> = []
    @Published var translatingIDs: Set<String> = []
    @Published var favoritesError: String?
    @Published var selectedCategory = ""
    @Published var isLoading = false
    @Published var errorMessage: String?

    // Перемикач авто-перекладу. При кожній зміні значення зберігається в UserDefaults
    @Published var autoTranslate: Bool {
        didSet { UserDefaults.standard.set(autoTranslate, forKey: Self.autoTranslateKey) }
    }
        var isFavorite: Bool { favorites.contains { $0.id == quote?.id } }

        func toggleFavorite() {
            guard let quote else { return }
            if let i = favorites.firstIndex(where: { $0.id == quote.id }) {
                favorites.remove(at: i)
            } else {
                favorites.append(quote)
            }
            storage.save(favorites)
        }

    func removeFavorites(at offsets: IndexSet) {
        for i in offsets.sorted(by: >) {
            favorites.remove(at: i)
        }
        storage.save(favorites)
    }

    func toggleFavoriteTranslation(_ item: Quote) async {
        favoritesError = nil
        if favoriteTranslations[item.id] != nil {
            if originalIDs.contains(item.id) {
                originalIDs.remove(item.id)
            } else {
                originalIDs.insert(item.id)
            }
            return
        }
        guard !translatingIDs.contains(item.id) else { return }
        translatingIDs.insert(item.id)
        originalIDs.remove(item.id)
        do {
            favoriteTranslations[item.id] = try await service.translate(item.value, to: "uk")
        } catch {
            favoritesError = error.localizedDescription
        }
        translatingIDs.remove(item.id)
    }
    

    private let service: QuoteServiceProtocol
    private let cacheKey = "cachedFact"
    private static let autoTranslateKey = "autoTranslate"

    init(service: QuoteServiceProtocol? = nil) {
        self.service = service ?? QuoteService()
        // Відновлюємо збережений стан перемикача
        self.autoTranslate = UserDefaults.standard.bool(forKey: Self.autoTranslateKey)
        self.favorites = storage.load()
    }

    func start() async {
        await loadCategories()
        await loadQuote()
    }

    func loadCategories() async {
        do {
            let all = try await service.fetchCategories()
            categories = all.filter { $0 != "explicit" }
        } catch { }
    }

    func loadQuote() async {
        isLoading = true
        errorMessage = nil
        translatedText = nil                  // новий факт: спочатку оригінал
        do {
            let fresh = try await service.fetchRandomFact(category: selectedCategory)
            quote = fresh
            if let data = try? JSONEncoder().encode(fresh) {
                UserDefaults.standard.set(data, forKey: cacheKey)
            }
            // Авто-переклад: перекладаємо ще до того, як прибрати індикатор завантаження,
            // щоб англійський текст не мигав на екрані
            if autoTranslate {
                await performTranslation()
            }
        } catch {
            if let data = UserDefaults.standard.data(forKey: cacheKey),
               let cached = try? JSONDecoder().decode(Quote.self, from: data) {
                quote = cached
            }
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func toggleTranslation() async {
        if translatedText != nil {
            translatedText = nil
            return
        }
        await performTranslation()
    }

    func translateCurrentIfNeeded() async {
        guard translatedText == nil, quote != nil else { return }
        await performTranslation()
    }

    private func performTranslation() async {
        guard let text = quote?.value else { return }
        isTranslating = true
        errorMessage = nil
        do {
            translatedText = try await service.translate(text, to: "uk")
        } catch {
            errorMessage = error.localizedDescription
        }
        isTranslating = false
    }
}
