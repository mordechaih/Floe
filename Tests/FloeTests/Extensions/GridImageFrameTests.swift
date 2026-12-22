//
//  GridImageFrameTests.swift
//  Project: Floe
//
//  Copyright (Floe) © 2026 René Jiménez
//  Licensed under the GNU AGPLv3

import AppKit
@testable import Floe
import Foundation
import ImageIO
import SwiftUI
import Testing
import UniformTypeIdentifiers

@MainActor
struct GridImageFrameTests {
    // MARK: The box

    @Test func withNoInsetTheImageTakesTheTilesShape() {
        let frame = GridImageFrame(tile: CGSize(width: 130, height: 130), radius: 12, inset: 0, fills: false)
        #expect(frame.size == CGSize(width: 130, height: 130))
        #expect(frame.cornerRadius == 12)
        #expect(frame.side == 130)
    }

    @Test func anInsetTakesTheSameSpaceOffTheBoxAndOffItsRadius() {
        let frame = GridImageFrame(tile: CGSize(width: 50, height: 50), radius: 12, inset: 0.06, fills: false)
        #expect(frame.size == CGSize(width: 44, height: 44))
        #expect(frame.cornerRadius == 9, "12 less the 3 pt between the tile and the image")
    }

    @Test func theRadiusStopsAtTheMinimumWhenTheInsetIsWide() {
        #expect(GridImageFrame.minimumRadius == 6)
        #expect(GridImageFrame(tile: CGSize(width: 137, height: 137), radius: 12, inset: 0.06, fills: false).cornerRadius == 6, "five columns and a small inset: 12 less 8 pt would be under 4")
        #expect(GridImageFrame(tile: CGSize(width: 100, height: 100), radius: 12, inset: 0.12, fills: false).cornerRadius == 6)
        #expect(GridImageFrame(tile: CGSize(width: 100, height: 100), radius: 12, inset: 0.2, fills: false).cornerRadius == 6)
    }

    @Test func theMinimumNeverRoundsTheImageMoreThanItsTile() {
        #expect(GridImageFrame(tile: CGSize(width: 100, height: 100), radius: 4, inset: 0.2, fills: false).cornerRadius == 4)
        #expect(GridImageFrame(tile: CGSize(width: 100, height: 100), radius: 0, inset: 0.2, fills: false).cornerRadius == 0)
    }

    @Test func theInsetIsAShareOfTheShorterSideOnEverySideOfAWideTile() {
        let frame = GridImageFrame(tile: CGSize(width: 160, height: 90), radius: 12, inset: 0.1, fills: false)
        #expect(frame.size == CGSize(width: 142, height: 72))
        #expect(frame.cornerRadius == 6)
        #expect(frame.side == 72, "an image that fits is never drawn larger than the box's shorter side")
    }

    @Test func anImageThatFillsTakesTheWholeTileWhateverTheInset() {
        let frame = GridImageFrame(tile: CGSize(width: 160, height: 90), radius: 12, inset: 0.2, fills: true)
        #expect(frame.size == CGSize(width: 160, height: 90))
        #expect(frame.cornerRadius == 12)
        #expect(frame.side == 160, "an image that fills can be as large as the box's longer side")
    }

    @Test func aTileWithNoSizeOrAnInsetOutOfRangeLeavesNoNegativeBox() {
        #expect(GridImageFrame(tile: .zero, radius: 12, inset: 0.06, fills: false).size == .zero)
        #expect(GridImageFrame(tile: CGSize(width: 100, height: 60), radius: 12, inset: 3, fills: false).size == CGSize(width: 40, height: 0))
        #expect(GridImageFrame(tile: CGSize(width: 100, height: 60), radius: 12, inset: -1, fills: false).size == CGSize(width: 100, height: 60))
    }

    // MARK: The image drawn in it

