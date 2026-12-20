//
//  LauncherScaleClickTests.swift
//  Project: Floe (mordechaih fork)
//
//  Licensed under the GNU AGPLv3

import AppKit
@testable import Floe
import SwiftUI
import Testing

/// A click on the enlarged panel reaches the SwiftUI control drawn under it, wherever in the window it is.
@MainActor
struct LauncherScaleClickTests {
    private final class Clicks: ObservableObject { var count = 0 }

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

    @Test(arguments: [1.0, 1.25, 2.0])
    func aButtonInTheFarCornerTakesAClickThere(factor: Double) {
        let clicks = Clicks()
        let logical = NSSize(width: 400, height: 300)
        let size = LauncherScale.onScreen(logical, factor: factor)
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: -4000, y: -4000), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        // A 60 by 40 button in the top right corner, as a list's dropdown is.
        let content = VStack {
            HStack {
                Spacer()
                Button { clicks.count += 1 } label: { Color.red.frame(width: 60, height: 40) }.buttonStyle(.plain)
            }
            Spacer()
        }
        .frame(width: logical.width, height: logical.height)
        window.contentView = LauncherScale.host(content, factor: factor)
        window.orderFrontRegardless()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        // The middle of the button, in window coordinates (origin bottom left).
        click(window, at: NSPoint(x: size.width - 30 * factor, y: size.height - 20 * factor))
        #expect(clicks.count == 1, "factor \(factor)")
        window.orderOut(nil)
    }
}
