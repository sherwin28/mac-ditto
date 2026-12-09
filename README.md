# MacDitto

> Language: English · [简体中文](README.zh-CN.md)

A clipboard manager for macOS, modelled on [Ditto](https://github.com/sabrogden/Ditto) for Windows.

MacDitto keeps a history of everything you copy — text, rich text, HTML, images and files — and lets you paste any of it back into whatever app you were working in, with one keystroke.

Local first: no login, no cloud, no telemetry. History lives in a local JSON file.

![popup](docs/popup.png)

The full history browser — with the group tree in the sidebar — lives in the
main window (`⌘⇧M`):

![main window](docs/main-window.png)

---

## Building

Requirements: macOS 13+, Xcode's command line tools.

```bash
./build_app.sh          # debug build  -> build/MacDitto.app
./build_app.sh release  # release build
```

Then open `build/MacDitto.app` and move it to `/Applications`.

> **Note:** the build needs Xcode's Swift toolchain (not just Command Line Tools),
> because SwiftUI's `@State`/`@Observable` macros ship with Xcode's plugin set.
> The script sets `DEVELOPER_DIR` for you.

### The app icon

The icon is a clipboard with three history lines on it — the newest entry is
highlighted. It is drawn programmatically rather than hand-painted, so it
stays consistent at every size:

```bash
./Tools/make_icons.sh    # regenerates Resources/MacDitto.icns
```

The drawing code lives in `Tools/make_icon.swift`. The menu bar icon is
separate and much simpler, because it has to read at 18 points: it is drawn
at runtime by `Sources/MacDitto/UI/MenuBarIcon.swift` as a *template* image,
so macOS renders it black or white to match the menu bar.

### Accessibility permission

Global shortcuts are captured with a `CGEventTap`, which macOS only allows for
apps with **Accessibility** permission. On first launch MacDitto asks macOS
for it, which is what puts the app into the list:

**System Settings → Privacy & Security → Accessibility → MacDitto → Enable**

The popup itself can also be opened from the menu bar icon without any
permission.

If the permission is missing, the status bar menu shows a warning
("⚠︎ Accessibility permission needed") and the preferences show the same, so
the problem is visible without having to guess.

> **Why the permission can seem to "break" after an update**
>
> macOS binds an Accessibility grant to the app's *code signature
> requirement*. The default requirement for an ad-hoc signed app is
> `cdhash`-based, and the cdhash changes on every rebuild — so the grant is
> silently revoked and the global shortcuts stop working.
>
> `build_app.sh` therefore signs the app with an **identifier-based**
> requirement (`designated => identifier "com.macditto.app"`), which is
> stable across rebuilds. Grant Accessibility once and it keeps working.
>
> A stale grant left over from an older build can also stop the app from
> appearing in the Accessibility list at all, because macOS matches the list
> entries against the signature requirement. Clear it with:
>
> ```bash
> tccutil reset Accessibility com.macditto.app
> ```
>
> After that, launch MacDitto once so it asks for the permission again, then
> enable it in System Settings.

> **Why the app checks the event tap instead of `AXIsProcessTrusted()`**
>
> `AXIsProcessTrusted()` is inherited from a trusted parent process, so an
> app launched from a terminal that is itself trusted reports `true` even
> though macOS would not deliver any events to its event tap.
>
> The dependable signal is the tap itself: macOS refuses to create an event
> tap for an app without the Accessibility permission, so the tap coming up
> means the shortcuts will work. The status command reports it:
>
> ```
> $ macditto-ctl status
> clips=12 visible=false tap=running shortcuts=working
> ```
>
> No synthetic key events are posted to test this — they would be handed to
> the active input method and could end up as text in the application the
> user is typing in.

### Changing the shortcuts

**Preferences → Keyboard**. Click a shortcut (or its *Record* button) and
press the new combination; it applies immediately, without restarting.
Press <kbd>Escape</kbd> while recording to cancel, *Clear* to remove a
shortcut entirely, and *Restore Defaults* to go back to the built-ins.

Combinations that macOS reserves — <kbd>⇧</kbd><kbd>⌘</kbd><kbd>5</kbd> for
screenshots, <kbd>⌘</kbd><kbd>Space</kbd> for Spotlight, <kbd>⌃</kbd><kbd>↑</kbd>
for Mission Control and others — are detected and refused, with the
conflicting system feature named.

### Start at login

**Preferences → General → Start at login**. The switch registers the app with
macOS through `SMAppService.mainApp`, so the entry appears in *System Settings
› General › Login Items* and can be turned off there as well.

Two details are worth knowing:

* The switch shows what macOS has **actually** recorded, not what the app
  remembers. If macOS refuses the change — an unsigned bundle, an app outside
  the *Applications* folder, or a login item the user has blocked in System
  Settings — the app says so instead of pretending it worked.
* macOS drops the login item whenever the app bundle is replaced, so a rebuild
  or a reinstall would otherwise silently stop the app from starting at login.
  MacDitto re-registers it on the next launch when the option is still on.

### Two-key sequences

Ditto can open the popup with two keys pressed in sequence, for example
<kbd>d</kbd> then <kbd>v</kbd>. This is **off by default** and can be enabled
in *Preferences → Keyboard → Two-Key Sequence*.

The first key of a sequence is only used to start the 350 ms timer — it is
**never swallowed**, so it keeps working normally in every other
application. Only the completing key is consumed.

### Known pitfalls that were fixed

* **A key that stops working.** The event tap swallowed the key-down of a
  matched shortcut but let the key-up through, so the rest of the system
  believed the key was still held down. The tap now swallows both halves of
  the pair.
* **A letter becoming unusable.** The two-key sequence used to swallow the
  first key, which made <kbd>d</kbd> dead in every other application while
  MacDitto was running.
* **Shortcuts silently not firing.** The event tap now reports explicitly
  when the Accessibility permission is missing, and the app polls for the
  permission and starts the tap as soon as it is granted — no restart
  needed.

---

## Languages

The app ships with **Simplified Chinese** as its default language, with
English as an alternative. Switch between them in
**Preferences → General → Language**; the change applies immediately, without
restarting.

All menus, windows, dialogs and conflict messages are translated, including
the status bar menu and the right-click context menu.

Translations live in Swift tables rather than `.strings` files so they are
type-checked:

| File | Contents |
|---|---|
| `Sources/MacDitto/Core/Localization.swift` | The lookup helper and the English strings (also the fallback) |
| `Sources/MacDitto/Core/Localization+zh-Hans.swift` | The Simplified Chinese strings |

Look a string up with `L("menu.paste")`, and substitute placeholders with
`L("general.maximumNumberOfClips", 500)`. A key with no translation falls
back to English, so a missing entry never leaves the UI blank.

## Usage

| Action | Shortcut |
|---|---|
| Open the clipboard popup | `⌘⇧V` (default) or the menu bar icon |
| Open the main history window | `⌘⇧M` |
| Toggle star on the selected clip | `⌘⇧F` |
| Paste the selected clip | `⏎` |
| Paste as plain text | `⇧⏎` |
| Paste the 1st–10th clip | `⌃1` … `⌃0` |
| Move the selection | `↑` / `↓` |
| View the full description | `F3` |
| Toggle the group view | `⌃G` |
| Go to the parent group | `⌫` |
| Cut / copy / paste clips between groups | `⌃X` / `⌃C` / `⌃V` |
| Paste copy buffer 1–3 | `⌥⌘1` … `⌥⌘3` |
| Copy the current selection to buffer 1–3 | `⌥⇧⌘1` … `⌥⇧⌘3` |
| Close the popup | `⎋` |

Within the popup, type to search the history as you type.

### Command line

The bundle ships a `macditto-ctl` helper for scripting:

The helper is built next to the app as `build/macditto-ctl` (it lives outside
the bundle so the app's signature stays stable):

```bash
macditto-ctl popup              # open the popup
macditto-ctl hide               # close it
macditto-ctl toggle             # toggle the popup
macditto-ctl mainwindow         # open the main history window
macditto-ctl status             # print the current state
macditto-ctl quit               # quit MacDitto

macditto-ctl newgroup Work      # create a group
macditto-ctl newgroup Projects Work   # …nested under "Work"
macditto-ctl entergroup Work    # browse inside a group
macditto-ctl moveclip 0 Work    # move clip #0 into a group
macditto-ctl paste 0            # paste clip #0
macditto-ctl pastetext 0        # put clip #0 on the pasteboard only

macditto-ctl loginitem          # report the login item state
macditto-ctl loginitem on       # start MacDitto at login
macditto-ctl loginitem off      # do not start MacDitto at login
```

Ditto's own CLI supports `/Open`, `/Close`, `/Exit`, `/Connect`,
`/Disconnect`, `/PlainTextPaste`, `/Edit:<id>` and `/Paste:<id>`; MacDitto's
channel uses the equivalent lowercase names.

---

## Feature mapping to Ditto

The feature set was derived directly from the upstream Ditto source
(`src/Options.cpp`, `src/ActionEnums.h`, `src/Accels.cpp`, `CP_Main.rc`) and
the [project wiki](https://github.com/sabrogden/Ditto/wiki). Defaults match
Ditto's where a macOS equivalent exists.

### Implemented

| Ditto feature | MacDitto | Notes |
|---|---|---|
| Clipboard history | ✅ | Text, RTF, HTML, PNG images, file URLs |
| Quick Paste popup | ✅ | Floating panel at the cursor, multi-column grid |
| Search as you type | ✅ | Description / full-text / regex / wildcard modes |
| First-ten hot keys | ✅ | `⌃1`–`⌃0`, with numbers shown next to the first ten rows |
| Sticky clips | ✅ | "Make Top Sticky Clip" / "Make Last Sticky Clip" / "Replace Top Sticky Clip" |
| Never Auto Delete | ✅ | Under *Quick Properties* |
| Clip Order | ✅ | Move To Top / Up / Down / To Last |
| Special Paste | ✅ | All of Ditto's transformations — see below |
| View Full Description | ✅ | `F3`, renders as Text / RTF / HTML / Image |
| Edit Clip | ✅ | Edit the text before pasting |
| Groups | ✅ | Nested group hierarchy, group tree sidebar, `New Group`, `Move to Group`, `Enter Group`, `Backspace` to go to the parent |
| Internal clip clipboard | ✅ | `⌃X` / `⌃C` / `⌃V` move clips between groups without touching the system clipboard, as in Ditto |
| Compare | ✅ | Two-clip diff: *Select Left Text*, *Select Right Text And Compare Against Left*, *Compare*. Diff is computed in-process rather than by launching an external diff app |
| Copy Buffers | ✅ | Three buffers, each with its own paste and copy hot key. Captures the frontmost app's selection while preserving the clipboard |
| Exclude clips by regular expressions | ✅ | Regex + app-name pairs, the Ditto mechanism for keeping passwords out |
| Per-app include/exclude lists | ✅ | `CopyAppInclude` / `CopyAppExclude` |
| Max entries / expired entries | ✅ | `MaxEntries` (500), `ExpiredEntries` (5) |
| Allow duplicates | ✅ | Off by default, matching Ditto |
| Show thumbnails | ✅ | On by default, like Ditto |
| Lines per row | ✅ | 1–4 (Ditto allows 1–5) |
| Transparency | ✅ | 5–40% |
| Positioning (at caret / centred) | ✅ | Ditto's `POS_AT_CARET` equivalent |
| Always on top | ✅ | |
| Delete all non-used clips | ✅ | |
| Import / export to text file | ✅ | |
| QR code export | ✅ | Generated **locally** — the clipboard contents never leave the machine |
| Google Translate / Web Search export | ✅ | |
| Start at login | ✅ | Registered with macOS as a login item (`SMAppService`), so it shows up in *System Settings › General › Login Items* |
| Command line control | ✅ | `macditto-ctl` |
| Local history database | ✅ | JSON in Application Support (Ditto uses SQLite) |

### Special Paste transformations

All of Ditto's `Special Paste` entries are implemented:

Plain Text Only · UPPER CASE · lower case · Capitalize Case · Sentence case ·
Invert Case · Trim White Space · Posixify/Paths · CamelCase · Ascii Text Only ·
Remove Line Feeds · Paste + One Line Feed · Paste + Two Line Feeds ·
Paste + Current Time · Typoglycemia · Slugify · Paste new Guid ·
Paste, Don't Change Clip Order

### Deliberately different from Ditto

These are places where macOS requires a different approach, or where the
upstream behaviour does not carry over:

| Ditto | MacDitto | Why |
|---|---|---|
| Global hotkey `Ctrl+`` | `⌘⇧V` | `Ctrl+`` is not a macOS shortcut; `⌘⇧V` is free. Ditto also has `DittoHotKey2`/`DittoHotKey3` slots, which are exposed as separate shortcuts here. |
| Two-key sequences | Not enabled by default | Ditto's own wiki says its built-in hotkeys cannot express sequences and points users at AutoHotKey. A `d,v` sequence *is* implemented (`DoubleKeySequence`, 350 ms window, matching Ditto's `doubleKeyStrokeTimeout`) but left off since it would swallow ordinary typing. |
| "Favourites" | Star | **Ditto has no favourites feature.** Its equivalents are sticky clips and "Never Auto Delete", both of which are implemented. The star is an extra convenience, not a Ditto feature. |
| Password protection | Regex exclusion list | Ditto has no built-in password detector — it excludes clips by regular expression matched against the source process. That mechanism is implemented faithfully. |
| Compare launches an external diff app | Diff computed in-process | Ditto writes both clips to temp files and starts a configured diff application. MacDitto renders the diff itself, so it works without extra software installed. |
| QR code via a web service | Generated locally | Ditto sends the clip text to a QR web service. MacDitto generates the code on-device so clipboard contents never leave the machine. |
| Copy buffer hot keys `Ctrl+`` / `Ctrl+Shift+`` | `⌥⌘1`–`⌥⌘3` | `Ctrl+`` is taken by Ditto's own popup hotkey on Windows; on macOS `⌥⌘1`–`3` avoids clashing with system shortcuts. |
| SQLite database | JSON file | Avoids a native dependency; the on-disk format is not compatible with Ditto's. |
| Tray icon | Menu bar icon | macOS equivalent. |

### Not yet ported

- **"Send To" friends** — Ditto's LAN file-sharing feature (TCP, port 23443,
  up to 15 friends). It has no macOS equivalent and is of little use today.
- **Group hotkeys** — Ditto can bind a hotkey to a group, either to jump to
  it or to open Ditto directly inside it.
- **Per-app paste/copy/cut strings** — Ditto lets you override the keystroke
  used to paste for individual applications (`PasteStrings`, `CopyStrings`,
  `CutStrings` in the registry).
- **Paste scripts / add-ins** — Ditto's scriptable paste actions.

---

## Architecture

```
Sources/
  MacDitto/
    AppDelegate.swift          app lifecycle, hotkeys, capture filters
    MacDittoApp.swift          SwiftUI entry point
    Core/
      Clip.swift               the clipboard entry model
      ClipboardMonitor.swift   pasteboard polling and format detection
      ClipStore.swift          history, groups, ordering, persistence
      Group.swift              the group model and tree
      Options.swift            all settings, with Ditto's defaults
      PasteEngine.swift        writes to the pasteboard, sends ⌘V
      CopyBuffer.swift         Ditto's three secondary copy buffers
      ExclusionRules.swift     Ditto's regex-based clip exclusion
      QRCodeGenerator.swift    local QR encoding (versions 1–10, level M)
      CommandChannel.swift     local socket for CLI control
    Hotkeys/
      GlobalHotKeyManager.swift  CGEventTap-based global shortcuts
      DoubleKeySequence.swift    Ditto-style two-key sequences
    SpecialPaste/
      SpecialPaste.swift      all text transformations
    UI/
      QuickPasteView.swift    the popup: search, grid, cells
      PopupWindowController.swift  floating panel positioning
      ClipContextMenu.swift   the right-click menu
      ClipDetailView.swift    full description + clip editor
      CompareView.swift       two-clip diff
      QRCodeView.swift        the QR code window
      MainWindowController.swift  history browser + group tree
      PreferencesView.swift   settings
  macditto-ctl/
    main.swift                the command line client
```

### How capture works

macOS has no public clipboard-change notification, so `ClipboardMonitor`
polls `NSPasteboard.changeCount` every 350 ms and reads the payload when it
changes. Files are detected first, then images, then rich text/HTML/plain
text — mirroring Ditto's multi-format capture.

### How paste works

Like Ditto, the selected item is written to the system pasteboard and the
paste keystroke (`⌘V` on macOS) is sent to the app that had focus when the
popup was summoned. The target app is captured before the popup takes focus.

The pasteboard always carries a plain-text form of the clip, because that is
the form most applications ask for. This matters for rich text: a copy from a
web page or from an Electron app brings HTML and plain text but no RTF, and
pasting the missing RTF would leave the pasteboard without any text — the
target app would then paste nothing at all. Such a clip falls back to its
plain text (or its HTML, stripped of tags).

Image clips are stored as PNG and published as PNG plus a *converted* TIFF;
handing PNG bytes to an application that asks for TIFF would show a broken
image.

MacDitto's own write is not captured again by the clipboard monitor, so
pasting a clip does not duplicate it. The clip that was just used does move
to the top of the history — the list reads "most recently used first", the
way Ditto orders it. *Special Paste → Paste, Don't Change Clip Order* uses
the entry without moving it.

---

## Data locations

| What | Where |
|---|---|
| History | `~/Library/Application Support/MacDitto/ditto-history.json` |
| Settings | `UserDefaults` for `com.macditto.app` |

Set `MACDITTO_DATA_DIR` to override the data directory — useful for portable
installs:

```bash
MACDITTO_DATA_DIR=~/Documents/MacDitto ./MacDitto.app/Contents/MacOS/MacDitto
```

---

## Licence

MacDitto is modelled on [Ditto](https://github.com/sabrogden/Ditto), which is
licensed under the GPL-3.0. This is an independent reimplementation.
