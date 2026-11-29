# ELEC3644_Diary

Kizuna App

For project setup, architecture, data flow, feature behavior, and verification,
see [DEVELOPER.md](./DEVELOPER.md).

## Build and iCloud setup

Open `Kizuna.xcodeproj`, select the **Kizuna** scheme, then run on an iOS simulator or device. The deployment target is iOS 26.0. The project uses bundle ID `com.kizuna.journal` and includes `Kizuna.entitlements` for the default CloudKit container `iCloud.com.kizuna.journal`.

CloudKit sync requires that this container be registered to your Apple Developer team and enabled for the app's App ID. In Signing & Capabilities, select your team and confirm the iCloud capability includes this container. If you use a different bundle ID or container, update the project build setting and entitlement to match. Run with an iCloud account signed in. CloudKit creates the `KizunaJournalEntry` record type and its fields in development after the first successful sync; deploy the schema to production before release.

Sync runs after local changes, when the app launches or returns to the foreground, and on an explicit **Sync Now** request. Deletions are retained as CloudKit tombstones so they propagate to other devices. The Wi-Fi-only option defers sync while the device is on cellular or offline. Sync errors and the actual last successful sync time appear in Settings.

## On-device writing suggestions

Writing suggestions use Apple's Foundation Models framework on supported iOS 26 devices. The app does not send journal text to a server and does not fall back to a hosted model. Suggestions are unavailable when Apple Intelligence is unsupported, disabled, or not ready; the app displays the reason.

Photo quality, auto-backup, and Clear Cache remain explicitly marked as previews. Entry count and media size reflect saved entries and attached photos, drawings, and voice memos.

## iPhone 17 Pro layout and accessibility

The SwiftUI previews use a 402 × 874 point iPhone 17 Pro layout. The tab bar now occupies a bottom safe-area inset, so Home, Calendar, Timeline, and Search content scroll above it rather than underneath it. The editor attachment rail also uses a keyboard-aware safe-area inset; its controls have larger hit targets and remain horizontally scrollable.

The layout pass addressed these issues:

- The floating tab bar covered the last Home, Calendar, Timeline, and Search rows. The bar now reserves its own safe-area space.
- Calendar date cells and multi-day bands were cramped near the bottom of the screen. Date cells keep a 44-point minimum target, the explanatory legend wraps, and range bands remain behind their dates.
- Memory cards used fixed-width previews and could compress text. Photo/drawing previews now scale with their container, and accessibility text sizes switch memory shelves to a vertical layout.
- The editor attachment controls were crowded and could be obscured by the keyboard. The attachment rail now sits above the keyboard, has minimum-size controls, and the date/tag fields adapt to larger text.
- Accessibility preferences were stored but did not change rendering. Larger Text sets a larger minimum dynamic type size, Reduce Motion disables app animations, and High Contrast strengthens surfaces while respecting the system contrast preference.

Home, Calendar, Timeline, Search, Add Entry, Entry Detail, Export, Location, Music, Settings, Assist, and Drawing include iPhone 17 Pro previews. Add Entry also has a dark-mode AX3 preview.

## Assist, drawings, and links

Assist generates structured Apple Foundation Models output when the user taps **Generate suggestions**, including a range recap, title, existing mood, two tags, and three reflection questions adapted to the entry's mood and word count. Each suggestion is explicitly accepted or dismissed; model availability and the on-device processing requirement are shown before generation. NLTagger provides an optional mood suggestion that never changes the entry without a tap.

Drawings are optional entry data. They are stored locally, synchronized as a CloudKit asset, shown in entry cards and detail, and rendered in PDF exports. Text and Markdown exports state when an attached drawing is omitted. Cancel leaves the saved drawing unchanged.

HTTP and HTTPS links are detected in pasted or typed text and displayed as tappable attributed text. Opening requires a tap. Markdown exports preserve links as `[text](url)`; plain-text exports retain the URL, and PDF exports add link annotations. The editor validates link schemes before opening.

Photo quality, auto-backup, and Clear Cache are the only storage controls labeled as previews.
