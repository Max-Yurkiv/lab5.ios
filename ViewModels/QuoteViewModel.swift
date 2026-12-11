import Foundation
import Combine

@MainActor
final class QuoteViewModel: ObservableObject {
    @Published var quote: Quote?
    @Published var translatedText: String?    // nil означає «показуємо оригінал»
    @Published var isTranslating = false
    @Published var categories: [String] = []
    @Published var selectedCategory = ""
    @Published var isLoading = false
    @Published var errorMessage: String?

    // Перемикач авто-перекладу. При кожній зміні значення зберігається в UserDefaults
    @Published var autoTranslate: Bool {
        didSet { UserDefaults.standard.set(autoTranslate, forKey: Self.autoTranslateKey) }
    }

    private let service: QuoteServiceProtocol
    private let cacheKey = "cachedFact"
    private static let autoTranslateKey = "autoTranslate"

    init(service: QuoteServiceProtocol? = nil) {
        self.service = service ?? QuoteService()
        // Відновлюємо збережений стан перемикача
        self.autoTranslate = UserDefaults.standard.bool(forKey: Self.autoTranslateKey)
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
