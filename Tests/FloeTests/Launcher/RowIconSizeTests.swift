//
//  RowIconSizeTests.swift
//  Project: Floe (mordechaih fork)
//
//  Licensed under the GNU AGPLv3

@testable import Floe
import Foundation
import Testing

/// Fork patch: a row of an extension's list and of the clipboard history draws its icon in the box the root list
/// uses, where upstream uses the smaller box of a sidebar list. Upstream rewriting either row could rebase cleanly
/// and bring the small icon back, so this reads the sources and fails instead.
@Suite("The fork's row icons are the size of the root list's")
nonisolated struct RowIconSizeGuardTests {
    @Test("A list row draws its icon in the panel's box", arguments: ["Extensions/ExtensionListViews.swift", "BuiltIn/ClipboardHistoryView.swift"])
    func aRowDrawsItsIconInThePanelsBox(path: String) throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: root.appending(path: "Sources/Floe").appending(path: path), encoding: .utf8)
        // Named first, so a failure prints the answer and not the file.
        let drawsAtPanelSize = source.contains("size: PanelRow.iconBox")
        let drawsInSidebarBox = source.contains("ListRowIcon(")
        let keepsSidebarRoom = source.contains("ListStyle.iconBox")
        #expect(drawsAtPanelSize, "\(path) no longer draws a row's icon at the panel's size.")
        #expect(!drawsInSidebarBox, "\(path) draws a row's icon in the sidebar's smaller box.")
        #expect(!keepsSidebarRoom, "\(path) keeps room for the sidebar's smaller box.")
    }
}

/// Fork patch: a picture in a row of an extension's list is drawn without the tile a symbol sits on, which upstream
/// draws behind every icon and which shows through wherever the picture is clear.
@Suite("A picture in an extension's list row has no tile behind it")
nonisolated struct RowPictureTests {
    @Test("A picture is drawn as it is", arguments: [
        "/Users/someone/Library/Application Support/Floe/Data/slack-local/support/face-stacks/abc.svg",
        "https://example.com/avatar.png",
        "data:image/png;base64,AAAA",
        "avatar.png",
    ])
    func aPictureIsDrawnAsItIs(source: String) {
        #expect(ListRow.isPicture(source))
        #expect(ListRow.isPicture(["source": source, "fallback": "icon:Person"]))
        #expect(ListRow.isPicture(["source": source, "mask": "circle"]))
        #expect(ListRow.isPicture(["value": ["source": source]]))
        #expect(ListRow.isPicture(["source": ["light": source, "dark": source]]))
    }

    @Test("A file's own icon is a picture")
    func aFilesOwnIconIsAPicture() {
        #expect(ListRow.isPicture(["fileIcon": "/Applications/Safari.app"]))
    }

    @Test("A symbol, a tinted image and an emoji keep the tile")
    func aGlyphKeepsTheTile() {
        #expect(!ListRow.isPicture("icon:Hashtag"))
        #expect(!ListRow.isPicture(["source": "icon:Warning", "tintColor": "Orange"]))
        // A tint makes an image a template, drawn in one color as a symbol is.
        #expect(!ListRow.isPicture(["source": "glyph.png", "tintColor": "Blue"]))
        #expect(!ListRow.isPicture(["value": ["source": "glyph.png", "tintColor": "Blue"]]))
        #expect(!ListRow.isPicture("😀"))
        #expect(!ListRow.isPicture(nil))
        #expect(!ListRow.isPicture(""))
    }

    @Test("The row hands the answer to the icon")
    func theRowHandsTheAnswerToTheIcon() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: root.appending(path: "Sources/Floe/Extensions/ExtensionListViews.swift"), encoding: .utf8)
        let handsItOn = source.contains("isFramed: !Self.isPicture(icon)")
        #expect(handsItOn, "ExtensionListViews.swift no longer leaves the tile off a picture.")
    }
}
