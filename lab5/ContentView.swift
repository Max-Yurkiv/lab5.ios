import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = QuoteViewModel()

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                HStack {                                   // ← вставити сюди
                        Spacer()
                        Text("Авто-переклад")
                            .font(.subheadline)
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
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(viewModel.isLoading)
            }
            .padding()
            .navigationTitle("Факти про Чака")
            
            .task { await viewModel.start() }
            .onChange(of: viewModel.selectedCategory) { _, _ in
                Task { await viewModel.loadQuote() }
            }
            .onChange(of: viewModel.autoTranslate) { _, isOn in
                // Щойно перемикач увімкнули, перекладаємо факт, що вже на екрані
                if isOn {
                    Task { await viewModel.translateCurrentIfNeeded() }
                }
            }
        }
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
                    .font(.title2)
                    .multilineTextAlignment(.center)

                if let category = quote.categories.first {
                    Text(category.capitalized)
                        .font(.caption)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(.thinMaterial, in: Capsule())
                }

                // Авто-режим: кнопки немає, лише індикатор, поки йде переклад.
                // Ручний режим: показуємо кнопку перекладу.
                if viewModel.autoTranslate {
                    if viewModel.isTranslating {
                        ProgressView()
                    }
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
                Image(systemName: "exclamationmark.triangle")
                    .font(.largeTitle)
                Text(error).multilineTextAlignment(.center)
            }
            .foregroundStyle(.red)
        }
    }
}

#Preview { ContentView() }
