//
//  RowIconSizeTests.swift
//  Project: Floe (mordechaih fork)
//
//  Licensed under the GNU AGPLv3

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
