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

<img width="590" height="1278" alt="Screenshot 2026-11-30 at 02 50 44" src="https://github.com/user-attachments/assets/dc021eab-64d6-4cb2-83df-320e9325c529" />
<img width="590" height="1278" alt="Screenshot 2026-11-30 at 03 15 28" src="https://github.com/user-attachments/assets/0115d7ee-3b19-4eb8-b2c8-dd60edfb7876" />
<img width="590" height="1278" alt="Screenshot 2026-11-30 at 02 52 43" src="https://github.com/user-attachments/assets/3ba96067-e51d-4862-8795-18859d3266f5" />
<img width="590" height="1278" alt="Screenshot 2026-11-30 at 02 56 44" src="https://github.com/user-attachments/assets/096a369c-73ae-4a9d-90b4-38108bbc0222" />
<img width="590" height="1278" alt="Screenshot 2026-11-30 at 02 57 46" src="https://github.com/user-attachments/assets/07422606-7820-4735-845a-7a7903a0e7cc" />
<img width="590" height="1278" alt="Screenshot 2026-11-30 at 02 58 53" src="https://github.com/user-attachments/assets/e1a87d24-cf2b-491f-88a9-cae269500af1" />
<img width="590" height="1278" alt="Screenshot 2026-11-30 at 02 59 52" src="https://github.com/user-attachments/assets/98b42cf2-d667-4cce-831e-9b85df431881" />
<img width="590" height="1278" alt="Screenshot 2026-11-30 at 03 02 28" src="https://github.com/user-attachments/assets/4427d523-f505-4582-a019-f0f90b40befe" />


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
