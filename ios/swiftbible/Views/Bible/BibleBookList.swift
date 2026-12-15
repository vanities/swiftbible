//
//  BibleBookList.swift
//  swiftbible
//

import SwiftUI

/// Every book the reader can open, by collection. On a phone a row pushes the
/// book's chapters. In the book picker's spread a row picks the book whose
/// chapters the facing page shows.
struct BibleBookList: View {
    @Environment(AppViewModel.self) private var appViewModel

    let searchText: String
    /// nil: a row pushes the chapter screen. Otherwise rows pick a book for
    /// the spread's facing page, and this names the one picked now.
    var pickedBookName: String?
    /// Runs when a tap picks a book in the spread.
    var onPick: (Book) -> Void = { _ in }

    /// All text collections rendered by this view, loaded on appear.
    private struct Collections {
        var oldTestament: [Book] = []
        var newTestament: [Book] = []
        var apocrypha: [Book] = []
        var enoch: [Book] = []
        var jubilees: [Book] = []
        var testaments: [Book] = []
        var secondEnoch: [Book] = []
        var didache: [Book] = []
        var firstClement: [Book] = []
    }

    @State private var bibleData = Collections()
    @AppStorage("showApocrypha") var showApocrypha = false
    @AppStorage("showJewishPseudepigraphaEnoch") var showJewishPseudepigraphaEnoch = false
    @AppStorage("showJubilees") var showJubilees = false
    @AppStorage("showTestaments") var showTestaments = false
    @AppStorage("showSecondEnoch") var showSecondEnoch = false
    @AppStorage("showDidache") var showDidache = false
    @AppStorage("showFirstClement") var showFirstClement = false
    @AppStorage("showThematicGrouping") var showThematicGrouping = false
    @AppStorage("readingTheme") private var readingThemeRaw: String = ReadingTheme.system.rawValue

    private var readingTheme: ReadingTheme {
        ReadingTheme(rawValue: readingThemeRaw) ?? .system
    }

    private func filtered(_ books: [Book]) -> [Book] {
        if searchText.isEmpty { return books }
        return books.filter { $0.name.lowercased().contains(searchText.lowercased()) }
    }

    var body: some View {
        ScrollViewReader { proxy in
            list.onAppear {
                loadEverything()
                // The picked book may sit far down the list on a fresh launch.
                if let picked = pickedBookName, !picked.isEmpty {
                    DispatchQueue.main.async { proxy.scrollTo(picked, anchor: .center) }
                }
            }
        }
        .onChange(of: showApocrypha) { _, isOn in
            reload(\.apocrypha, when: isOn, from: BibleService.shared.fetchApocryphaData)
        }
        .onChange(of: showJewishPseudepigraphaEnoch) { _, isOn in
            reload(\.enoch, when: isOn, from: BibleService.shared.fetchEnochData)
        }
        .onChange(of: showJubilees) { _, isOn in
            reload(\.jubilees, when: isOn, from: BibleService.shared.fetchJubileesData)
        }
        .onChange(of: showTestaments) { _, isOn in
            reload(\.testaments, when: isOn, from: BibleService.shared.fetchTestamentsData)
        }
        .onChange(of: showSecondEnoch) { _, isOn in
            reload(\.secondEnoch, when: isOn, from: BibleService.shared.fetchSecondEnochData)
        }
        .onChange(of: showDidache) { _, isOn in
            reload(\.didache, when: isOn, from: BibleService.shared.fetchDidacheData)
        }
        .onChange(of: showFirstClement) { _, isOn in
            reload(\.firstClement, when: isOn, from: BibleService.shared.fetchFirstClementData)
        }
        .onChange(of: appViewModel.selectedVersion) { _, _ in
            fetchBibleData()
        }
    }

