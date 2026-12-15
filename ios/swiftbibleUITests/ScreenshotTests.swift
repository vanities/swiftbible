//
//  ScreenshotTests.swift
//  ios/swiftbibleUITests
//
//  Screenshot capture for App Store marketing assets.
//  Run with: xcodebuild test -project ios/swiftbible.xcodeproj -scheme swiftbible
//            -destination 'platform=iOS Simulator,name=<device>'
//            -only-testing:ios/swiftbibleUITests/ScreenshotTests
//

import XCTest

final class ScreenshotTests: XCTestCase {

    private var app: XCUIApplication!

    /// Set via SCREENSHOT_SUFFIX env var (e.g. "_dark"). Appended to every
    /// saved screenshot filename so the same test can produce both light and
    /// dark sets without overwriting.
    private var screenshotSuffix: String = ""

    override func setUpWithError() throws {
        continueAfterFailure = true

        screenshotSuffix = ProcessInfo.processInfo.environment["SCREENSHOT_SUFFIX"] ?? ""
        let isDark = ProcessInfo.processInfo.environment["SCREENSHOT_DARK"] == "1"

        app = XCUIApplication()
        app.launchArguments += [
            "-donationPromptOptOut", "YES",
            "-showApocrypha", "YES",
            "-showJewishPseudepigraphaEnoch", "YES",
            "-showJubilees", "YES",
            "-showTestaments", "YES",
            "-showSecondEnoch", "YES",
            "-showDidache", "YES",
            "-showFirstClement", "YES",
            // Skip onboarding so the test lands directly on the Bible book list.
            "-onboardingHasLaunchedBefore", "YES",
            "-onboardingSeenFeatures", "welcome,dailyReminder,achievements,watchApp,widget,explain",
            // Pre-populate state so the More view shows a richer screenshot:
            // an existing bookmark + a recently-opened history article surface
            // the "Continue reading" / bookmark cards (Zeigarnik effect).
            "-bookmarkBookName", "Genesis",
            "-bookmarkChapterNumber", "3",
            "-bookmarkVerseNumber", "16",
            "-lastHistoryArticleId", "origins-timeline",
            "-lastHistoryArticleAt", "1746100000",
            // A wide window opens the book list at the book picked last time.
            // Start every run at Genesis, whatever an earlier run picked.
            "-bookPickerSelectedBook", "Genesis"
        ]
        if isDark {
            // Forces the app to run in dark appearance regardless of the
            // simulator's system setting.
            app.launchArguments += ["-AppleInterfaceStyle", "Dark"]
        }
        // Apple Intelligence isn't available in the simulator, so route the
        // Explain feature through MockExplainStream (DEBUG-only canned text).
        app.launchEnvironment["MOCK_EXPLAIN"] = "1"
        app.launchEnvironment["SCREENSHOT_MODE"] = "1"
        if ProcessInfo.processInfo.environment["DUO_CAPTURE"] == "1" {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        app.launch()
    }

    @MainActor
    func testFlatBookSpreadHasEqualPagesWithoutOuterMargins() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DUO_CAPTURE"] == "1",
                          "Run this layout regression on the fully open, flat Duo simulator.")
        continueAfterFailure = false
        XCTAssertTrue(app.staticTexts["Genesis"].waitForExistence(timeout: 15))
        app.staticTexts["Genesis"].tap()
        app.staticTexts["Chapter 1"].tap()
        let left = app.descendants(matching: .any)["BookPageChapter1"].firstMatch
        let right = app.descendants(matching: .any)["BookPageChapter2"].firstMatch
        XCTAssertTrue(left.waitForExistence(timeout: 10))
        XCTAssertTrue(right.exists)
        let leftHeading = left.staticTexts["Chapter 1"]
        let rightHeading = right.staticTexts["Chapter 2"]
        // The native right scroll surface extends beneath Duo's vertical bars.
        // Centered headings measure the visible page widths without that underlap.
        let leftWidth = (leftHeading.frame.midX - left.frame.minX) * 2
        let rightWidth = (rightHeading.frame.midX - right.frame.minX) * 2
        print("DUO_PAGE_FRAMES: visible widths=\(leftWidth),\(rightWidth); left=\(left.frame), right=\(right.frame)")
        saveScreenshot(named: "flat_01_equal_full_bleed_pages")
        XCTAssertEqual(leftWidth, rightWidth, accuracy: 1,
                       "Facing chapters must have equal widths when fully flat.")
        XCTAssertEqual(leftHeading.frame.minY, rightHeading.frame.minY, accuracy: 1,
                       "Both chapter headings must align despite the left page's restored scroll position.")
        XCTAssertEqual(left.frame.minX, app.frame.minX, accuracy: 1,
                       "The book must reach the leading edge without an outer margin.")
        XCTAssertEqual(right.frame.minX - left.frame.maxX, 1, accuracy: 1,
                       "Only the book seam should separate the pages.")
        XCTAssertEqual(left.staticTexts["1"].firstMatch.frame.minX - left.frame.minX, 10, accuracy: 1,
                       "Keep a small outside text inset so characters do not clip at the edge.")
        app.buttons["BookNextPageEdge"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["BookPageChapter3"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["BookPageChapter4"].firstMatch.exists)
        saveScreenshot(named: "flat_02_next_chapters")
    }

