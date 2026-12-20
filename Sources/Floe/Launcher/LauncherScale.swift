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
/// The launcher's views keep upstream's sizes. The window is made `factor` times as large and the hosted view is
/// scaled up to fill it, so text, rows and spacing all grow together and no view has to know.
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
        let host = ScaledHost(factor: factor)
        let hosting = NSHostingView(rootView: ScaledRoot(content: rootView, factor: factor, host: host).heldToTextSize(settings).thawTheme(.floe))
        // The window's size is the launcher's to set; the hosted view fills whatever it is given.
        hosting.sizingOptions = []
        host.embed(hosting)
        return host
    }

    /// How a window's content is hosted, in one line `--panel-snapshot` prints for fork/update.sh to check:
    /// the content view's class, the size the launcher asked for, the window's size, the size the launcher
    /// was laid out at before scaling (`bounds`), and how much of the window the hosted view covers.
    static func report(_ window: NSWindow, logical: NSSize) -> String {
        func text(_ size: NSSize) -> String { "\(Int(size.width.rounded()))x\(Int(size.height.rounded()))" }
        let host = window.contentView as? ScaledHost
        let name = window.contentView.map { String(describing: type(of: $0)) } ?? "none"
        let covers = host?.subviews.first?.frame.size ?? .zero
        return "SCALE host=\(name) factor=\(host?.factor ?? 0) logical=\(text(logical)) window=\(text(window.frame.size)) "
            + "bounds=\(text(host?.laidOut ?? .zero)) covers=\(text(covers))"
    }
}

/// Lays the launcher out in a space `factor` times smaller than the window and scales it up to fill it. The scale is
/// SwiftUI's own, so clicks and hovers land on the control drawn under the pointer.
private struct ScaledRoot<Content: View>: View {
    let content: Content
    let factor: CGFloat
    weak var host: ScaledHost?

    var body: some View {
        GeometryReader { proxy in
            let logical = CGSize(width: proxy.size.width / factor, height: proxy.size.height / factor)
            content
                .frame(width: logical.width, height: logical.height)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { host?.laidOut = $0 }
                .scaleEffect(factor, anchor: .topLeading)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
    }
}

/// Fills its window with the hosted launcher, and remembers the size the launcher was laid out at.
final class ScaledHost: NSView {
    let factor: CGFloat
    /// The size SwiftUI gave the launcher before scaling it: the window's size over the factor when the patch works.
    var laidOut = CGSize.zero

    init(factor: CGFloat) {
        self.factor = factor
        super.init(frame: .zero)
        autoresizingMask = [.width, .height]
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// The panel is told the scale before SwiftUI asks it how dense to draw.
    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        (newWindow as? LauncherPanel)?.density = factor
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window is LauncherPanel else { return }
        subviews.forEach { $0.viewDidChangeBackingProperties() }
    }

    func embed(_ content: NSView) {
        content.frame = bounds
        content.autoresizingMask = [.width, .height]
        addSubview(content)
    }
}
