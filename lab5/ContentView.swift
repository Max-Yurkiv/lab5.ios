import SwiftUI
import Combine
struct ContentView: View {
    @StateObject private var viewModel = QuoteViewModel()
    @StateObject private var settings = AppSettings()

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Text("Факти про Чака")
                    .font(.largeTitle.bold())
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack {
                    Spacer()
                    Text("Авто-переклад").font(.subheadline)
                    Toggle("Авто-переклад", isOn: $viewModel.autoTranslate)
                        .labelsHidden()
                        .tint(.green)
                }

                Picker("Категорія", selection: $viewModel.selectedCategory) {
                    Text("Будь-яка").tag("")
                    ForEach(viewModel.categories, id: \.self) { category in
                        Text(category.capitalized).tag(category)
                    }
                }
                .pickerStyle(.menu)

                Spacer()
                content
                Spacer()

                Button {
                    Task { await viewModel.loadQuote() }
                } label: {
                    Label("Новий факт", systemImage: "arrow.clockwise")
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(.white)      // ← додай
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(viewModel.isLoading)
            }
            .padding()
            .foregroundStyle(settings.textColor.color)
            .background(settings.background.color.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        FavoritesView(viewModel: viewModel, settings: settings)
                    } label: {
                        Image(systemName: "heart.text.square")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView(settings: settings)
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .task { await viewModel.start() }
            .onChange(of: viewModel.selectedCategory) { _, _ in
                Task { await viewModel.loadQuote() }
            }
            .onChange(of: viewModel.autoTranslate) { _, isOn in
                if isOn { Task { await viewModel.translateCurrentIfNeeded() } }
            }
        }
        .tint(settings.textColor.tint)
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            ProgressView("Завантаження…")
        } else if let quote = viewModel.quote {
            VStack(spacing: 16) {
                Image(systemName: "bolt.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.tint)

                Text(viewModel.translatedText ?? quote.value)
                    .font(.system(size: settings.fontSize))
                    .foregroundStyle(settings.textColor.color)
                    .multilineTextAlignment(.center)

                Button {
                    viewModel.toggleFavorite()
                } label: {
                    Image(systemName: viewModel.isFavorite ? "heart.fill" : "heart")
                        .font(.title2)
                        .foregroundStyle(.red)
                }

                if viewModel.autoTranslate {
                    if viewModel.isTranslating { ProgressView() }
                } else {
                    Button {
                        Task { await viewModel.toggleTranslation() }
                    } label: {
                        if viewModel.isTranslating {
                            ProgressView()
                        } else {
                            Label(
                                viewModel.translatedText == nil ? "Перекласти українською" : "Показати оригінал",
                                systemImage: "character.bubble"
                            )
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isTranslating)
                }

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }
            }
        } else if let error = viewModel.errorMessage {
            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle").font(.largeTitle)
                Text(error).multilineTextAlignment(.center)
            }
            .foregroundStyle(.red)
        }
    }
}

enum BackgroundOption: String, CaseIterable, Identifiable {
    case system, cream, mint, sky
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: "Системний"
        case .cream: "Кремовий"
        case .mint: "М'ятний"
        case .sky: "Небесний"
        }
    }
    var color: Color {
        switch self {
        case .system: Color(.systemBackground)
        case .cream: Color(red: 1.0, green: 0.97, blue: 0.88)
        case .mint: Color(red: 0.88, green: 0.97, blue: 0.92)
        case .sky: Color(red: 0.88, green: 0.94, blue: 1.0)
        }
    }
}

enum TextOption: String, CaseIterable, Identifiable {
    case primary, blue, green, brown
    var id: String { rawValue }
    var title: String {
        switch self {
        case .primary: "Звичайний"
        case .blue: "Синій"
        case .green: "Зелений"
        case .brown: "Коричневий"
        }
    }
    var color: Color {
        switch self {
        case .primary: .primary
        case .blue: .blue
        case .green: .green
        case .brown: .brown
        }
    }
    var tint: Color? { self == .primary ? nil : color }
}