    @MainActor
    func testOpenBookPickerShowsChaptersBesideBooks() throws {
        // Not in a folded run: a bent picker keeps its pages clear of the hinge, so the seam check below fails.
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DUO_CAPTURE"] == "1"
                          && ProcessInfo.processInfo.environment["DUO_FOLDED"] != "1",
                          "Run this layout regression on the fully open, flat Duo simulator.")
        continueAfterFailure = false
        let books = app.descendants(matching: .any)["BookPickerBooks"].firstMatch
        let chapters = app.descendants(matching: .any)["BookPickerChapters"].firstMatch
        XCTAssertTrue(books.waitForExistence(timeout: 15))
        XCTAssertTrue(chapters.staticTexts["Genesis, The First Book of Moses: Called Genesis"]
            .waitForExistence(timeout: 5), "An open Duo shows a book's chapters before any tap.")
        XCTAssertTrue(chapters.staticTexts["Chapter 1"].exists)
        // The app's own frame stays portrait on an open Duo. The window's is the one the pages share.
        let window = app.windows.firstMatch.frame
        print("DUO_PICKER_FRAMES: books=\(books.frame), chapters=\(chapters.frame), window=\(window)")
        saveScreenshot(named: "picker_01_books_beside_chapters")
        XCTAssertEqual(books.frame.maxX, window.midX, accuracy: 1,
                       "The seam between the pages must sit on the hinge.")
        XCTAssertEqual(chapters.frame.minX - books.frame.maxX, 1, accuracy: 1,
                       "Only the seam should separate the pages.")

        books.staticTexts["Exodus"].tap()
        XCTAssertTrue(chapters.staticTexts["Exodus, The Second Book of Moses: Called Exodus"]
            .waitForExistence(timeout: 5), "Picking a book must put its name over the right page.")
        XCTAssertTrue(books.staticTexts["Genesis"].exists, "Picking a book must leave the book list in place.")
        saveScreenshot(named: "picker_02_picked_book")