    /// An orange image twice as wide as it is tall, in a folder that goes away with the test.
    private func withWideImage(_ body: (String) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("floe-grid-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let context = try #require(Self.context(width: 400, height: 200))
        context.setFillColor(CGColor(red: 0.9, green: 0.3, blue: 0.1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 400, height: 200))
        let url = folder.appendingPathComponent("wide.png")
        let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        try CGImageDestinationAddImage(destination, #require(context.makeImage()), nil)
        #expect(CGImageDestinationFinalize(destination))
        try body(url.path)
    }

    private static func context(width: Int, height: Int) -> CGContext? {
        CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
    }

    /// The view drawn at one pixel a point, and whether the image covers the pixel at a point from the top left.
    private struct Drawing {
        let context: CGContext

        init(_ view: some View) throws {
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            let image = try #require(renderer.cgImage)
            context = try #require(GridImageFrameTests.context(width: image.width, height: image.height))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }

        var size: CGSize {
            CGSize(width: context.width, height: context.height)
        }

        func showsImage(x: Int, y: Int) -> Bool {
            guard let data = context.data, (0 ..< context.width).contains(x), (0 ..< context.height).contains(y) else { return false }
            let pixel = data.advanced(by: y * context.bytesPerRow + x * 4).assumingMemoryBound(to: UInt8.self)
            return pixel[3] > 230 && pixel[0] > 180 && pixel[2] < 90
        }
    }

    private func icon(_ value: Any, tile: GridImageFrame?, size: CGFloat = 100) -> some View {
        IconView(value: value, assetsPath: "", size: tile?.side ?? size, waitsForImage: true, isFramed: false, tile: tile)
    }

    @Test func anImageThatFitsIsShownWholeWithSpaceAboveAndBelow() throws {
        try withWideImage { path in
            let frame = GridImageFrame(tile: CGSize(width: 100, height: 100), radius: 0, inset: 0, fills: false)
            let drawing = try Drawing(icon(path, tile: frame))
            #expect(drawing.size == CGSize(width: 100, height: 100))
            #expect(drawing.showsImage(x: 50, y: 50))
            #expect(drawing.showsImage(x: 2, y: 50) && drawing.showsImage(x: 97, y: 50), "the whole width is there")
            #expect(!drawing.showsImage(x: 50, y: 10) && !drawing.showsImage(x: 50, y: 90), "100 by 50 leaves 25 pt clear above and below")
        }
    }

    @Test func anImageThatFillsCoversTheBoxAndIsCropped() throws {
        try withWideImage { path in
            let frame = GridImageFrame(tile: CGSize(width: 100, height: 100), radius: 0, inset: 0, fills: true)
            let drawing = try Drawing(icon(path, tile: frame))
            #expect(drawing.size == CGSize(width: 100, height: 100))
            #expect(drawing.showsImage(x: 50, y: 3) && drawing.showsImage(x: 50, y: 96))
            #expect(drawing.showsImage(x: 1, y: 1), "no radius, so the corner is the image's")
        }
    }

    @Test func aWideTileIsFilledFromEdgeToEdge() throws {
        try withWideImage { path in
            let frame = GridImageFrame(tile: CGSize(width: 160, height: 80), radius: 0, inset: 0, fills: false)
            let drawing = try Drawing(icon(path, tile: frame))
            #expect(drawing.size == CGSize(width: 160, height: 80))
            #expect(drawing.showsImage(x: 2, y: 2) && drawing.showsImage(x: 157, y: 77), "an image of the tile's shape fits it exactly")
        }
    }

    @Test func theBoxIsClippedToItsOwnRadiusAndNotToAnIconsSquircle() throws {
        try withWideImage { path in
            let rounded = try Drawing(icon(path, tile: GridImageFrame(tile: CGSize(width: 100, height: 100), radius: 12, inset: 0, fills: true)))
            #expect(!rounded.showsImage(x: 1, y: 1) && !rounded.showsImage(x: 98, y: 98))
            #expect(rounded.showsImage(x: 5, y: 5), "inside a 12 pt corner, and outside the 22 pt one an icon of this size has")
        }
    }

    @Test func anIconOutsideAGridStillFillsItsSquircle() throws {
        try withWideImage { path in
            let drawing = try Drawing(icon(path, tile: nil))
            #expect(drawing.size == CGSize(width: 100, height: 100))
            #expect(drawing.showsImage(x: 50, y: 3) && drawing.showsImage(x: 50, y: 96), "cropped to the square, as before")
            #expect(!drawing.showsImage(x: 3, y: 3), "and clipped to the icon's own 22 pt corner")
        }
    }

    @Test func aCircleStaysACircleInATile() throws {
        try withWideImage { path in
            let frame = GridImageFrame(tile: CGSize(width: 100, height: 100), radius: 12, inset: 0, fills: false)
            let drawing = try Drawing(icon(["source": path, "mask": "circle"], tile: frame))
            #expect(drawing.showsImage(x: 50, y: 3) && drawing.showsImage(x: 50, y: 96), "the image fills the circle")
            #expect(!drawing.showsImage(x: 8, y: 8), "and the corners are outside it")
        }
    }
}
