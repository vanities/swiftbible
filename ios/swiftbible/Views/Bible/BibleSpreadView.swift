//
//  BibleSpreadView.swift
//  swiftbible
//

import SwiftUI

/// The book picker as two facing pages: every book on the left, the picked
/// book's chapters on the right. Tapping a chapter opens the reader over both.
struct BibleSpreadView: View {
    @Environment(AppViewModel.self) private var appViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.tabBarPlacement) private var tabBarPlacement
    @AppStorage("readingTheme") private var readingThemeRaw: String = ReadingTheme.system.rawValue

    /// What the window measured: its width, the insets beside it and whether it is bent.
    let room: BookSpread.Room
    /// Name of the book on the right page. Empty, or a book this translation
    /// lacks, shows the first book instead.
    ///
    /// A plain value beside `onPick`, not a binding. A binding into the shared
    /// model counts as changed on every environment update, so both pages
    /// would rebuild each time, and with them the reader pushed from the right page.
    let selection: String
    @Binding var searchText: String
    @FocusState private var isSearching: Bool
    /// Runs when a tap picks a book. The owner keeps the pick.
    var onPick: (Book) -> Void

    private var readingTheme: ReadingTheme {
        ReadingTheme(rawValue: readingThemeRaw) ?? .system
    }

    private var book: Book? {
        let version = appViewModel.selectedVersion
        let name = BookSpread.resolvedSelection(
            selection,
            exists: { BibleService.shared.fetchBook(named: $0, version: version) != nil },
            first: firstBookName(in: version)
        )
        return name.flatMap { BibleService.shared.fetchBook(named: $0, version: version) }
    }

    var body: some View {
        pages
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background((readingTheme.isCustom ? readingTheme.backgroundColor(for: colorScheme)
                                               : Color(.systemBackground)).ignoresSafeArea())
            // Each page carries its own title; the bar's one title would repeat the left one.
            .toolbar(keepsNavigationBar ? .visible : .hidden, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
    }

    /// An iPad's top tab bar sits in the navigation bar's row. With the bar
    /// hidden there, coming back from a chapter leaves both pages up under the
    /// tabs. The row is taken either way, so keeping the bar costs no room.
    private var keepsNavigationBar: Bool {
        tabBarPlacement == .topBar
    }

    // MARK: - Pages

    @ViewBuilder
    private var pages: some View {
        #if IPHONE_DUO_LAYOUTS
            if #available(iOS 27.1, *), room.bent {
                // Bent like a book: each page keeps to its own side of the hinge.
                ArrangementView {
                    bookPage
                } secondary: {
                    chapterPage
                }
                .arrangementViewStyle(.split)
                .splitArrangementLayoutRatio(0.5)
            } else {
                flatPages
            }
        #else
            flatPages
        #endif
    }

    private var flatPages: some View {
        HStack(spacing: 0) {
            bookPage
                .frame(width: room.leftPageWidth)
            Rectangle()
                .fill(.primary.opacity(0.12))
                .frame(width: 1)
                .ignoresSafeArea(.container, edges: .vertical)
                .accessibilityHidden(true)
            chapterPage
        }
    }

    private var bookPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            pageTitle("Bible (\(appViewModel.selectedVersion.shortName))")
                .accessibilityAddTraits(.isHeader)
            SearchBar(text: $searchText)
                .focused($isSearching)
                .padding(.horizontal)
                .padding(.bottom, 8)
            // The list marks the book the right page really shows, which is
            // the first book until something is picked.
            BibleBookList(searchText: searchText, pickedBookName: book?.name ?? "", onPick: picked)
                .contentMargins(.leading, windowSideMargin(room.leadingInset), for: .scrollContent)
                .contentMargins(.trailing, Self.seamSideMargin, for: .scrollContent)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("BookPickerBooks")
    }

    @ViewBuilder
    private var chapterPage: some View {
        if let book {
            VStack(alignment: .leading, spacing: 0) {
                pageTitle(book.name)
                    // One label for the title and the line under it. It also keeps
                    // "Genesis" unique on screen for the row a UI test taps.
                    .accessibilityLabel("\(book.name), \(book.description)")
                    .accessibilityAddTraits(.isHeader)
                // At an accessibility text size these two lines would take a
                // third of the page and push the first chapter off it. The
                // picked row on the facing page shows the same words.
                if !dynamicTypeSize.isAccessibilitySize {
                    Text(book.description)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                        .accessibilityHidden(true)
                }
                ChapterList(bookName: book.name, showsCount: true)
                    // Another book starts at its first chapter, not where the last one was scrolled to.
                    .id(book.name)
                    .contentMargins(.leading, Self.seamSideMargin, for: .scrollContent)
                    .contentMargins(.trailing, windowSideMargin(room.trailingInset), for: .scrollContent)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("BookPickerChapters")
        } else {
            ContentUnavailableView("No books to show", systemImage: "book.closed")
        }
    }

    private func pageTitle(_ title: String) -> some View {
        Text(title)
            .font(.largeTitle.bold())
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)
            .padding(.top, 22)
            .padding(.bottom, 10)
    }

    /// A list takes its side margins from the window, which gives a page none
    /// on the side that faces the seam. Each page sets its own instead.
    private static let seamSideMargin: CGFloat = 16

    /// Content margins are measured from the display's edge, so the side with
    /// an iPhone Duo's vertical bar has to leave the bar's width itself. The
    /// rows then end where every other list in the app ends.
    private func windowSideMargin(_ safeAreaInset: CGFloat) -> CGFloat {
        max(Self.seamSideMargin, safeAreaInset)
    }

    // MARK: - Picking

    private func firstBookName(in version: Version) -> String? {
        let bible = BibleService.shared.fetchBibleData(version: version)
        let available = Set((bible.oldTestament + bible.newTestament).map(\.name))
        return (Testament.oldNames + Testament.newNames).first(where: available.contains)
    }

    private func picked(_ book: Book) {
        // A phone pushes the chapters, which puts the keyboard away. Here they
        // are already showing, half of them under it.
        isSearching = false
        // The same event the chapter screen sends when a phone pushes it.
        AnalyticsService.shared.capture(.bookOpened, properties: [
            "book": book.name,
            "testament": "\(book.testament ?? .old)",
            "version": appViewModel.selectedVersion.rawValue,
            "chapters": book.chapters.count
        ])
        onPick(book)
    }
}