        chapters.staticTexts["Chapter 2"].tap()
        let page = app.descendants(matching: .any)["BookPageChapter2"].firstMatch
        XCTAssertTrue(page.waitForExistence(timeout: 10), "A chapter on the right page must open the reader.")
        // The page's identifier carries only the chapter number, and Genesis has a chapter 2 as well.
        XCTAssertTrue(page.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] %@", "house of Levi"))
            .firstMatch.waitForExistence(timeout: 5), "The reader must open the picked book, Exodus, not Genesis.")
    }

    @MainActor
    func testFoldedBookSpreadKeepsPagesEqualAndClearOfHinge() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DUO_CAPTURE"] == "1"
                          && ProcessInfo.processInfo.environment["DUO_FOLDED"] == "1",
                          "Run this layout regression with an active vertical Duo hinge region.")
        continueAfterFailure = false
        XCTAssertTrue(app.staticTexts["Genesis"].waitForExistence(timeout: 15))
        app.staticTexts["Genesis"].tap()
        app.staticTexts["Chapter 1"].tap()
        let left = app.descendants(matching: .any)["BookPageChapter1"].firstMatch
        let right = app.descendants(matching: .any)["BookPageChapter2"].firstMatch
        XCTAssertTrue(left.waitForExistence(timeout: 10))
        XCTAssertTrue(right.exists)
        let leftHeading = left.staticTexts["Chapter 1"]
        let rightHeading = right.staticTexts["Chapter 2"]
        let leftWidth = (leftHeading.frame.midX - left.frame.minX) * 2
        let rightWidth = (rightHeading.frame.midX - right.frame.minX) * 2
        let gap = right.frame.minX - left.frame.maxX
        print("DUO_FOLDED_PAGE_FRAMES: visible widths=\(leftWidth),\(rightWidth); gap=\(gap); left=\(left.frame), right=\(right.frame)")
        saveScreenshot(named: "folded_01_equal_pages_hinge_clearance")
        XCTAssertEqual(leftWidth, rightWidth, accuracy: 1,
                       "The reading controls must not make the right folded page narrower.")
        XCTAssertEqual(leftHeading.frame.minY, rightHeading.frame.minY, accuracy: 1,
                       "Facing chapter headings must align in the book pose.")
        XCTAssertGreaterThanOrEqual(gap, 40,
                                    "Keep both page surfaces outside the active 40-point hinge region.")
        XCTAssertEqual(left.staticTexts["1"].firstMatch.frame.minX - left.frame.minX, 10, accuracy: 1,
                       "Retain the small outer text inset in the folded reader.")
        app.buttons["BookNextPageEdge"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["BookPageChapter3"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["BookPageChapter4"].firstMatch.exists)
        saveScreenshot(named: "folded_02_next_chapters")
    }

    @MainActor
    func testFoldedAccessibilityTextKeepsEachChapterClearOfHinge() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DUO_CAPTURE"] == "1"
                          && ProcessInfo.processInfo.environment["DUO_FOLDED"] == "1"
                          && ProcessInfo.processInfo.environment["DUO_LARGE_TEXT"] == "1",
                          "Run at the largest text size with an active vertical Duo hinge region.")
        continueAfterFailure = false
        XCTAssertTrue(app.staticTexts["Genesis"].waitForExistence(timeout: 15))
        app.staticTexts["Genesis"].tap()
        app.staticTexts["Chapter 1"].tap()
        let left = app.descendants(matching: .any)["BookPageChapter1"].firstMatch
        let right = app.descendants(matching: .any)["BookPageChapter2"].firstMatch
        XCTAssertTrue(left.waitForExistence(timeout: 10))
        XCTAssertTrue(right.exists)
        let firstVerse = left.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] %@", "In the beginning")).firstMatch
        let nextVerse = right.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] %@", "Thus the heavens")).firstMatch
        XCTAssertTrue(firstVerse.exists)
        XCTAssertTrue(nextVerse.exists)
        print("DUO_ACCESSIBLE_PAGE_FRAMES: left=\(left.frame); right=\(right.frame); leftText=\(firstVerse.frame); rightText=\(nextVerse.frame)")
        XCTAssertLessThanOrEqual(firstVerse.frame.maxX, 455.7,
                                 "The large-text first chapter must stay before the hinge.")
        XCTAssertGreaterThanOrEqual(nextVerse.frame.minX, 495.5,
                                    "The large-text next chapter must stay beyond the hinge.")
        saveScreenshot(named: "folded_large_01_separate_chapters")
        app.buttons["BookNextPageEdge"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["BookPageChapter3"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["BookPageChapter4"].firstMatch.exists)
        saveScreenshot(named: "folded_large_02_next_chapters")
    }

    @MainActor
    func testRightPageNoteEditorAndSearchWithKeyboard() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DUO_CAPTURE"] == "1",
                          "Run this keyboard regression on the Duo simulator.")
        continueAfterFailure = false
        XCTAssertTrue(app.staticTexts["Genesis"].waitForExistence(timeout: 15))
        app.staticTexts["Genesis"].tap()
        app.staticTexts["Chapter 1"].tap()
        let right = app.descendants(matching: .any)["BookPageChapter2"].firstMatch
        XCTAssertTrue(right.waitForExistence(timeout: 10))
        let verse = right.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] %@", "Thus the heavens")).firstMatch
        verse.press(forDuration: 1)
        app.buttons["Add Note"].tap()
        XCTAssertTrue(app.navigationBars["Edit Note"].waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(app.staticTexts["KJV Genesis 2:1"].exists, app.debugDescription)
        saveScreenshot(named: "extra_10_note_editor")
        let editor = app.textViews["NoteEditorText"].firstMatch
        XCTAssertTrue(editor.exists, app.debugDescription)
        editor.tap()
        editor.typeText("Sample reflection for layout review.")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        saveScreenshot(named: "extra_11_note_keyboard")
        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Edit Note"].waitForNonExistence(timeout: 5))
        app.buttons["Search"].firstMatch.tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10), app.debugDescription)
        search.tap()
        search.typeText("In the beginning")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        saveScreenshot(named: "extra_12_search_keyboard")
        search.typeText("\n")
        saveScreenshot(named: "extra_13_search_results")
    }

    @MainActor
    func testProgressReturnsToMoreNavigation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DUO_CAPTURE"] == "1",
                          "Run this navigation regression on the Duo simulator.")
        continueAfterFailure = false
        tapTab(named: "More")
        func reveal(_ card: XCUIElement) {
            for _ in 0..<12 {
                if card.exists, card.frame.minY >= 82, card.frame.maxY <= 595 { return }
                let upward = !card.exists || card.frame.maxY > 595
                let scroll = app.scrollViews.firstMatch
                scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: upward ? 0.7 : 0.3))
                    .press(forDuration: 0.05, thenDragTo: scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: upward ? 0.3 : 0.7)))
            }
            XCTFail("Card did not become visible: \(app.debugDescription)")
        }
        let progress = app.buttons["MoreProgress"].firstMatch
        reveal(progress)
        progress.coordinate(withNormalizedOffset: CGVector(dx: 0.18, dy: 0.5)).tap()
        XCTAssertTrue(app.navigationBars["Progress"].waitForExistence(timeout: 5))
        app.buttons["BackButton"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["More"].waitForExistence(timeout: 5), app.debugDescription)
        let settings = app.buttons["MoreSettings"].firstMatch
        reveal(settings)
        settings.coordinate(withNormalizedOffset: CGVector(dx: 0.18, dy: 0.5)).tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testBookSpreadKeepsRightPageVerseActionsAndTurnsChapters() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DUO_CAPTURE"] == "1",
                          "Run this Duo walkthrough with TEST_RUNNER_DUO_CAPTURE=1 on an open Duo simulator.")
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(app.staticTexts["Genesis"].waitForExistence(timeout: 15))
        app.staticTexts["Genesis"].tap()
        XCTAssertTrue(app.staticTexts["Chapter 1"].waitForExistence(timeout: 10))
        app.staticTexts["Chapter 1"].tap()
        let left = app.descendants(matching: .any)["BookPageChapter1"].firstMatch
        let right = app.descendants(matching: .any)["BookPageChapter2"].firstMatch
        XCTAssertTrue(left.waitForExistence(timeout: 10))
        XCTAssertTrue(right.exists)
        saveScreenshot(named: "book_01_chapters_1_2")
        let verse = right.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] %@", "Thus the heavens")).firstMatch
        XCTAssertTrue(verse.waitForExistence(timeout: 10))
        verse.press(forDuration: 1)
        app.buttons["Bookmark"].tap()
        XCTAssertTrue(right.images["Bookmarked verse"].waitForExistence(timeout: 5))
        saveScreenshot(named: "book_02_right_page_bookmark")
        app.buttons["BookNextPageEdge"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["BookPageChapter3"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["BookPageChapter4"].firstMatch.exists)
        saveScreenshot(named: "book_03_chapters_3_4")
        app.buttons["BookPreviousPageEdge"].tap()
        XCTAssertTrue(left.waitForExistence(timeout: 5))
        XCTAssertTrue(right.images["Bookmarked verse"].exists)
        saveScreenshot(named: "book_04_returned_spread")
    }

    @MainActor
    func testCaptureAllScreenshots() throws {
        // 1. Bible book list (home screen) - shows all text collections
        // Wait extra for iPad launch screen to dismiss
        let searchField = app.textFields["Search"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 15))
        Thread.sleep(forTimeInterval: 2)
        saveScreenshot(named: "01_bible_books")

        // 2. Chapter list - tap Genesis
        let genesis = app.staticTexts["Genesis"]
        XCTAssertTrue(genesis.waitForExistence(timeout: 10))
        genesis.tap()

        let chapter1 = app.staticTexts["Chapter 1"]
        XCTAssertTrue(chapter1.waitForExistence(timeout: 10))
        saveScreenshot(named: "02_chapters")

        // 3. Verse reading view - tap Chapter 1
        chapter1.tap()
        let verseText = app.staticTexts.containing(
            NSPredicate(format: "label CONTAINS[c] %@", "In the beginning")
        ).firstMatch
        XCTAssertTrue(verseText.waitForExistence(timeout: 10))
        saveScreenshot(named: "03_verses")

        captureTranslationAndVerseActions()
        captureRedLetterChapter()

        // 6. Daily Devotional tab
        tapTab(named: "Devotional")
        let devotionalView = app.descendants(matching: .any)["DailyDevotionalView"].firstMatch
        _ = devotionalView.waitForExistence(timeout: 15)
        Thread.sleep(forTimeInterval: 2)
        saveScreenshot(named: "06_devotional")

        // 7. More tab - hub view with cards (Continue, Library, Stats, Settings, etc.)
        tapTab(named: "More")
        Thread.sleep(forTimeInterval: 1)
        saveScreenshot(named: "07_more")

        // 8. Settings - drill into the actual Settings view from MoreView's settings card
        // The card is a NavigationLink with a "gearshape.fill" icon — match by its title text.
        let settingsCard = app.staticTexts["Settings"].firstMatch
        if settingsCard.waitForExistence(timeout: 5) {
            settingsCard.tap()
            Thread.sleep(forTimeInterval: 1.2)
            saveScreenshot(named: "08_settings")
        } else {
            XCTFail("Settings card not found in MoreView — settings drill-in skipped")
        }

        // 9. Apocrypha section of the book list — captured LAST.
        // The Bible tab still has Matthew 5 in its nav stack from step 5b;
        // tap twice (iOS pops-to-root on the second tap of the active tab).
        tapTab(named: "Bible")
        Thread.sleep(forTimeInterval: 0.5)
        tapTab(named: "Bible")
        Thread.sleep(forTimeInterval: 0.8)

        // Clear the "Matthew" search filter from step 5b — otherwise the
        // book list shows only Matthew and scrolling won't reveal apocrypha.
        let searchFieldForClear = app.textFields["Search"]
        if searchFieldForClear.exists {
            // Tap the X button if present, or select-all + delete as fallback.
            let clearButton = searchFieldForClear.buttons["Clear text"]
            if clearButton.exists {
                clearButton.tap()
            } else {
                searchFieldForClear.tap()
                searchFieldForClear.press(forDuration: 1.2)
                let selectAll = app.menuItems["Select All"]
                if selectAll.waitForExistence(timeout: 2) {
                    selectAll.tap()
                }
                searchFieldForClear.typeText(XCUIKeyboardKey.delete.rawValue)
            }
            Thread.sleep(forTimeInterval: 0.5)
            searchFieldForClear.typeText("Tobit\n")
        }
        XCTAssertTrue(app.staticTexts["Tobit"].waitForExistence(timeout: 5))
        saveScreenshot(named: "01b_apocrypha_search")
    }

    // MARK: - Helpers

    private func captureTranslationAndVerseActions() {
        // 4. Show translation switcher FIRST (cleaner state — no popover to fight).
        // The button has .accessibilityLabel("Bible translation: ..."), which
        // overrides the visible "KJV" text for query matching, so we query by
        // accessibilityIdentifier instead.
        let versionButton = app.buttons["VersionPickerButton"]
        if versionButton.waitForExistence(timeout: 5) {
            versionButton.tap()
            let menuItem = app.buttons.containing(
                NSPredicate(format: "label CONTAINS[c] %@", "King James Version")
            ).firstMatch
            _ = menuItem.waitForExistence(timeout: 3)
            Thread.sleep(forTimeInterval: 0.5)
            saveScreenshot(named: "05_translations")
            // Select the current translation to dismiss the menu. On Duo the
            // system presents a separate surface that hides the picker button.
            menuItem.tap()
            Thread.sleep(forTimeInterval: 0.7)
        } else {
            XCTFail("VersionPickerButton not found — translation switcher screenshot skipped")
        }

        // 5. Long press a verse to show verse options popover.
        // Re-query the verse text in case the view shifted while the menu was up.
        let verseTextForLongPress = app.staticTexts.containing(
            NSPredicate(format: "label CONTAINS[c] %@", "In the beginning")
        ).firstMatch
        if verseTextForLongPress.waitForExistence(timeout: 5) {
            verseTextForLongPress.press(forDuration: 1.0)
            let explainButton = app.buttons["Explain"]
            if explainButton.waitForExistence(timeout: 5) {
                saveScreenshot(named: "04_verse_options")

                // 4b. Tap Explain to open the AI explanation sheet.
                // MOCK_EXPLAIN=1 routes through canned text so the simulator
                // (which can't run Apple Intelligence) produces a realistic
                // streaming result.
                explainButton.tap()
                // Mock streams ~28 tokens/sec; the body is ~80 tokens so it
                // finishes in ~3s. Wait long enough for visible body text.
                Thread.sleep(forTimeInterval: 4)
                saveScreenshot(named: "04b_explain")

                // Dismiss the explanation sheet via the Done button.
                let doneButton = app.buttons["Done"].firstMatch
                if doneButton.waitForExistence(timeout: 3) {
                    doneButton.tap()
                }
                Thread.sleep(forTimeInterval: 0.7)
            }
        }

    }

    private func captureRedLetterChapter() {
        // 5b. Navigate to Matthew Chapter 5 (Sermon on the Mount) to capture
        //     a screen where Jesus's words appear in red — Genesis has none.
        let backButton = app.buttons["BackButton"].firstMatch.exists
            ? app.buttons["BackButton"].firstMatch : app.navigationBars.buttons.firstMatch
        if backButton.waitForExistence(timeout: 3) {
            backButton.tap()  // verses → chapters
            Thread.sleep(forTimeInterval: 0.4)
            // A wide window shows books beside chapters, so one tap is already home.
            if backButton.exists {
                backButton.tap()  // chapters → book list
            }
            Thread.sleep(forTimeInterval: 0.6)
        }
        // Use the search field — deterministic across iPhone/iPad and avoids
        // long swipe sequences (Matthew is past 39 OT books + apocrypha).
        let bookSearchField = app.textFields["Search"]
        if bookSearchField.waitForExistence(timeout: 5) {
            bookSearchField.tap()
            bookSearchField.typeText("Matthew")
            Thread.sleep(forTimeInterval: 0.6)
            let matthew = app.staticTexts["Matthew"]
            if matthew.waitForExistence(timeout: 3) {
                matthew.tap()
                let chapter5 = app.staticTexts["Chapter 5"]
                if chapter5.waitForExistence(timeout: 5) {
                    chapter5.tap()
                    Thread.sleep(forTimeInterval: 1.2)
                    saveScreenshot(named: "03_red_letter")
                } else {
                    XCTFail("Matthew Chapter 5 not found — red letter screenshot skipped")
                }
            } else {
                XCTFail("Matthew not found via search — red letter screenshot skipped")
            }
        }

    }

    private func tapTab(named label: String) {
        // Try tab bar first (iPhone)
        let tabButton = app.tabBars.buttons[label]
        if tabButton.waitForExistence(timeout: 3) {
            tabButton.tap()
            return
        }
        // iPad floating tab bar - use coordinate tap to avoid multiple match issues
        let button = app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
        if button.waitForExistence(timeout: 3) {
            button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            return
        }
    }

    private func saveScreenshot(named name: String) {
        if ProcessInfo.processInfo.environment["DUO_CAPTURE"] == "1" {
            print("DUO_CAPTURE:swiftbible-\(name)")
            Thread.sleep(forTimeInterval: 4)
        }
        let screenshot = app.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "\(name)\(screenshotSuffix)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
