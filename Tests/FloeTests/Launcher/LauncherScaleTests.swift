//
//  LauncherScaleTests.swift
//  Project: Floe (mordechaih fork)
//
//  Licensed under the GNU AGPLv3

import AppKit
@testable import Floe
import SwiftUI
import Testing

/// The fork's panel scale. These fail when upstream changes what the patch stands on.
@MainActor
struct LauncherScaleTests {
    @Test func anUnsetOrOutOfRangeFactorFallsBackToTheDefault() {
        #expect(LauncherScale.factor(stored: 0) == LauncherScale.defaultFactor)
        #expect(LauncherScale.factor(stored: 0.2) == LauncherScale.defaultFactor)
        #expect(LauncherScale.factor(stored: 9) == LauncherScale.defaultFactor)
        #expect(LauncherScale.factor(stored: 1.4) == 1.4)
        #expect(LauncherScale.factor(stored: 1) == 1)
    }

    @Test func theWindowGrowsByTheFactor() {
        let window = LauncherPanelState().windowSize(in: .extended)
        #expect(LauncherScale.onScreen(window, factor: 1) == window)
        #expect(LauncherScale.onScreen(window, factor: 2) == NSSize(width: window.width * 2, height: window.height * 2))
        #expect(LauncherScale.onScreen(NSSize(width: 830, height: 554), factor: 1.25) == NSSize(width: 1038, height: 693))
    }

    @Test func atFactorOneThePanelGoesWhereUpstreamPutsIt() {
        let state = LauncherPanelState()
        let screen = NSRect(x: 0, y: 0, width: 1728, height: 1080)
        let window = state.windowSize(in: .extended)
        #expect(LauncherScale.origin(in: screen, panelSize: window, fullWindow: window, factor: 1) == state.origin(in: screen, panelSize: window))
    }

    @Test func theLauncherIsLaidOutAtUpstreamsSizeAndFillsTheEnlargedWindow() throws {
        let window = NSWindow(contentRect: NSRect(x: -4000, y: -4000, width: 1660, height: 1108), styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = LauncherScale.host(Color.red, factor: 2)
        window.orderFrontRegardless()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        let host = try #require(window.contentView as? ScaledHost)
        #expect(host.laidOut == CGSize(width: 830, height: 554))
        #expect(host.subviews.first?.frame.size == window.frame.size, "the hosted view covers the whole window")
        #expect(LauncherScale.report(window, logical: NSSize(width: 830, height: 554)) == "SCALE host=ScaledHost factor=2.0 logical=830x554 window=1660x1108 bounds=830x554 covers=1660x1108")
        window.orderOut(nil)
    }
}

/// Text in the enlarged panel is drawn at the enlarged size: stretched text is soft.
@MainActor
struct LauncherScaleDensityTests {
    @Test func aPanelHostingTheScaledLauncherReportsADenserScreen() {
        let panel = LauncherPanel(size: NSSize(width: 400, height: 300))
        let plain = panel.backingScaleFactor
        #expect(panel.density == 1)
        panel.contentView = LauncherScale.host(Color.clear, factor: 1.25)
        #expect(panel.density == 1.25)
        // A whole number of drawn pixels to a layout point: 2.5 on a 2x screen is drawn at 5.
        let pixels = plain * 1.25 * LauncherScale.oversampling(pixelsPerPoint: plain * 1.25)
        #expect(panel.backingScaleFactor == pixels)
        #expect(abs(pixels - pixels.rounded()) < 0.001)
    }

    @Test(arguments: [(2.0, 1.0), (2.5, 2.0), (3.0, 1.0), (1.25, 4.0), (1.5, 2.0), (2.8, 2.0)])
    func drawingIsDenseEnoughForWholePixels(pixelsPerPoint: Double, times: Double) {
        #expect(Double(LauncherScale.oversampling(pixelsPerPoint: CGFloat(pixelsPerPoint))) == times)
    }

    @Test func aPanelAtUpstreamsSizeIsDrawnAsUpstreamDrawsIt() {
        let panel = LauncherPanel(size: NSSize(width: 400, height: 300))
        let plain = panel.backingScaleFactor
        panel.contentView = LauncherScale.host(Color.clear, factor: 1)
        #expect(panel.backingScaleFactor == plain)
    }

    @Test func anyOtherWindowIsLeftAlone() {
        let window = NSWindow(contentRect: NSRect(x: -4000, y: -4000, width: 400, height: 300), styleMask: [.borderless], backing: .buffered, defer: false)
        let plain = window.backingScaleFactor
        window.contentView = LauncherScale.host(Color.clear, factor: 1.25)
        #expect(window.backingScaleFactor == plain)
    }
}

/// Every place that makes, sizes or places the launcher panel goes through `LauncherScale`. Upstream adding a new
/// one would rebase cleanly and leave that path at upstream's size, so this reads the sources and fails instead.
@Suite("The fork's scale reaches every launcher panel")
nonisolated struct LauncherScaleGuardTests {
    private struct Rule {
        let needle: String
        let required: String
        var skipLinesContaining: [String] = []
        var allowedFiles: [String] = []
    }

    private static let rules = [
        Rule(needle: "LauncherView(model:", required: "LauncherScale.host(", allowedFiles: ["SearchBench.swift"]),
        Rule(needle: "resizeKeepingTop(to:", required: "LauncherScale.onScreen(", skipLinesContaining: ["func resizeKeepingTop"]),
        Rule(needle: "LauncherPanel(size:", required: "LauncherScale.onScreen(", allowedFiles: ["PickerPanel.swift"]),
        Rule(needle: "origin(in:", required: "LauncherScale.origin(", skipLinesContaining: ["func origin("], allowedFiles: ["PickerPanel.swift"]),
    ]

    @Test("No launcher panel is made, sized or placed around the scale")
    func everyPanelPathIsScaled() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let files = try #require(FileManager.default.enumerator(at: root.appending(path: "Sources/Floe"), includingPropertiesForKeys: nil))
        var guarded = [Int](repeating: 0, count: Self.rules.count)
        var offenders: [String] = []
        for case let file as URL in files where file.pathExtension == "swift" {
            let lines = try String(contentsOf: file, encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false)
            for (number, line) in lines.enumerated() {
                for (index, rule) in Self.rules.enumerated() where line.contains(rule.needle) {
                    if rule.skipLinesContaining.contains(where: { line.contains($0) }) || rule.allowedFiles.contains(file.lastPathComponent) { continue }
                    if line.contains(rule.required) {
                        guarded[index] += 1
                    } else {
                        offenders.append("\(file.lastPathComponent):\(number + 1) has \(rule.needle) without \(rule.required)")
                    }
                }
            }
        }
        #expect(offenders.isEmpty, "\(offenders.joined(separator: "; "))")
        for (index, rule) in Self.rules.enumerated() {
            #expect(guarded[index] > 0, "Nothing uses \(rule.needle) with \(rule.required) any more, so the scale may no longer be applied.")
        }
    }
}
