//
//  UpdateNotice.swift
//  Project: Floe (mordechaih fork)
//
//  Licensed under the GNU AGPLv3

import Observation
import Sparkle
import SwiftUI
import ThawUI

/// Fork patch: an update that is waiting shows as a button in the root list's bottom bar.
///
/// Upstream only renames an item in the status menu. With automatic downloads on, Sparkle installs a downloaded
/// update when Floe quits, and a launcher that stays running rarely does. Here Floe takes the install over: Sparkle
/// hands it the block that installs and relaunches, and the button runs it.
///
/// Everything is in this file but one line in `RootView`, so a rebase onto a new upstream release has little to
/// trip over. The words are upstream's own ("Update to 1.2.0…"), so the String Catalog is left alone.
@Observable
final class UpdateNotice {
    static let shared = UpdateNotice()

    /// What the button would do.
    enum Offer: Equatable {
        /// The update is downloaded: install it and relaunch, with no window.
        case install(version: String)
        /// Sparkle found something it has not shown yet (an update to download, or a note from the fork's feed):
        /// bring its window forward.
        case show(version: String)

        var version: String {
            switch self {
            case let .install(version), let .show(version): version
            }
        }
    }

    /// The version Sparkle has downloaded and would install when Floe quits.
    private(set) var readyVersion: String?

    @ObservationIgnored
    private var installAndRelaunch: (() -> Void)?

    func updateIsReady(version: String, install: @escaping () -> Void) {
        installAndRelaunch = install
        readyVersion = version
    }

    /// Installs the downloaded update and relaunches Floe. Sparkle lets the block run again if quitting is cancelled.
    func install() {
        installAndRelaunch?()
    }

    /// A downloaded update comes first: it needs nothing more from Sparkle's window.
    static func offer(readyVersion: String?, pendingVersion: String?) -> Offer? {
        if let readyVersion, !readyVersion.isEmpty {
            return .install(version: readyVersion)
        }
        if let pendingVersion, !pendingVersion.isEmpty {
            return .show(version: pendingVersion)
        }
        return nil
    }
}

extension UpdatesManager {
    /// Sparkle calls this once an automatic download is ready. Answering true keeps the update for the button,
    /// and Sparkle still installs it if Floe quits first.
    @objc(updater:willInstallUpdateOnQuit:immediateInstallationBlock:)
    func updater(_: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem, immediateInstallationBlock install: @escaping () -> Void) -> Bool {
        UpdateNotice.shared.updateIsReady(version: item.displayVersionString, install: install)
        return true
    }
}

/// The button, next to the gear. It draws nothing while no update is waiting.
struct UpdateNoticeButton: View {
    let model: LauncherModel

    var body: some View {
        if let offer = UpdateNotice.offer(readyVersion: UpdateNotice.shared.readyVersion, pendingVersion: UpdatesManager.shared.pendingUpdateVersion) {
            Button {
                model.panelHost.hidePanel()
                switch offer {
                case .install: UpdateNotice.shared.install()
                case .show: UpdatesManager.shared.checkForUpdates()
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.down.circle.fill")
                        .foregroundStyle(.tint)
                    Text(verbatim: UpdateText.menuTitle(pendingVersion: offer.version))
                }
                .padding(.horizontal, 5)
            }
        }
    }
}