    private var list: some View {
        List {
            Section(header: Text("Old Testament")) {
                oldTestamentRows(filtered(bibleData.oldTestament))
            }
            Section(header: Text("New Testament")) {
                newTestamentRows(filtered(bibleData.newTestament))
            }
            if showApocrypha && !filtered(bibleData.apocrypha).isEmpty {
                Section(header: Text("Apocrypha")) {
                    apocryphaRows(filtered(bibleData.apocrypha))
                }
            }
            collection("Jewish Pseudepigrapha (Book of Enoch)",
                       shown: showJewishPseudepigraphaEnoch, books: bibleData.enoch)
            collection("Book of Jubilees", shown: showJubilees, books: bibleData.jubilees)
            collection("Testaments of the Twelve Patriarchs", shown: showTestaments, books: bibleData.testaments)
            collection("2 Enoch (Secrets of Enoch)", shown: showSecondEnoch, books: bibleData.secondEnoch)
            collection("Early Christian Writings (Didache)", shown: showDidache, books: bibleData.didache)
            collection("Early Christian Writings (1 Clement)", shown: showFirstClement, books: bibleData.firstClement)
        }
        .listStyle(InsetGroupedListStyle())
        .scrollContentBackground(readingTheme.isCustom ? .hidden : .automatic)
    }

    // MARK: - Sections

    @ViewBuilder
    private func oldTestamentRows(_ books: [Book]) -> some View {
        if showThematicGrouping {
            groupSection("Torah (Instruction)",
                         books: ["Genesis", "Exodus", "Leviticus", "Numbers", "Deuteronomy"], within: books)
            groupSection("Nevi'im (Prophets) — Former",
                         books: ["Joshua", "Judges", "1 Samuel", "2 Samuel", "1 Kings", "2 Kings"], within: books)
            groupSection("Nevi'im (Prophets) — Latter", books: ["Isaiah", "Jeremiah", "Ezekiel"], within: books)
            groupSection("Nevi'im (Prophets) — Minor",
                         books: ["Hosea", "Joel", "Amos", "Obadiah", "Jonah", "Micah", "Nahum", "Habakkuk",
                                 "Zephaniah", "Haggai", "Zechariah", "Malachi"],
                         within: books)
            groupSection("Ketuvim (Writings) — Poetic", books: ["Psalms", "Proverbs", "Job"], within: books)
            groupSection("Ketuvim (Writings) — Five Megillot",
                         books: ["Song of Solomon", "Ruth", "Lamentations", "Ecclesiastes", "Esther"], within: books)
            groupSection("Ketuvim (Writings) — Historical",
                         books: ["Daniel", "Ezra", "Nehemiah", "1 Chronicles", "2 Chronicles"], within: books)
        } else {
            flatBookList(books, canonicalOrder: Testament.oldNames)
        }
    }

    @ViewBuilder
    private func newTestamentRows(_ books: [Book]) -> some View {
        if showThematicGrouping {
            groupSection("Gospels", books: ["Matthew", "Mark", "Luke", "John"], within: books)
            groupSection("History", books: ["Acts"], within: books)
            groupSection("Pauline Epistles",
                         books: ["Romans", "1 Corinthians", "2 Corinthians", "Galatians", "Ephesians",
                                 "Philippians", "Colossians", "1 Thessalonians", "2 Thessalonians",
                                 "1 Timothy", "2 Timothy", "Titus", "Philemon"],
                         within: books)
            groupSection("General Epistles",
                         books: ["Hebrews", "James", "1 Peter", "2 Peter", "1 John", "2 John", "3 John", "Jude"],
                         within: books)
            groupSection("Apocalypse", books: ["Revelation"], within: books)
        } else {
            flatBookList(books, canonicalOrder: Testament.newNames)
        }
    }

    @ViewBuilder
    private func apocryphaRows(_ books: [Book]) -> some View {
        if showThematicGrouping {
            groupSection("Deuterocanonical",
                         books: ["Tobit", "Judith", "Additions to Esther", "1 Maccabees", "2 Maccabees",
                                 "Wisdom of Solomon", "Ecclesiasticus", "Baruch", "Letter of Jeremiah",
                                 "Prayer of Azariah", "Susanna", "Bel and the Dragon"],
                         within: books)
            groupSection("Orthodox only",
                         books: ["1 Esdras", "2 Esdras", "Prayer of Manasseh", "Psalm 151",
                                 "3 Maccabees", "4 Maccabees"],
                         within: books)
        } else {
            flatBookList(books, canonicalOrder: Testament.apocryphaNames)
        }
    }

