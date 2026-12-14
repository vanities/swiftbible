//
//  BookSpreadTests.swift
//  swiftbibleTests
//
//  The reader and the book picker both ask BookSpread whether a window gets
//  two pages. These pin the sizes that decide it, where the seam lands, and
//  which book the picker's right page falls back to.
//

import SwiftUI
import XCTest
@testable import swiftbible

final class BookSpreadTests: XCTestCase {

    func testOpenIPhoneDuoFitsTwoPages() {
        XCTAssertTrue(BookSpread.fits(CGSize(width: 867, height: 635), horizontalSizeClass: .regular))
    }

    func testCompactWidthKeepsOnePageHoweverWideInPoints() {
        XCTAssertFalse(BookSpread.fits(CGSize(width: 382, height: 544), horizontalSizeClass: .compact),
                       "closed iPhone Duo")
        XCTAssertFalse(BookSpread.fits(CGSize(width: 734, height: 372), horizontalSizeClass: .compact),
                       "ordinary iPhone in landscape")
    }

    func testRegularWindowNeedsWidthAndHeight() {
        XCTAssertTrue(BookSpread.fits(CGSize(width: 580, height: 350), horizontalSizeClass: .regular))
        XCTAssertFalse(BookSpread.fits(CGSize(width: 579, height: 800), horizontalSizeClass: .regular),
                       "too narrow")
        XCTAssertFalse(BookSpread.fits(CGSize(width: 900, height: 349), horizontalSizeClass: .regular),
                       "too short")
    }

    func testAccessibilityTextKeepsOnePageUnlessBent() {
        let open = CGSize(width: 867, height: 635)
        XCTAssertFalse(BookSpread.fits(open, horizontalSizeClass: .regular, largeText: true),
                       "flat: one wide page")
        XCTAssertTrue(BookSpread.fits(open, horizontalSizeClass: .regular, largeText: true, bent: true),
                      "bent: a page each side of the hinge")
    }

    func testSeamSitsOnTheHingeBesideAVerticalBar() {
        // Open iPhone Duo: 951 pt across, 84 pt of it under the vertical bar.
        let safeArea = EdgeInsets(top: 0, leading: 0, bottom: 34, trailing: 84)
        XCTAssertEqual(BookSpread.leftPageWidth(contentWidth: 867, safeArea: safeArea), 475, accuracy: 0.001)
    }

    func testSeamSitsInTheMiddleWithoutInsets() {
        XCTAssertEqual(BookSpread.leftPageWidth(contentWidth: 1024, safeArea: EdgeInsets()), 511.5,
                       accuracy: 0.001)
    }

    func testSeamLeavesTwoUsablePagesBesideAVeryWideInset() {
        let trailing = EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 400)
        XCTAssertEqual(BookSpread.leftPageWidth(contentWidth: 600, safeArea: trailing), 360, accuracy: 0.001)
        let leading = EdgeInsets(top: 0, leading: 400, bottom: 0, trailing: 0)
        XCTAssertEqual(BookSpread.leftPageWidth(contentWidth: 600, safeArea: leading), 240, accuracy: 0.001)
    }

    func testSelectionFallsBackToTheFirstBook() {
        let books: Set = ["Genesis", "Exodus"]
        XCTAssertEqual(BookSpread.resolvedSelection("Exodus", exists: books.contains, first: "Genesis"), "Exodus")
        XCTAssertEqual(BookSpread.resolvedSelection("", exists: books.contains, first: "Genesis"), "Genesis",
                       "nothing picked yet")
        XCTAssertEqual(BookSpread.resolvedSelection("Tobit", exists: books.contains, first: "Genesis"), "Genesis",
                       "picked in a collection this translation lacks")
        XCTAssertNil(BookSpread.resolvedSelection("", exists: books.contains, first: nil), "no books loaded")
    }
}
