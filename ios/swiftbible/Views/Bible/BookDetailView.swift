//
//  Bible.swift
//  swiftbible
//
//  Created on 9/1/24.
//

import SwiftUI

struct BookDetailView: View {
    @Environment(AppViewModel.self) private var appViewModel

    // Store only the book name - actual data derived from current version.
    // It changes when a wide window shows the spread and another book is picked there.
    @State private var bookName: String
    @State private var spreadSearchText = ""

    init(book: Book) {
        self.init(bookName: book.name)
    }

    init(bookName: String) {
        _bookName = State(initialValue: bookName)
    }

    // Computed property that always reflects the current version
    private var currentBook: Book {
        BibleService.shared.fetchBook(named: bookName, version: appViewModel.selectedVersion)
            ?? Book(name: bookName, description: "", chapters: [])
    }

    var body: some View {
        BookSpreadSwitch {
            VStack(spacing: 0) {
                ChapterList(bookName: bookName)
            }
        } spread: { room in
            // This screen was pushed while the window was narrow. Now that it is
            // wide it shows the same two pages as the book list under it, so
            // there is nothing to go back to until the window is narrow again.
            BibleSpreadView(room: room, selection: bookName, searchText: $spreadSearchText) { bookName = $0.name }
                .navigationBarBackButtonHidden(true)
        }
        .navigationTitle(currentBook.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            appViewModel.pickedBookName = bookName
            AnalyticsService.shared.capture(.bookOpened, properties: [
                "book": currentBook.name,
                "testament": "\(currentBook.testament ?? .old)",
                "version": appViewModel.selectedVersion.rawValue,
                "chapters": currentBook.chapters.count
            ])
        }
        .onChange(of: bookName) { _, name in
            appViewModel.pickedBookName = name
        }
    }
}

#Preview {
    BookDetailView(book: Book.genesis)
}