    /// One of the optional collections: its own section, in file order, when
    /// its setting is on and the search leaves something in it.
    @ViewBuilder
    private func collection(_ title: String, shown: Bool, books: [Book]) -> some View {
        let books = filtered(books)
        if shown && !books.isEmpty {
            Section(header: Text(title)) {
                ForEach(books, id: \.name) { bookRow($0) }
            }
        }
    }

    // MARK: - Rows

    private func booksInOrder(names: [String], available: [Book]) -> [Book] {
        names.compactMap { name in available.first { $0.name == name } }
    }

    @ViewBuilder
    private func groupSection(_ title: String, books names: [String], within available: [Book]) -> some View {
        let items = booksInOrder(names: names, available: available)
        if !items.isEmpty {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ForEach(items, id: \.name) { bookRow($0) }
        }
    }

    @ViewBuilder
    private func flatBookList(_ books: [Book], canonicalOrder: [String]) -> some View {
        ForEach(booksInOrder(names: canonicalOrder, available: books), id: \.name) { bookRow($0) }
    }

    @ViewBuilder
    private func bookRow(_ book: Book) -> some View {
        if let pickedBookName {
            let isPicked = pickedBookName == book.name
            Button {
                onPick(book)
            } label: {
                NavigationTitle(name: book.name, description: book.description,
                                tint: isPicked ? .accentColor : nil)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isPicked ? .isSelected : [])
            .readingThemeRow(readingTheme, picked: isPicked)
        } else {
            NavigationLink(destination: BookDetailView(book: book)) {
                NavigationTitle(name: book.name, description: book.description)
            }
            .readingThemeRow(readingTheme)
        }
    }

    // MARK: - Loading

    private func loadEverything() {
        fetchBibleData()
        bibleData.apocrypha = fetched(BibleService.shared.fetchApocryphaData())
        bibleData.enoch = fetched(BibleService.shared.fetchEnochData())
        bibleData.jubilees = fetched(BibleService.shared.fetchJubileesData())
        bibleData.testaments = fetched(BibleService.shared.fetchTestamentsData())
        bibleData.secondEnoch = fetched(BibleService.shared.fetchSecondEnochData())
        bibleData.didache = fetched(BibleService.shared.fetchDidacheData())
        bibleData.firstClement = fetched(BibleService.shared.fetchFirstClementData())
    }

    private func fetchBibleData() {
        let fetchedData = BibleService.shared.fetchBibleData(version: appViewModel.selectedVersion)
        bibleData.oldTestament = fetchedData.oldTestament
        bibleData.newTestament = fetchedData.newTestament
        appViewModel.allBibleData = bibleData.oldTestament + bibleData.newTestament
    }

    /// Loads a collection whose setting was just turned on, if it is not loaded yet.
    private func reload(_ collection: WritableKeyPath<Collections, [Book]>, when isOn: Bool, from fetch: () -> [Book]) {
        if isOn && bibleData[keyPath: collection].isEmpty {
            bibleData[keyPath: collection] = fetched(fetch())
        }
    }

    /// Records a freshly loaded collection in the app-wide book list and hands it back.
    private func fetched(_ books: [Book]) -> [Book] {
        appendToAllBibleData(books)
        return books
    }

    private func appendToAllBibleData(_ books: [Book]) {
        if let allBibleData = appViewModel.allBibleData {
            if allBibleData.isEmpty {
                appViewModel.allBibleData = books
            } else {
                appViewModel.allBibleData?.append(contentsOf: books)
            }
        } else {
            appViewModel.allBibleData = books
        }
    }
}
