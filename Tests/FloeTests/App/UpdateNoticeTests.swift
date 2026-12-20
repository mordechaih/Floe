//
//  UpdateNoticeTests.swift
//  Project: Floe (mordechaih fork)
//
//  Licensed under the GNU AGPLv3

@testable import Floe
import Foundation
import Testing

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
