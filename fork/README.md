# This fork

[thaw-app/Floe](https://github.com/thaw-app/Floe) with two changes: the launcher panel is drawn 1.25 times as large,
and every list row's icon is the size of the root list's.
Builds are published to this fork's own Sparkle feed, so the installed app updates itself as usual.

## The patch

Branch `mordy/scale` is the latest upstream release plus a few commits. The code is in
`Sources/Floe/Launcher/LauncherScale.swift`; the launcher's window and its off-screen snapshot go through it.
`LauncherPanel` also reports a denser screen, so text is drawn for the size it is shown at and stays sharp.

Change the factor without rebuilding (0.75 to 2.5, read at launch):

```sh
defaults write org.thaw.floe launcherScale -float 1.4
```

`Floe --pick` is left at upstream's size.

### Row icons

Upstream draws a row's icon at 24 pt in the root list and at 16 pt in an extension's list and the clipboard
history. Here those two draw it at 24 pt as well (`PanelRow.iconBox`), in `ExtensionListViews.swift` and
`ClipboardHistoryView.swift`; rows keep their height. At the default scale that is 30 pt on screen. Tinycast 0.22.0
draws 26 pt times its Interface Size, which is 31 pt at Larger.

The Actions menu, a grid's tiles and accessory icons are left at upstream's sizes.

Upstream draws a rounded tile behind every icon. In an extension's list a picture (an avatar, a file's icon, the Slack
extension's stack of faces) is drawn without it here, since the tile shows through wherever the picture is clear.
Symbols, tinted images and emoji keep the tile; `ListRow.isPicture` decides.

## Updates

`fork/update.sh` does the work; its header lists the options. When upstream publishes a release it rebases the
patch onto it, builds with the Bun that release pins, and publishes only if all of this passes:

- Floe's test suite, with the fork's own tests: a click on a button in the far corner of the enlarged panel, a
  scan that fails if any code makes, sizes or places the launcher panel without the scale, and one that fails if a
  list row's icon is back at upstream's size;
- the launcher, drawn off screen, is hosted by the patch and fills its enlarged window;
- the three extensions in `EXTENSIONS` render (one that also fails in the installed app is skipped);
- the same launcher and extension checks again on the signed archive, unpacked.

A failure that is about the patch puts an informational item in the feed, which the app shows in its update window,
and nothing is installed. Any other failure (network, keychain, GitHub) posts a notification and is tried again.

### When an update breaks

After a failure about the patch, the unattended job has Claude try a fix. It works in a checkout of its own
(`~/.floe-fork/autofix`), where it may edit files and run git, `swift build` and `swift test`, and nothing else: it
cannot push. The job then checks the result is the new release plus commits, runs the fork's own tests on it, pushes
it as `autofix/<release>-<commit>` and opens a pull request on this fork against `autofix-base/<release>-<commit>` (upstream's release,
there only so the pull request shows the whole patch). The notification and the app's update window link to it.

- **Merge the pull request to approve.** The next run takes its commits as the patch, builds and runs every check,
  and publishes only if they pass. Run `fork/update.sh` in the job's checkout to not wait for it.
- **Close it to reject,** and fix the patch by hand on `mordy/scale`.

One fix is tried per release. Claude signs in with a token from `claude setup-token`, kept in the login keychain:

```sh
security add-generic-password -U -a "$USER" -s floe-fork-claude -w
```

Without that item it uses the `claude` command's own login, which expires. `FORK_AUTOFIX=0` in the job's environment
turns the fix attempt off; `FORK_AUTOFIX=1` turns it on for a run by hand.

The feed is `appcast.xml` on the `feed` release. Builds are releases named `<upstream>-mordy.<revision>`, with
`CFBundleVersion` `<upstream build>.<revision>`, so the next upstream build always counts as newer.

## Where things are

| What | Where |
| --- | --- |
| Working copy, where the patch is edited and pushed | wherever you cloned this |
| The unattended job's own checkout (not in `~/Documents`, which launchd may not read) | `~/.floe-fork/Floe` |
| The job, every 6 hours, `fork/update.sh --follow-origin` | `~/Library/LaunchAgents/com.mordechaih.floe-fork-update.plist` |
| Its output | `~/Library/Logs/floe-fork-update.log`, and `.build/fork/update-*.log` in its checkout |
| Sparkle's private key | login keychain, account `floe-mordy` |

After changing the patch: commit, push `mordy/scale`, then `fork/update.sh --rebuild` to publish it as the next
revision. The unattended checkout rebases and force-pushes the branch on each upstream release, so pull before editing.

## Undoing it

```sh
launchctl bootout gui/$(id -u)/com.mordechaih.floe-fork-update
rm ~/Library/LaunchAgents/com.mordechaih.floe-fork-update.plist
rm -rf ~/.floe-fork
brew reinstall --cask floe
```
