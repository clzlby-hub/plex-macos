import SwiftUI

@MainActor
struct SearchView: View {
    @State var viewModel: SearchViewModel
    let onSelectMedia: (SearchResultSource) -> Void
    @State private var selectedResult: MergedSearchResult?
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(SettingsManager.self) private var settingsManager
    @AppStorage("search.layoutMode") private var isHorizontalLayout = false

    private var horizontalGridColumns: [GridItem] {
        let cardWidth = LayoutMetrics.cardSize(
            for: .portrait,
            sizeClass: sizeClass,
            posterScale: settingsManager.interface.posterSize.scale,
        ).width
        let spacing = LayoutMetrics.railSpacing(for: .portrait)
        return [GridItem(.adaptive(minimum: cardWidth, maximum: cardWidth), spacing: spacing)]
    }

    init(
        viewModel: SearchViewModel,
        onSelectMedia: @escaping (SearchResultSource) -> Void = { _ in },
    ) {
        _viewModel = State(initialValue: viewModel)
        self.onSelectMedia = onSelectMedia
    }

    var body: some View {
        @Bindable var bindableViewModel = viewModel

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                filterPills()
                resultsContent()
                SearchUnavailableServersNote(names: viewModel.unavailableServerNames)
            }
            .padding(.horizontal, LayoutMetrics.pageMargin)
            .padding(.vertical, 12)
        }
        .navigationTitle("tabs.search")
        .tabRootChrome()
        #if os(iOS)
            .searchable(
                text: $bindableViewModel.query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "search.prompt",
            )
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        #else
            .searchable(text: $bindableViewModel.query, prompt: "search.prompt")
        #endif
            .onChange(of: bindableViewModel.query) { _, _ in
                viewModel.queryDidChange()
            }
            .onSubmit(of: .search) {
                viewModel.submitSearch()
            }
            .sheet(item: $selectedResult) { result in
                SearchServerSelectionView(result: result, onSelect: onSelectMedia)
            }
    }

    @ViewBuilder
    private func resultsContent() -> some View {
        if !viewModel.hasQuery {
            ContentUnavailableView(
                "search.empty.title",
                systemImage: "magnifyingglass",
                description: Text("search.empty.description"),
            )
            .frame(maxWidth: .infinity)
        } else if viewModel.isLoading {
            ProgressView("search.loading")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
        } else if let error = viewModel.errorMessage {
            Label(error, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
        } else if viewModel.filteredItems.isEmpty {
            ContentUnavailableView(
                "search.noResults.title",
                systemImage: "film.stack.fill",
                description: Text("search.noResults.description"),
            )
            .frame(maxWidth: .infinity)
        } else if isHorizontalLayout {
            LazyVGrid(columns: horizontalGridColumns, alignment: .leading, spacing: 24) {
                ForEach(viewModel.filteredItems) { result in
                    railCard(for: result)
                }
            }
        } else {
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(viewModel.filteredItems) { result in
                    card(for: result)
                }
            }
        }
    }

    private func card(for result: MergedSearchResult) -> some View {
        SearchResultCard(result: result) {
            select(result)
        }
    }

    @ViewBuilder
    private func railCard(for result: MergedSearchResult) -> some View {
        if result.media.playableItem?.kind == .episode {
            LandscapeMediaCard(media: result.media, showsLabels: true) {
                select(result)
            }
        } else {
            PortraitMediaCard(media: result.media, showsLabels: true) {
                select(result)
            }
        }
    }

    private func select(_ result: MergedSearchResult) {
        if result.sources.count == 1 {
            onSelectMedia(result.primarySource)
        } else {
            selectedResult = result
        }
    }

    private func filterPills() -> some View {
        HStack(spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: LayoutMetrics.chipSpacing) {
                    ForEach(SearchFilter.allCases) { filter in
                        FilterChip(
                            title: filter.title,
                            systemImage: filter.systemImageName,
                            isSelected: viewModel.activeFilters.contains(filter),
                        ) {
                            viewModel.toggleFilter(filter)
                        }
                    }
                }
                .padding(.horizontal, 2)
            }
            .mouseDragScrolling()

            layoutPicker()
        }
    }

    private func layoutPicker() -> some View {
        HStack(spacing: 4) {
            Button {
                isHorizontalLayout = false
            } label: {
                Image(systemName: "list.bullet")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(!isHorizontalLayout ? .white : .secondary)
                    .frame(width: 30, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(!isHorizontalLayout ? Color.white.opacity(0.18) : Color.clear),
                    )
            }
            .buttonStyle(.plain)

            Button {
                isHorizontalLayout = true
            } label: {
                Image(systemName: "rectangle.split.3x1")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isHorizontalLayout ? .white : .secondary)
                    .frame(width: 30, height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(isHorizontalLayout ? Color.white.opacity(0.18) : Color.clear),
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(3)
        .background(.surfaceSubtle, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
