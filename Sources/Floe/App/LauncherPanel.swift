//
//  LauncherPanel.swift
//  Project: Floe
//
//  Copyright (Floe) © 2026 René Jiménez
//  Licensed under the GNU AGPLv3

import AppKit

final class LauncherPanel: NSPanel {
    /// The floating, borderless, see-through window the launcher and the picker both draw their glass in.
    convenience init(size: NSSize) {
        self.init(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .floating
        isOpaque = false
        backgroundColor = .clear
        // See LauncherView.margin: the window's own shadow is square.
        hasShadow = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    override var canBecomeKey: Bool {
        true
    }

    /// Fork: how much larger than upstream's layout the panel's content is drawn (`LauncherScale`), 1 when it is not.
    var density: CGFloat = 1

    /// Fork: the screen's density times `density`, so text is drawn for the size it is shown at, not drawn at
    /// upstream's size and stretched, which leaves it soft; and denser again where that is not a whole number of
    /// pixels a point (`LauncherScale.oversampling`).
    override var backingScaleFactor: CGFloat {
        let pixelsPerPoint = super.backingScaleFactor * density
        return pixelsPerPoint * LauncherScale.oversampling(pixelsPerPoint: pixelsPerPoint)
    }
}
