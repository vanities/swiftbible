//
//  ChapterList.swift
//  swiftbible
//

import SwiftUI
import SwiftData

/// A book's chapters, with its "About this book" entry first. It is the whole
/// chapter screen on a phone and the right page of the book picker's spread.
struct ChapterList: View {
    @Environment(AppViewModel.self) private var appViewModel
    @Environment(\.modelContext) private var context
    @AppStorage("summarySource") private var summarySourceRaw: String = defaultSummarySource.rawValue
    @AppStorage("readingTheme") private var readingThemeRaw: String = ReadingTheme.system.rawValue
    @AppStorage("fontName") private var fontName: String = "Helvetica"
    @AppStorage("fontSize") private var fontSize: Int = 20
    @Environment(\.colorScheme) private var colorScheme

    // Store only the book name - actual data derived from current version
    let bookName: String
    /// The spread heads the list with a chapter count, level with the first
    /// header of the book list on the facing page.
    var showsCount = false

    // Chapter numbers the user has read (scrolled to end + ≥30s); read rows recede.
    @State private var readChapters: Set<Int> = []

    // Computed property that always reflects the current version
    private var currentBook: Book {
        BibleService.shared.fetchBook(named: bookName, version: appViewModel.selectedVersion)
            ?? Book(name: bookName, description: "", chapters: [])
    }

    private var summarySource: SummarySource {
        SummarySource(rawValue: summarySourceRaw) ?? defaultSummarySource
    }

    private var readingTheme: ReadingTheme {
        ReadingTheme(rawValue: readingThemeRaw) ?? .system
    }

    // The "About this book" introduction for the current book under the
    // selected source, or nil when summaries are off or no source covers it.
    private var bookIntro: ResolvedBookIntro? {
        SummariesService.shared.bookIntroduction(book: bookName, source: summarySource)
    }

    var body: some View {
        List {
            if showsCount {
                Section(header: Text(countLabel)) { rows }
            } else {
                rows
            }
        }
        .readingThemeScreen(readingTheme, colorScheme: colorScheme)
        .onAppear {
            readChapters = ReadingStatsService.shared.readChapterNumbers(forBook: bookName, in: context)
        }
    }

    @ViewBuilder
    private var rows: some View {
        let book = currentBook
        if let bookIntro {
            NavigationLink(destination: BookIntroView(bookName: book.name, resolved: bookIntro)) {
                aboutThisBookRow
            }
            .readingThemeRow(readingTheme)
            .accessibilityIdentifier("AboutThisBookRow")
        }

        ForEach(book.chapters, id: \.self) { chapter in
            NavigationLink(destination: ChapterDetailView(book: book, chapter: chapter)) {
                NavigationTitle(
                    name: "Chapter \(chapter.number)",
                    description: SummariesService.shared.chapterTitle(
                        book: book.name,
                        chapter: chapter.number,
                        source: summarySource
                    ),
                    tint: readChapters.contains(chapter.number) ? .accentColor : nil
                )
            }
            .readingThemeRow(readingTheme)
        }
    }

    private var countLabel: String {
        let total = currentBook.chapters.count
        let chapters = total == 1 ? "1 chapter" : "\(total) chapters"
        return readChapters.isEmpty ? chapters : "\(chapters) · \(readChapters.count) read"
    }

    // First row of the chapter list: an entry point into the book's
    // "About this book" introduction.
    private var aboutThisBookRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "book.closed")
                .foregroundStyle(Color.accentColor)
                .font(.body)
            VStack(alignment: .leading) {
                Text("About this book")
                    .foregroundStyle(Color.accentColor)
                Text("Author, history & purpose")
                    .font(.footnote)
                    .fontWeight(.light)
            }
        }
        .font(Font.custom(fontName, size: CGFloat(fontSize), relativeTo: .body))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("About this book — author, history and purpose")
    }
}

#Preview {
    ChapterList(bookName: Book.genesis.name)
}
