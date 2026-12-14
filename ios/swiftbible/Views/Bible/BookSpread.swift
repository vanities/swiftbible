//
//  BookSpread.swift
//  swiftbible
//

import SwiftUI

/// Two facing pages: when a window has room for them, and where the seam goes.
/// The reader and the book picker share this, so both change at the same size.
enum BookSpread {
    /// Where `AppViewModel.pickedBookName` is saved between launches.
    static let selectionKey = "bookPickerSelectedBook"

    /// `largeText` is an accessibility text size. One wide page serves it better
    /// than two narrow ones, unless the display is `bent` like a book: then a
    /// single page would run its text through the hinge.
    static func fits(
        _ size: CGSize,
        horizontalSizeClass: UserInterfaceSizeClass?,
        largeText: Bool = false,
        bent: Bool = false
    ) -> Bool {
        guard horizontalSizeClass == .regular, size.width >= 580, size.height >= 350 else { return false }
        return !largeText || bent
    }

    /// Whether a hinge divides this window right now.
    static func isBent(_ geometry: GeometryProxy) -> Bool {
        #if IPHONE_DUO_LAYOUTS
            if #available(iOS 27.1, *) {
                return !geometry.reservedRegions(kind: .division).isEmpty
            }
        #endif
        return false
    }

    /// Puts the seam on the middle of the window, which is the hinge on an
    /// iPhone Duo, rather than on the middle of what the vertical bar leaves.
    static func leftPageWidth(contentWidth: CGFloat, safeArea: EdgeInsets) -> CGFloat {
        let seam = (contentWidth + safeArea.trailing - safeArea.leading - 1) / 2
        // A window with one very wide inset still gets two usable pages.
        return min(max(seam, contentWidth * 0.4), contentWidth * 0.6)
    }

    /// The stored pick if this translation has that book, else the first book.
    static func resolvedSelection(_ stored: String, exists: (String) -> Bool, first: String?) -> String? {
        if !stored.isEmpty, exists(stored) { return stored }
        return first
    }

    /// What a window measured for two pages: its size inside the safe area, the
    /// insets beside it (an iPhone Duo's vertical bar is one) and whether a
    /// hinge divides it.
    struct Room: Equatable {
        var size: CGSize
        var leadingInset: CGFloat = 0
        var trailingInset: CGFloat = 0
        var bent = false

        var leftPageWidth: CGFloat {
            BookSpread.leftPageWidth(
                contentWidth: size.width,
                safeArea: EdgeInsets(top: 0, leading: leadingInset, bottom: 0, trailing: trailingInset)
            )
        }
    }
}

/// Shows `spread` when the window fits two pages and `single` when it does not.
struct BookSpreadSwitch<Single: View, Spread: View>: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var room: BookSpread.Room?
    @ViewBuilder var single: () -> Single
    /// Gets what the window measured, so the spread needs no geometry reader
    /// of its own. One of those rebuilds both pages on every layout pass, and
    /// each rebuild replaces the reader pushed from the right page.
    @ViewBuilder var spread: (BookSpread.Room) -> Spread

    var body: some View {
        // Compact windows keep the view tree they always had. Only a regular
        // window is measured, because only it can change layout.
        if horizontalSizeClass == .regular {
            ZStack {
                if let room {
                    if BookSpread.fits(
                        room.size,
                        horizontalSizeClass: horizontalSizeClass,
                        largeText: dynamicTypeSize.isAccessibilitySize,
                        bent: room.bent
                    ) {
                        spread(room)
                    } else {
                        single()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { measure }
        } else {
            single()
        }
    }

    private var measure: some View {
        Color.clear
            // The keyboard takes most of a short window. Measured with it, the
            // spread would fold away under the search field being typed in.
            .ignoresSafeArea(.keyboard)
            .onGeometryChange(for: BookSpread.Room?.self) { geometry in
                // A window moving between an iPhone Duo's displays reports no
                // room at all for a moment. That is not a size to lay out for.
                guard geometry.size.width > 0, geometry.size.height > 0 else { return nil }
                return BookSpread.Room(
                    size: geometry.size,
                    leadingInset: geometry.safeAreaInsets.leading,
                    trailingInset: geometry.safeAreaInsets.trailing,
                    bent: BookSpread.isBent(geometry)
                )
            } action: { measured in
                if let measured { room = measured }
            }
    }
}
