//
//  LauncherScale.swift
//  Project: Floe (mordechaih fork)
//
//  Licensed under the GNU AGPLv3

import AppKit
import SwiftUI
import ThawUI

/// Fork patch: draws the launcher panel larger than upstream lays it out.
///
/// The launcher's views keep upstream's sizes. The window is made `factor` times as large and the hosting view's
/// coordinates are stretched to fill it, so text, rows and spacing all grow together and no view has to know.
/// `defaults write org.thaw.floe launcherScale -float 1.4` changes the factor; it is read once at launch.
enum LauncherScale {
    static let defaultFactor: CGFloat = 1.25
    static let key = "launcherScale"

    static let factor: CGFloat = factor(stored: UserDefaults.standard.double(forKey: key))

    /// A stored value outside 0.75...2.5 (0 when the key is unset) falls back to the default.
    static func factor(stored: Double) -> CGFloat {
        (0.75...2.5).contains(stored) ? CGFloat(stored) : defaultFactor
    }

    /// The window size on screen for a size the launcher was laid out at.
    static func onScreen(_ size: NSSize, factor: CGFloat = factor) -> NSSize {
        NSSize(width: (size.width * factor).rounded(), height: (size.height * factor).rounded())
    }

    /// `LauncherPanelState.origin` for the enlarged window: the same spot on screen for the panel's middle,
    /// measured with the full-height window as it is on screen.
    static func origin(in visibleFrame: NSRect, panelSize: NSSize, fullWindow: NSSize, factor: CGFloat = factor) -> NSPoint {
        let top = visibleFrame.minY + visibleFrame.height * 0.62 + onScreen(fullWindow, factor: factor).height / 2
        return NSPoint(x: visibleFrame.midX - panelSize.width / 2, y: top - panelSize.height)
    }

    /// The window's content view: `rootView` in Floe's theme and at the text size chosen in `settings`, laid out at
    /// upstream's size and drawn `factor` times as large.
    static func host<Content: View>(_ rootView: Content, settings: AppSettings = .shared, factor: CGFloat = factor) -> NSView {
        ScaledHost(content: NSHostingView(rootView: rootView.heldToTextSize(settings).thawTheme(.floe)), factor: factor)
    }

    /// How a window's content is hosted, in one line `--panel-snapshot` prints for fork/update.sh to check:
    /// the content view's class, the size the launcher asked for, the window's size, the content view's
    /// coordinate space, and how much of the window the hosted view covers.
    static func report(_ window: NSWindow, logical: NSSize, factor: CGFloat = factor) -> String {
        func text(_ size: NSSize) -> String { "\(Int(size.width.rounded()))x\(Int(size.height.rounded()))" }
        let host = window.contentView
        let hosted = host?.subviews.first
        let covers = hosted.map { $0.convert($0.bounds, to: nil).size } ?? .zero
        let name = host.map { String(describing: type(of: $0)) } ?? "none"
        return "SCALE host=\(name) factor=\(factor) logical=\(text(logical)) window=\(text(window.frame.size)) "
            + "bounds=\(text(host?.bounds.size ?? .zero)) covers=\(text(covers))"
    }
}

/// Fills its window and gives its one subview a coordinate space `factor` times smaller than its frame.
final class ScaledHost: NSView {
    private let content: NSView
    private let factor: CGFloat

    init(content: NSView, factor: CGFloat) {
        self.content = content
        self.factor = factor
        super.init(frame: .zero)
        autoresizingMask = [.width, .height]
        addSubview(content)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        let logical = NSSize(width: frame.width / factor, height: frame.height / factor)
        if bounds.size != logical { setBoundsSize(logical) }
        if content.frame != bounds { content.frame = bounds }
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsLayout = true
    }
}
