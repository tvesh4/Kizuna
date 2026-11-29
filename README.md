Kizuna

Kizuna is an iOS journaling app built on one idea: journal in ranges, not days. A single entry can cover one day, a week, or an entire trip, and you can write as many entries per day as you like.

Features

Writing

Custom date range per entry (start ~ end, dd/mm/yy)
Seven moods, each tinting the editor
Tags, added by you and generated automatically on-device
Clickable web links (HTTP and HTTPS) in your text
Changes save instantly, so it is always safe to close the app

Attachments

Photos
Voice memos
Music from a set of bundled mood-matched loops
Location, chosen by search, map tap, or current position
Drawings with PencilKit
AR memory cards placed in a scanned room (physical iPhone only)

Browsing

Home with Today and Memories
Calendar where multi-day entries appear as continuous bands
Timeline of all entries
Search by text, tag, mood, and date

Sharing and suggestions

Export to Text, Markdown, or PDF with a live preview
Optional on-device writing suggestions (Assist)
Requirements
Xcode with the iOS 26 SDK
An iOS 26 simulator or device (iPhone 17 Pro is the primary target)
Run the app
Open Kizuna.xcodeproj.
Select the Kizuna scheme.
Choose an iPhone 17 Pro simulator or your signed device.
Build and run.

To build from Terminal:

sh
xcodebuild \
  -project Kizuna.xcodeproj \
  -scheme Kizuna \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  build
Writing suggestions (Assist)

Tap the sparkle button in the editor, then tap Generate suggestions. Assist offers a recap, a title, a mood, two tags, and three reflection questions. You accept or dismiss each one, and nothing changes in your entry until you accept.

Suggestions run entirely on-device with Apple's Foundation Models. Your journal text never leaves the phone, and there is no hosted fallback. Assist needs a supported iPhone with Apple Intelligence turned on. When it is unavailable, the app tells you why.

Settings

Settings cover appearance (dark mode, emotion colors), accessibility (larger text, reduced motion, high contrast), AI suggestions, and storage information (entry count and media size).

Preview only: Photo quality, Auto-backup, and Clear Cache are marked as previews and do not yet change app behavior.

Quick check
Create an entry, close the app, and reopen it. The entry should still be there.
Open the Calendar and confirm a multi-day entry shows as a continuous band.
Open Assist on an entry with text and generate suggestions on a supported device.
Export an entry as Markdown and as PDF.

Previews are sized for iPhone 17 Pro.

Notes
AR memory placement works only on a physical iPhone. The simulator shows an availability message instead.
The build currently shows one Swift concurrency warning in the location search code. Does not affect the build.
