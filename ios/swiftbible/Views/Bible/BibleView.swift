//
//  ContentView.swift
//  swiftbible
//
//  Created on 9/1/24.
//

import SwiftUI

struct BibleView: View {
    @Environment(AppViewModel.self) private var appViewModel
    @Environment(UserViewModel.self) private var userViewModel

    @State private var searchText = ""
    @AppStorage("readingTheme") private var readingThemeRaw: String = ReadingTheme.system.rawValue
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// Whether this screen is the one on top of the stack right now.
    @State private var isOnScreen = false
    /// A book was picked in the spread since this screen last showed the plain list.
    @State private var pickedInSpread = false
    /// The chapter screen to show once a window with a picked book turns narrow.
    @State private var collapsedBookName: String?

    private var readingTheme: ReadingTheme {
        ReadingTheme(rawValue: readingThemeRaw) ?? .system
    }

    var body: some View {
        @Bindable var appViewModel = appViewModel

        NavigationStack {
            BookSpreadSwitch {
                VStack {
                    // Search Bar
                    SearchBar(text: $searchText)
                        .padding(.horizontal)

                    // Bible Books List
                    BibleBookList(searchText: searchText)
                }
                // Not on the whole screen: an identifier out there would replace
                // the ones the spread's two pages carry.
                .accessibilityIdentifier("BibleView")
            } spread: { room in
                BibleSpreadView(room: room, selection: appViewModel.pickedBookName, searchText: $searchText) { book in
                    appViewModel.pickedBookName = book.name
                    pickedInSpread = true
                }
            }
            .background((readingTheme.isCustom ? readingTheme.backgroundColor(for: colorScheme) : Color.clear).ignoresSafeArea())
            .onAppear {
                isOnScreen = true
                if horizontalSizeClass != .regular { pickedInSpread = false }
            }
            .onDisappear { isOnScreen = false }
            .onChange(of: horizontalSizeClass) { old, new in
                showPickedBookAfterCollapse(from: old, to: new)
            }
            .navigationTitle("Bible (\(appViewModel.selectedVersion.shortName))")
            .readingThemeNavBar(readingTheme, colorScheme: colorScheme)
            .navigationDestination(isPresented: $appViewModel.showSelectedVerse) {
                if let book = appViewModel.selectedVerse?.book,
                   let chapter = appViewModel.selectedVerse?.chapter {
                    ChapterDetailView(
                        book: book,
                        chapter: chapter
                    )
                }
            }
            .navigationDestination(item: $collapsedBookName) { name in
                BookDetailView(bookName: name)
            }
        }
    }

    /// Closing an iPhone Duo, or shrinking an iPad window, turns the spread
    /// back into the plain book list. If a book was picked there, carry on at
    /// its chapters, the way a phone would be after tapping it.
    private func showPickedBookAfterCollapse(from old: UserInterfaceSizeClass?, to new: UserInterfaceSizeClass?) {
        let picked = appViewModel.pickedBookName
        guard old == .regular, new == .compact, isOnScreen, pickedInSpread, !picked.isEmpty else { return }
        pickedInSpread = false
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { collapsedBookName = picked }
    }
}

#if DEBUG
struct BibleView_Previews: PreviewProvider {
    static var previews: some View {
        BibleView()
            .environment(UserViewModel())
            .environment(AppViewModel())
    }
}
#endif
