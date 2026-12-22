//
//  GridLayout.swift
//  Project: Floe
//
//  Copyright (Floe) © 2026 René Jiménez
//  Licensed under the GNU AGPLv3

import Algorithms
import Foundation

/// A Grid's items as Raycast lays them out: its sections one under another, each in lines of its own number of
/// columns, with the tile shape, fit and inset the section or the grid asks for.
nonisolated struct GridLayout: Equatable {
    struct Section: Equatable {
        /// Where the section's items start among the rows, and how many there are.
        let start: Int
        let count: Int
        let title: String?
        let subtitle: String?
        let columns: Int
        /// Width over height of a tile.
        let aspectRatio: Double
        /// Whether an image fills its tile, cropped, or fits inside it.
        let fills: Bool
        /// The space around an image, as a share of the tile's side.
        let inset: Double

        var items: Range<Int> {
            start ..< start + count
        }
    }

    let sections: [Section]

    init(view: Node, rows: [Row]) {
        let sectionNodes = Dictionary(view.content.filter { $0.type.hasSuffix(".Section") }.map { ($0.id, $0) }) { first, _ in first }
        sections = rows.indices.chunked(on: { rows[$0].sectionID }).map { id, items in
            let node = id.flatMap { sectionNodes[$0] }
            func prop(_ key: String) -> Any? {
                node?.props[key] ?? view.props[key]
            }
            return Section(
                start: items.lowerBound,
                count: items.count,
                title: node?.string("title"),
                subtitle: node?.string("subtitle"),
                columns: Self.columns(prop("columns"), itemSize: prop("itemSize")),
                aspectRatio: Self.aspectRatio(prop("aspectRatio")),
                fills: prop("fit") as? String == "fill",
                inset: Self.inset(prop("inset"))
            )
        }
    }

    /// Raycast's default is five columns; the older `itemSize` names three sizes of tile.
    static func columns(_ value: Any?, itemSize: Any?) -> Int {
        if let columns = value as? Int {
            return min(max(columns, 1), 8)
        }
        switch itemSize as? String {
        case "small": return 8
        case "large": return 3
        default: return 5
        }
    }

    /// "1", "3/2", "16/9" and the like; a square for anything else.
    static func aspectRatio(_ value: Any?) -> Double {
        guard let text = value as? String else { return 1 }
        let parts = text.split(separator: "/").compactMap { Double($0) }
        guard let width = parts.first, width > 0 else { return 1 }
        let height = parts.count > 1 ? parts[1] : 1
        return height > 0 ? width / height : 1
    }

    /// Raycast's Grid.Inset values, and the long names some extensions write out.
    static func inset(_ value: Any?) -> Double {
        switch value as? String {
        case "sm", "small": 0.06
        case "md", "medium": 0.12
        case "lg", "large": 0.2
        default: 0
        }
    }

    /// ← and →: the item before or after, across lines and sections.
    func moved(from index: Int, across delta: Int) -> Int {
        let count = sections.last.map { $0.start + $0.count } ?? 0
        return max(0, min(index + delta, count - 1))
    }

    /// ↑ and ↓: the item in the same column a line up or down, into the next section when the line is its last.
    /// A line with fewer items lands on its last; past the first or last line, the selection stays.
    func moved(from index: Int, lines: Int) -> Int {
        guard var sectionIndex = sections.firstIndex(where: { $0.items.contains(index) }) else { return index }
        var section = sections[sectionIndex]
        let column = (index - section.start) % section.columns
        var line = (index - section.start) / section.columns
        for _ in 0 ..< min(abs(lines), 10000) {
            let lineCount = (section.count + section.columns - 1) / section.columns
            if lines > 0, line + 1 < lineCount {
                line += 1
            } else if lines > 0, sectionIndex + 1 < sections.count {
                sectionIndex += 1
                section = sections[sectionIndex]
                line = 0
            } else if lines < 0, line > 0 {
                line -= 1
            } else if lines < 0, sectionIndex > 0 {
                sectionIndex -= 1
                section = sections[sectionIndex]
                line = (section.count - 1) / section.columns
            } else {
                break
            }
        }
        return section.start + min(line * section.columns + min(column, section.columns - 1), section.count - 1)
    }
}

/// Where a Grid tile draws its image: a box in the middle of the tile, with the tile's inset around it.
nonisolated struct GridImageFrame: Equatable {
    let size: CGSize
    /// The tile's radius less the space between the tile and the box, so the two curves share a center: the
    /// tile's own radius with no inset, and never less than `minimumRadius`, since a wider inset would leave
    /// the image with square corners in a rounded tile.
    let cornerRadius: CGFloat
    static let minimumRadius: CGFloat = 6
    /// Whether the image fills the box, cropped, or fits inside it whole.
    let fills: Bool

    /// The inset is a share of the tile's shorter side. An image that fills takes the whole tile.
    init(tile: CGSize, radius: CGFloat, inset: Double, fills: Bool) {
        let shorterSide = max(0, min(tile.width, tile.height))
        let gap = fills ? 0 : shorterSide * min(max(inset, 0), 0.5)
        size = CGSize(width: max(0, tile.width - 2 * gap), height: max(0, tile.height - 2 * gap))
        // A tile rounded less than the minimum keeps its own radius: the image is never rounder than its tile.
        let least = max(0, min(radius, Self.minimumRadius))
        cornerRadius = max(radius - gap, least)
        self.fills = fills
    }

    /// The side a symbol is sized for and a thumbnail is made for: the box's longer side when the image fills
    /// it, its shorter side when the image fits, so the thumbnail has the pixels either way.
    var side: CGFloat {
        fills ? max(size.width, size.height) : min(size.width, size.height)
    }
}