@MainActor
final class AppSettings: ObservableObject {
    @Published var fontSize: Double {
        didSet { UserDefaults.standard.set(fontSize, forKey: "fontSize") }
    }
    @Published var background: BackgroundOption {
        didSet { UserDefaults.standard.set(background.rawValue, forKey: "background") }
    }
    @Published var textColor: TextOption {
        didSet { UserDefaults.standard.set(textColor.rawValue, forKey: "textColor") }
    }

    // При старті читаємо збережені значення (або беремо типові)
    init() {
        let d = UserDefaults.standard
        fontSize = d.object(forKey: "fontSize") as? Double ?? 22
        background = BackgroundOption(rawValue: d.string(forKey: "background") ?? "") ?? .system
        textColor = TextOption(rawValue: d.string(forKey: "textColor") ?? "") ?? .primary
    }

    func reset() {
        fontSize = 22
        background = .system
        textColor = .primary
    }
}

struct SettingsView: View {
    @ObservedObject var settings: AppSettings

    var body: some View {
        Form {
            Section("Розмір шрифту: \(Int(settings.fontSize))") {
                Slider(value: $settings.fontSize, in: 16...40, step: 1)
                Text("Приклад тексту")
                    .font(.system(size: settings.fontSize))
                    .foregroundStyle(settings.textColor.color)
            }
            Section("Фон") {
                Picker("Колір фону", selection: $settings.background) {
                    ForEach(BackgroundOption.allCases) { Text($0.title).tag($0) }
                }
            }
            Section("Текст") {
                Picker("Колір тексту", selection: $settings.textColor) {
                    ForEach(TextOption.allCases) { Text($0.title).tag($0) }
                }
            }
            Section {
                Button("Скинути налаштування", role: .destructive) { settings.reset() }
            }
        }
        .scrollContentBackground(.hidden)
        .background(settings.background.color.ignoresSafeArea())
        .foregroundStyle(settings.textColor.color)
        .tint(settings.textColor.tint)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Налаштування")
                    .font(.headline)
                    .foregroundStyle(settings.textColor.color)
            }
        }
    }
}

struct FavoriteRow: View {
    let item: Quote
    @ObservedObject var viewModel: QuoteViewModel
    @ObservedObject var settings: AppSettings

    private var translated: String? { viewModel.favoriteTranslations[item.id] }
    private var showsOriginal: Bool { viewModel.originalIDs.contains(item.id) }
    private var isTranslating: Bool { viewModel.translatingIDs.contains(item.id) }

    private var displayText: String {
        guard let translated else { return item.value }
        if viewModel.autoTranslate || !showsOriginal { return translated }
        return item.value
    }

    private var buttonTitle: String {
        let showsTranslation = translated != nil && !showsOriginal
        return showsTranslation ? "Показати оригінал" : "Перекласти українською"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(displayText)
                .font(.system(size: settings.fontSize))
                .foregroundStyle(settings.textColor.color)

            if isTranslating {
                ProgressView()
            } else if !viewModel.autoTranslate {
                Button {
                    Task { await viewModel.toggleFavoriteTranslation(item) }
                } label: {
                    Label(buttonTitle, systemImage: "character.bubble")
                }
                .buttonStyle(.bordered)
                .font(.footnote)
            }
        }
        .task {
            if viewModel.autoTranslate && translated == nil {
                await viewModel.toggleFavoriteTranslation(item)
            }
        }
    }
}

struct FavoritesView: View {
    @ObservedObject var viewModel: QuoteViewModel
    @ObservedObject var settings: AppSettings

    var body: some View {
        List {
            if let error = viewModel.favoritesError {
                Text(error).font(.footnote).foregroundStyle(.red)
            }
            ForEach(viewModel.favorites) { item in
                FavoriteRow(item: item, viewModel: viewModel, settings: settings)
                    .listRowBackground(Color.clear)
            }
            .onDelete { viewModel.removeFavorites(at: $0) }
        }
        .scrollContentBackground(.hidden)
        .background(settings.background.color.ignoresSafeArea())
        .overlay {
            if viewModel.favorites.isEmpty {
                ContentUnavailableView("Немає обраних", systemImage: "heart")
            }
        }
        .foregroundStyle(settings.textColor.color)
        .tint(settings.textColor.tint)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Обране")
                    .font(.headline)
                    .foregroundStyle(settings.textColor.color)
            }
        }
    }
}

#Preview { ContentView() }
