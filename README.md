# Quickspace

Quickspace is a native macOS menu bar launcher for apps, emoji, documents, System Settings, and browser tabs. It runs locally and has no account, analytics, or runtime dependencies.

## Run it on your Mac

You need macOS 14.4 or later and Xcode 15.3 or later (the Command Line Tools are enough). If `swift` isn't installed, run `xcode-select --install` first.

```sh
bash scripts/package-app.sh
open dist/Quickspace.app
```

For regular use, move `Quickspace.app` into Applications. Launch it once to add the lightning bolt to your menu bar. If you want it to start at login, add it in **System Settings → General → Login Items & Extensions**.

When updating, quit Quickspace from its menu bar icon before opening the new build. If you installed it in Applications, replace that copy and open it there.

Quickspace tries to register **⌘ Space** when it starts. To use it, turn off **Show Spotlight search** under **System Settings → Keyboard → Keyboard Shortcuts → Spotlight**, then relaunch Quickspace. To keep Spotlight's shortcut, use **⌥⌘ Space** or choose **Open Quickspace** from the menu bar. If another launcher already owns a shortcut, free it there or use the menu bar.

## Use the launcher

- **Emoji:** Type `:tada` or choose **Emoji**. Press Return to paste into the app you came from, or ⌥ Return to copy without pasting. Quickspace keeps the selected emoji on the clipboard, replacing the previous clipboard contents. Your recent emoji appear first in Emoji mode.
- **Apps:** Type a name like `TextEdit` and press Return. Quickspace checks the system, shared, and home Applications folders, and includes Finder.
- **Docs:** Type `docs budget` or choose **Docs**. Quickspace matches filenames of common document types in your home folder's Spotlight index. Use **Search Google Drive** to search Drive in your browser instead. Quickspace sends the search text to Drive only if you choose that row. It does not read your Drive account.
- **Settings:** Type `display settings` and press Return to open **System Settings → Displays**. Search by pane name or by a term like `screen resolution`, `dark mode`, or `audio output`. Choose **Settings** or type `settings ` before your search to see only settings panes. Opening System Settings doesn't require Accessibility permission.
- **Browser:** Type `new tab` and run **New Browser Tab**. Quickspace switches to your default browser and sends ⌘T. If the browser was closed, it may also open its normal startup window.

- **Pinned apps:** Select an app and press ⌘P (or right-click it and choose **Pin to Quickspace**) to pin it. Pinned apps appear as icons at the right of the search field, each labeled ⌘1 through ⌘9 in the order you pinned them. While Quickspace is open, press ⌘1–⌘9 or click an icon to open that app. Press ⌘P on a pinned app to unpin it; later pins move up a slot. You can pin up to nine apps, and pins are remembered between launches.

Use the arrow keys to select a result, Return to run it, and Escape to close. You can also double-click a result.

For direct emoji paste and **New Browser Tab**, choose **Enable Accessibility…** in the Quickspace menu, then enable Quickspace in System Settings. If it isn't listed, use the plus button to add the copy of the app you opened. You can still copy emoji, search documents, and open apps without that permission. The app builds with a local ad hoc signature; if macOS stops accepting the grant after a rebuild, remove the old entry and add the current app again.

## Verify

Run `swift test` for the portable search, emoji catalog, and URL tests. On your Mac, verify the OS integration separately:

1. In TextEdit, open Quickspace with ⌥⌘ Space, select `:tada`, and press Return. The emoji should appear at the caret. Repeat with ⌥ Return: the document should stay unchanged until you paste.
2. With Spotlight's shortcut disabled, press ⌘ Space from TextEdit. The same panel should open; Escape should return to the original document.
3. Type `Calculator` and press Return. Calculator should open.
4. Put a file named `Quickspace Smoke Test.pdf` somewhere Spotlight indexes under your home folder. Search `docs quickspace smoke` and open the result. Select **Search Google Drive** separately to confirm the query reaches Drive.
5. In your default browser, run `new tab` and check that the tab count increases by one and the new tab is active.
6. With System Settings closed or on a different pane, search `display settings` and press Return. Check that System Settings opens to **Displays**. Then choose Quickspace's **Settings** filter and search `audio output`. Opening **Sound** should switch to that pane.

7. Search `Calculator` and press ⌘P, then search `TextEdit` and press ⌘P. Check that both icons appear at the right of the search field labeled ⌘1 and ⌘2. Close and reopen Quickspace, then press ⌘2: TextEdit should open. Press ⌘P on a pinned app to unpin it and confirm the remaining icon moves to ⌘1.

The emoji catalog contains the fully qualified sequences from [Unicode Emoji 15.1](https://raw.githubusercontent.com/unicode-org/unicodetools/main/unicodetools/data/emoji/15.1/emoji-test.txt) and ships with the Unicode license. To regenerate it, run:

```sh
python3 scripts/generate-emoji.py /path/to/emoji-test.txt Sources/QuickspaceCore/Resources/emoji.tsv
```
