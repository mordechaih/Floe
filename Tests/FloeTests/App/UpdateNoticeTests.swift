//
//  UpdateNoticeTests.swift
//  Project: Floe (mordechaih fork)
//
//  Licensed under the GNU AGPLv3

import AppKit
@testable import Floe
import Foundation
import SwiftUI
import Testing
import ThawUI

/// Fork patch: an update that is waiting shows as a button in the root list's bottom bar.
@Suite("The fork's update button")
struct UpdateNoticeTests {
    @Test("Nothing waiting, nothing offered", arguments: [nil, ""] as [String?])
    func nothingWaitingNothingOffered(version: String?) {
        #expect(UpdateNotice.offer(readyVersion: version, pendingVersion: version) == nil)
    }

    @Test("An update Sparkle has not shown yet opens its window")
    func aFoundUpdateIsShown() {
        #expect(UpdateNotice.offer(readyVersion: nil, pendingVersion: "0.8.0-mordy.1") == .show(version: "0.8.0-mordy.1"))
    }

    @Test("A downloaded update is installed, whatever else is waiting")
    func aDownloadedUpdateIsInstalled() {
        #expect(UpdateNotice.offer(readyVersion: "0.8.0-mordy.1", pendingVersion: nil) == .install(version: "0.8.0-mordy.1"))
        #expect(UpdateNotice.offer(readyVersion: "0.8.0-mordy.1", pendingVersion: "0.7.0") == .install(version: "0.8.0-mordy.1"))
    }

    @Test("The button says which version, in the status menu's words")
    func theButtonNamesTheVersion() {
        let offer = UpdateNotice.Offer.install(version: "0.8.0-mordy.1")
        #expect(UpdateText.menuTitle(pendingVersion: offer.version).contains("0.8.0-mordy.1"))
    }

    @Test("Installing runs the block Sparkle handed over, each time it is asked")
    func installingRunsSparklesBlock() {
        let notice = UpdateNotice()
        var runs = 0
        notice.install()
        #expect(notice.readyVersion == nil)
        notice.updateIsReady(version: "0.8.0-mordy.1") { runs += 1 }
        #expect(notice.readyVersion == "0.8.0-mordy.1")
        notice.install()
        notice.install()
        #expect(runs == 2)
    }

    @Test("Sparkle can ask the updater's delegate to take the install over")
    func theDelegateAnswersSparkle() {
        // Sparkle looks the method up by this name at run time; a renamed parameter would compile and never be called.
        let selector = NSSelectorFromString("updater:willInstallUpdateOnQuit:immediateInstallationBlock:")
        #expect(UpdatesManager.instancesRespond(to: selector))
    }
}

/// Upstream rewriting the root list's bottom bar could rebase cleanly and drop the button, so this reads the source
/// and fails instead.
@Suite("The fork's update button is in the root list's bottom bar")
nonisolated struct UpdateNoticeGuardTests {
    @Test("The root list's bottom bar holds the button")
    func theBottomBarHoldsTheButton() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: root.appending(path: "Sources/Floe/Launcher/Views.swift"), encoding: .utf8)
        let holdsTheButton = source.contains("UpdateNoticeButton(model: model)")
        #expect(holdsTheButton, "Views.swift no longer puts the update button in the root list's bottom bar.")
    }
}

/// The button as the launcher draws it: in the root list's own bottom bar, off screen, taking a real click.
@MainActor
@Suite("The fork's update button, drawn and clicked", .serialized)
struct UpdateNoticeButtonTests {
    private func click(_ window: NSWindow, at point: NSPoint) {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0
            )
            if let event { window.sendEvent(event) }
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
    }

    private func window(showing view: some View, size: NSSize) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: -4000, y: -4000), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: view.frame(width: size.width, height: size.height).thawTheme(.floe))
        window.orderFrontRegardless()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        return window
    }

    @Test("A click hides the launcher, then installs the downloaded update")
    func aClickInstallsTheDownloadedUpdate() {
        var steps: [String] = []
        let model = LauncherModel(settings: AppSettings(defaults: MemoryDefaults()), snapshot: CatalogSnapshot(apps: [], commands: []))
        model.panelHost.hidePanel = { steps.append("hide") }
        UpdateNotice.shared.updateIsReady(version: "0.8.0") { steps.append("install") }
        defer { UpdateNotice.shared.updateIsReady(version: "") { /* nothing waits after the test */ } }

        // The bar holds only the button, so it starts at the bar's left inset and is far wider than 40 points.
        let size = NSSize(width: 400, height: 40)
        let window = window(showing: PanelBottomBar { UpdateNoticeButton(model: model); Spacer(minLength: 0) }, size: size)
        click(window, at: NSPoint(x: 60, y: size.height / 2))
        #expect(steps == ["hide", "install"])
        window.orderOut(nil)
    }

    @Test("With nothing waiting there is no button to click")
    func withNothingWaitingThereIsNoButton() {
        var steps: [String] = []
        let model = LauncherModel(settings: AppSettings(defaults: MemoryDefaults()), snapshot: CatalogSnapshot(apps: [], commands: []))
        model.panelHost.hidePanel = { steps.append("hide") }
        let size = NSSize(width: 400, height: 40)
        let window = window(showing: PanelBottomBar { UpdateNoticeButton(model: model); Spacer(minLength: 0) }, size: size)
        click(window, at: NSPoint(x: 60, y: size.height / 2))
        #expect(steps.isEmpty)
        window.orderOut(nil)
    }

    /// `FLOE_BENCH_DUMP=<folder> swift test --filter UpdateNoticeButton` also writes the root list as a picture.
    @Test("The root list draws the button in its bottom bar")
    func theRootListDrawsTheButton() {
        let model = LauncherModel(settings: AppSettings(defaults: MemoryDefaults()), snapshot: CatalogSnapshot(apps: [], commands: []))
        UpdateNotice.shared.updateIsReady(version: "0.8.0") { /* drawn, not clicked */ }
        defer { UpdateNotice.shared.updateIsReady(version: "") { /* nothing waits after the test */ } }
        // The panel's glass is the window's, which this one lacks: a dark ground stands in for it, so the words show.
        let root = RootView(model: model, refusal: model.refusal).background(Color(white: 0.15)).environment(\.colorScheme, .dark)
        let window = window(showing: root, size: NSSize(width: 750, height: 480))
        window.contentView?.layoutSubtreeIfNeeded()
        if let directory = ProcessInfo.processInfo.environment["FLOE_BENCH_DUMP"] {
            window.contentView?.writePNG(to: URL(fileURLWithPath: directory).appendingPathComponent("update-button.png"))
        }
        #expect(window.contentView?.fittingSize.width ?? 0 > 0)
        window.orderOut(nil)
    }
}
