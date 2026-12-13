# Changelog

All notable changes to Nexbyte are listed here, newest version first.
Each entry matches the notes published on the corresponding
[GitHub Release](https://github.com/pabitra-senpai/Nexbyte/releases) page.

A new section is added here only **after** its release has been published successfully,
using the real version number from the Releases page (see [docs/RELEASING.md](docs/RELEASING.md)).

---

## [1.1.228](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.228) - 2026-12-13

- Docs: remove the completed UI/UX checklist (#30)

---

## [1.1.227](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.227) - 2026-12-13

- The theme switch no longer flashes a half light, half dark frame

---

## [1.1.226](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.226) - 2026-12-13

- Search fields are read once by screen readers
- Settings shows the version once

---

## [1.1.225](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.225) - 2026-12-13

- Bottom bar shows the name of every tab
- One type scale and one corner scale across the app

---

## [1.1.224](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.224) - 2026-12-13

- Bottom navigation bar is now solid like the side bar
- Navigation bar color at launch follows the saved theme
- Link preview shows a loading placeholder

---

## [1.1.223](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.223) - 2026-12-13

- Settings: dividers and section labels line up with the row text
- Screen readers announce the active-downloads pill and the update chip once
- Selection bar in Library stays above the keyboard
- Smaller app: removed two unused fonts
- Error log buttons are clearer: "Copy and report on GitHub" / "Copy only"

---

## [1.1.222](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.222) - 2026-12-12

- Picking several items (files in Library, playlist videos, languages) now uses one check mark style everywhere.

---

## [1.1.221](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.221) - 2026-12-12

- Text fields now share one fill color, and the green of switches and "done" marks is readable in both light and dark themes.

---

## [1.1.220](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.220) - 2026-12-12

- Format, Welcome and the video player controls keep a comfortable width on tablets and in landscape.
- The Downloads list updates smoothly while files are downloading.

---

## [1.1.219](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.219) - 2026-12-11

- Small buttons on Home and Downloads are easier to tap.
- "Remove animations" on your phone now also stops the app's remaining animations.
- The button on an empty Downloads screen now says "Go to Home".

---

## [1.1.218](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.218) - 2026-12-11

- With large text, the Library selection bar, the download speed card, the site chips, the More sites list and the Settings header no longer overflow or get cut off.

---

## [1.1.217](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.217) - 2026-12-10

- Improved: you can keep using the app while an update downloads
- Fixed: the update screen now scrolls on small screens and in landscape

---

## [1.1.216](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.216) - 2026-12-10

- Fixed: player seek bar and buttons are visible in the light theme
- Fixed: the keyboard no longer covers popups such as File name and Select a range
- Fixed: a playlist downloaded as audio now says tracks instead of videos

---

## [1.1.215](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.215) - 2026-12-08

- Improved: Downloads uses solid iOS-style cards, bigger pictures and a thin progress bar under each title
- Improved: finished downloads keep their picture and show a small green check
- Improved: Cancel all is shown in red, and the round buttons on download rows are filled
- Improved: Library rows have bigger square pictures, and the filter chips sit in one scrolling row

---

## [1.1.214](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.214) - 2026-12-08

- Improved: Home and Settings follow the iOS look more closely (thin borders, softer chips and search field)
- Improved: the active downloads tag on Home shows a small green dot
- Improved: recent files on Home have taller pictures
- Improved: thinner progress bars and a soft light at the top of the dark background
- Improved: the navigation bar icons are brighter in the dark theme

---

## [1.1.213](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.213) - 2026-12-08

- Improved: Settings rows are now compact iOS-style rows (plain icon, one-line title, hairline dividers, no cramped wrapping)
- Improved: larger iOS-style screen titles on Home, Downloads, Library and Settings
- Improved: thinner card borders and lighter section labels

---

## [1.1.212](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.212) - 2026-12-08

- Improved: new iOS-style look. Cards, chips, fields and the Library use iOS system greys, with the same layout as before
- Improved: switches look and move like iOS switches (white knob, green when on)
- Improved: text now uses the Inter font, closer to the iOS system font
- Improved: light theme uses the iOS grouped grey page with white cards

---

## [1.1.210](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.210) - 2026-12-08

- Use AsyncValue.value for Riverpod 3 (valueOrNull removed)
- chore(deps): bump flutter_riverpod from 2.6.1 to 3.5.0

---

## [1.1.209](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.209) - 2026-12-07

- Reword compareVersions doc comment without angle brackets
- Fix unintended_html_in_doc_comment lint from flutter_lints 6
- chore(deps): bump flutter_lints from 4.0.0 to 6.0.0
- Add issue templates, security policy and Dependabot, backfill CHANGELOG
- Redesign README download button
- Replace README banner with cinematic 4K poster
- Remove unused screenshots from docs

---

## [1.1.208](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.208) - 2026-12-07

- Fixed: thumbnails in Home, Downloads and Library no longer stay empty after one failed load; they try again by themselves and when the internet is back
- Improved: thumbnails load faster (shared connection, a few at a time) and a stalled link no longer blocks them
- Improved: a thumbnail that is still loading shows a soft skeleton light instead of a plain tile
- Improved: pressing Go on a link that cannot be used now shakes the field and gives a short tick
- Improved: Android 14 and newer show the system back gesture animation (the app slides away as you swipe back)
- Improved: copying the error log gives a short tick
- New: pull down on the Library to check all saved files again
- New: swipe a finished or failed download sideways to remove it from the list (with Undo; the file stays)

---

## [1.1.207](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.207) - 2026-12-07

- Fixed: thumbnails in Home, Downloads and Library no longer stay empty after one failed load; they try again by themselves and when the internet is back
- Improved: thumbnails load faster (shared connection, a few at a time) and a stalled link no longer blocks them
- Improved: a thumbnail that is still loading shows a soft skeleton light instead of a plain tile
- Improved: pressing Go on a link that cannot be used now shakes the field and gives a short tick
- Improved: Android 14 and newer show the system back gesture animation (the app slides away as you swipe back)
- Improved: copying the error log gives a short tick

---

## [1.1.206](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.206) - 2026-12-07

- Fixed: thumbnails in Home, Downloads and Library no longer stay empty after one failed load; they try again by themselves and when the internet is back
- Improved: thumbnails load faster (shared connection, a few at a time) and a stalled link no longer blocks them
- Improved: a thumbnail that is still loading shows a soft skeleton light instead of a plain tile
- Improved: pressing Go on a link that cannot be used now shakes the field and gives a short tick

---

## [1.1.204](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.204) - 2026-12-07

- Fixed: thumbnails in Home, Downloads and Library no longer stay empty after one failed load; they try again by themselves and when the internet is back
- Improved: thumbnails load faster (shared connection, a few at a time) and a stalled link no longer blocks them

---

## [1.1.203](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.203) - 2026-12-07

- Fixed: a video with a written English caption no longer shows a duplicate auto English caption
- Fixed: "Subtitles only" no longer saves two near-identical .srt files for the same language
- Fixed: restoring a backup now really replaces settings missing from the file with their defaults
- Improved: the Home link field now sits in a card with a "Share link" label
- Improved: the Library tab icon is now a folder instead of a play symbol
- Improved: the blur behind the status bar is softer
- Improved: Home now shows your recent downloads, and the supported sites sit in one sideways row

---

## [1.1.202](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.202) - 2026-12-07

- Fixed: a video with a written English caption no longer shows a duplicate auto English caption
- Fixed: "Subtitles only" no longer saves two near-identical .srt files for the same language
- Fixed: restoring a backup now really replaces settings missing from the file with their defaults
- Improved: the Home link field now sits in a card with a "Share link" label
- Improved: the Library tab icon is now a folder instead of a play symbol
- Improved: the blur behind the status bar is softer

---

## [1.1.201](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.201) - 2026-12-07

- Fixed: a video with a written English caption no longer shows a duplicate auto English caption
- Fixed: "Subtitles only" no longer saves two near-identical .srt files for the same language
- Fixed: restoring a backup now really replaces settings missing from the file with their defaults
- Improved: the Home link field now sits in a card with a "Share link" label

---

## [1.1.200](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.200) - 2026-12-04

- Fixed: a video with a written English caption no longer shows a duplicate auto English caption
- Fixed: "Subtitles only" no longer saves two near-identical .srt files for the same language
- Fixed: restoring a backup now really replaces settings missing from the file with their defaults

---

## [1.1.199](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.199) - 2026-12-04

- Fixed: downloads waiting for Wi-Fi keep the background service alive
- Fixed: cancelling an image download now stops the transfer and prevents a late save
- Fixed: notification Pause/Cancel all is no longer lost while the app is closing
- Fixed: completions recorded while the app was closed are no longer lost when a playlist finishes
- Fixed: a cancelled service start no longer leaves a stale "Downloading" notification
- Fixed: the free-space check now uses the chosen folder's volume (SD card) instead of internal storage
- Fixed: a pending notification action is saved before the process can stop
- Fixed: concurrent completions no longer show a wrong "N downloads complete" count
- Fixed: engine restarts no longer keep an old Activity or event listener alive

---

## [1.1.197](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.197) - 2026-12-04

- Fixed: retrying a partially downloaded image batch no longer adds duplicate Library entries
- Fixed: Undo after "Cancel all" restores downloads in their original order
- Fixed: an automatic and a manual update check can no longer race each other
- Fixed: `www.youtube-nocookie.com` links now use the YouTube handler
- Fixed: links ending in a matched ")" or "]" are no longer truncated
- Fixed: task ids can no longer collide when a playlist is added at once
- Fixed: a broken progress stream no longer leaves downloads stuck as "downloading"
- Fixed: reopening the app on the Format screen no longer shows an empty link
- Fixed: a temporary engine init failure no longer skips download recovery

---

## [1.1.196](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.196) - 2026-12-04

- Fixed: a canceled or paused download can no longer start yt-dlp again with a reused task id
- Fixed: one damaged saved row no longer hides or wipes the rest of the download queue and Library
- Fixed: pausing a batch now lets the next queued download start right away
- Fixed: double-tapping Update or Update yt-dlp no longer starts two downloads or engine updates at once
- Fixed: audio-only links without a reported duration now show the Audio tab
- Fixed: playlists whose site reports more videos than the first page keep the "Load more" button

---

## [1.1.195](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.195) - 2026-12-04

- Fixed: a canceled or paused download can no longer start yt-dlp again with a reused task id
- Fixed: one damaged saved row no longer hides or wipes the rest of the download queue and Library
- Fixed: pausing a batch now lets the next queued download start right away
- Fixed: double-tapping Update or Update yt-dlp no longer starts two downloads or engine updates at once
- Fixed: audio-only links without a reported duration now show the Audio tab
- Fixed: playlists whose site reports more videos than the first page keep the "Load more" button

---

## [1.1.194](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.194) - 2026-12-04

- Changed: the status bar and the bottom system bar use one soft blur layer with a light fade, so scrolling stays smooth
- Fixed: in landscape the side bar now uses the same icons as the bottom bar, including Downloads
- Fixed: the navigation buttons beside the screen in landscape stay readable over the page
- Fixed: scrolling a list inside a page no longer flickers the status bar blur
- Fixed: no black bar beside the camera cutout while the app starts in landscape

---

## [1.1.193](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.193) - 2026-12-04

- Changed: the status bar and the bottom system bar use one soft blur layer with a light fade, so scrolling stays smooth
- Fixed: in landscape the side bar now uses the same icons as the bottom bar, including Downloads
- Fixed: the navigation buttons beside the screen in landscape stay readable over the page
- Fixed: scrolling a list inside a page no longer flickers the status bar blur
- Fixed: no black bar beside the camera cutout while the app starts in landscape

---

## [1.1.192](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.192) - 2026-12-04

- Changed: the status bar shows a softer, smoother blur and fade while scrolling, without visible steps
- Fixed: scrolling feels smoother, the status bar blur is lighter to draw
- Fixed: the navigation buttons beside the screen in landscape stay readable over the page
- Fixed: scrolling a list inside a page no longer flickers the status bar blur
- Fixed: no black bar beside the camera cutout while the app starts in landscape

---

## [1.1.191](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.191) - 2026-12-04

- Changed: the status bar now frosts whatever scrolls under it with a soft blur only, strongest at the top edge and fading out below it
- Fixed: the navigation buttons beside the screen in landscape stay readable over the page
- Fixed: scrolling a list inside a page no longer flickers the status bar blur
- Fixed: no black bar beside the camera cutout while the app starts in landscape

---

## [1.1.190](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.190) - 2026-12-04

- Changed: the status bar and navigation bar are now see-through, with a soft blur and fade
- Fixed: no more black block behind the clock while scrolling, in portrait and landscape
- Fixed: the large empty space on the left in landscape on phones with a camera cutout

---

## [1.1.189](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.189) - 2026-12-04

- Changed: a shorter About section in Settings: Help, Privacy policy, Licenses and Source code
- Changed: the Terms of use link is now on the Privacy policy page
- Fixed: the Error log row in Settings no longer takes so much space

---

## [1.1.188](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.188) - 2026-12-03

- New: What's new, Help, Privacy policy, Terms of use and Licenses pages under Settings > About
- New: these pages show the latest text from GitHub and still open without internet
- New: "Report a problem" under Settings > About

---

## [1.1.187](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.187) - 2026-12-03

- New: What's new, Help, Privacy policy, Terms of use and Licenses pages under Settings > About
- New: these pages show the latest text from GitHub and still open without internet
- New: "Report a problem" under Settings > About

---

## [1.1.186](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.186) - 2026-12-03

- Improved: all screen changes, popups, tabs, buttons and progress bars now follow the phone's "Remove animations" setting
- Improved: choosing a quality in a list now animates the selection dot, gives a small press effect and a light haptic tick
- Improved: pause, resume and cancel buttons on the Downloads screen shrink slightly when pressed
- Improved: one shared set of animation lengths and curves, so the same kind of action feels the same everywhere

---

## [1.1.183](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.183) - 2026-12-03

- Improved: removing a missing file from the Library list can be undone from the message
- Improved: after sharing a long selection, "Select the rest" picks the files that did not go
- Improved: buttons, the link field and the tab bar grow with a large system font instead of cutting the text
- Improved: the picture choice shows more columns on a tablet or in landscape, so tiles keep their size
- Improved: one haptic feel everywhere, and a screen reader hears one clear label for each row, chip and tile

---

## [1.1.180](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.180) - 2026-12-03

- Improved: one search box everywhere: Library, "1,000+ more" sites and playlist search now look and clear the same way
- Improved: "No match" in the sites sheet and in a playlist search uses the same empty-state look as the rest of the app
- Improved: the time left no longer repeats itself ("Time left: 2 min left" is now "Time left: 2 min")
- Improved: after saving a backup you can Share it right from the message; copying the error log offers "Open GitHub"
- Improved: closing the subtitle language list after changing it asks whether to save the change
- Improved: a playlist shows the rough total size and tells you when a question will come first, before you tap Download

---

## [1.1.178](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.178) - 2026-12-03

- Improved: Downloads: "Clear" is now a button with a name in the Completed header, and "Retry" shows whenever a download failed
- Improved: Downloads: "Slowest ETA" says what the time on the speed card means; the speed graph can be read aloud
- Improved: tap a download to see its card: finished ones have Open and Share, failed ones have Retry and Remove (with Undo)
- Improved: the automatic retry message counts down every second; the Completed list says that it keeps the latest 20
- Improved: Library: the search box has a clear button, "All shown / None shown" and "2 of 9 selected", and a hint about touch and hold
- Improved: Library: sharing more than 50 files asks first; a missing file is marked with a warning and a red edge instead of being faded
- Improved: Library: checking which files still exist is faster and does not make the list flicker
- Improved: Settings: updating yt-dlp shows a spinner; "Clear history" is red; going back to the default folder says so
- Improved: Settings: an empty file name is not saved; clearing the error log asks first; "Copy log & open GitHub" says what it does
- Improved: the app icon list fits any width and large fonts; switch rows give the same light tick as the switch

---

## [1.1.176](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.176) - 2026-12-03

- Improved: the "added to downloads" message now always shows after you start a download (it could be lost when the screen closed)
- Improved: when your phone is low on space and you are on mobile data, you get one question that says both, not two in a row
- Improved: pictures: sizes appear together without the list flickering, and every picture you select gets its size, even in a big set
- Improved: turning on Subtitles no longer opens the language list by itself; "Choose languages" shows what to do next, and "Subtitles only" is one tap target
- Improved: "Nothing to download" explains why and offers "Try another link"; the loading text matches the 2 minute wait limit
- Improved: the Range box tells you when a number is missing or outside the list; the search note says when more videos are not searched yet
- Improved: picking a quality for one video can be cancelled while it loads, and "Refresh formats" is easier to see
- Improved: a file that cannot be played says why and has "Back to Library"; the player hides the system bars with its controls, and touch and hold keeps them on
- Improved: first time the player controls hide, a hint says how to bring them back; audio without a cover shows a large note; times fit large fonts
- Changed: the preview no longer shows a play button (nothing plays there); the default quality rule is now the same for one link and for playlists

---

## [1.1.175](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.175) - 2026-12-03

- Improved: the copied-link offer on Home now says "Continue" (it opens the format choice, nothing downloads yet), stays until you use or close it, and has "Don't show again"
- Improved: the line under the link field can use two lines, and follows a large system font fully
- Improved: after you continue with a link, the link field on Home is empty again
- Improved: a link or text shared into Nexbyte that cannot be used is placed in the Home field so you can fix it
- Improved: "1,000+ more" sheet fits short and landscape screens; when nothing matches it offers "Paste a link"
- Improved: the site chips on Home are easier to tap and have clearer labels for screen readers
- Fixed: a clipboard that cannot be read right now now shows a message instead of failing silently

---

## [1.1.174](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.174) - 2026-12-03

- Improved: a playlist now starts with nothing selected, so one tap can no longer queue hundreds of downloads. Use "Select all" when you want everything
- Improved: long playlists scroll smoother and use less memory
- Improved: adding 20 or more videos asks once, with the number and a rough total size
- Improved: "Clear" on finished and failed downloads asks first, and you can undo it for a few seconds
- Improved: tap a failed download to read the full error
- Fixed: the Undo button now stays exactly as long as Undo works

---

## [1.1.172](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.172) - 2026-12-02

- New: a new app icon, the Nexbyte cube with a notch, in all six colors (Settings > App icon)
- Changed: the "Red waves" icon is now called "Crimson" and "Lime waves" is now "Lime"

---

## [1.1.171](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.171) - 2026-12-02

- New: smoother motion. Switches glide with a round knob, the Video/Audio/Image tab slides, chips press in, and speed and percent count up instead of jumping
- Improved: the rounded, pill-shaped look of the navigation bar now runs through the whole app
- Improved: Home is simpler now. The Recent list and its See all button are gone
- Fixed: the More sites list can now be closed by pulling its top bar down
- Improved: the empty Downloads and Library screens have a new look, with a button that takes you to Home or Downloads
- Improved: the screen that shows while a link is being read has a new, calmer look: the site's icon, a soft ring and a short line, instead of grey blocks

---

## [1.1.170](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.170) - 2026-12-02

- New: smoother motion. Switches glide with a round knob, the Video/Audio/Image tab slides, chips press in, and speed and percent count up instead of jumping
- Improved: the rounded, pill-shaped look of the navigation bar now runs through the whole app
- Improved: Home is simpler now. The Recent list and its See all button are gone
- Fixed: the More sites list can now be closed by pulling its top bar down
- Improved: the empty Downloads and Library screens have a new look, with a button that takes you to Home or Downloads

---

## [1.1.169](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.169) - 2026-12-02

- New: smoother motion. Switches glide with a round knob, the Video/Audio/Image tab slides, chips press in, and speed and percent count up instead of jumping
- Improved: the rounded, pill-shaped look of the navigation bar now runs through the whole app
- Improved: Home is simpler now. The Recent list and its See all button are gone
- Fixed: the More sites list can now be closed by pulling its top bar down

---

## [1.1.168](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.168) - 2026-12-02

- New: smoother motion. Switches glide with a round knob, the Video/Audio/Image tab slides, chips press in, and speed and percent count up instead of jumping
- Improved: the rounded, pill-shaped look of the navigation bar now runs through the whole app
- Improved: Home is simpler now. The Recent list and its See all button are gone

---

## [1.1.167](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.167) - 2026-12-02

- Improved: the rounded, pill-shaped look of the navigation bar now runs through the whole app: buttons, segmented tabs, search fields, cards, popups, sheets and toasts are all rounder
- Improved: Home is simpler now. The Recent list and its See all button are gone

---

## [1.1.166](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.166) - 2026-12-02

- Improved: Home is simpler now. The Recent list and its See all button are gone, so Home only shows the link bar and the supported sites

---

## [1.1.165](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.165) - 2026-12-02

- Improved: a new Downloads screen with a live speed card (speed, time left and a small graph) and glass cards for every download
- Improved: playlists show as a stacked card, progress lines glow softly, and failed downloads have a clear Retry button

---

## [1.1.163](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.163) - 2026-12-02

- Improved: a new Home screen. The link field is one round bar with a paste/fetch button, and the supported sites are now still chips
- Improved: the "Link copied" offer now floats above the navigation bar and hides itself after a few seconds, so nothing on Home moves

---

## [1.1.162](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.162) - 2026-12-01

- Improved: a new floating glass-pill navigation bar. The selected tab shows its name next to the icon, the other tabs show only their icon

---

## [1.1.161](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.161) - 2026-12-01

- Improved: removed the opening animation, so the app now opens straight to the first screen

---

## [1.1.160](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.160) - 2026-12-01

- New: choose your app icon in Settings > App icon, with six designs to pick from
- Improved: a new BitChord colour palette in dark and light mode: pure black and white bases, soft neutral greys and a clean white (dark) or black (light) accent

---

## [1.1.158](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.158) - 2026-12-01

- Improved: a new BitChord colour palette in dark and light mode: pure black and white bases, soft neutral greys and a clean white (dark) or black (light) accent

---

## [1.1.157](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.157) - 2026-12-01

- Improved: a new Midnight Lime colour palette for dark and light mode: ink-navy backgrounds, cleaner cards and borders, and a sharper lime accent

---

## [1.1.155](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.155) - 2026-12-01

- Fixed: the Fetch button seemed to vanish when the link was not valid; it now stays visible as a dimmed lime button

---

## [1.1.154](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.154) - 2026-12-01

- Improved: a new opening animation where the ring badge and arrow draw themselves in before the app opens

---

## [1.1.153](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.153) - 2026-12-01

- Improved: a new app icon, a lime ring badge with the Nexbyte arrow, used on the home screen, in the app and on the welcome screen

---

## [1.1.152](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.152) - 2026-12-01

- New: a "1,000+ more sites" card ends the Supported row and opens a searchable list of other sites Nexbyte can try
- Improved: a short tip on Home says that sites without a card work too

---

## [1.1.151](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.151) - 2026-12-01

- Improved: new Cyber Lime colour theme in both dark and light mode, with softer green glows

---

## [1.1.150](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.150) - 2026-12-01

- Improved: clearer dark theme with lighter cards, brighter text and a softer glow
- Improved: text fields stand out, and the selected tab is a solid lime pill
- Improved: Home site cards show the full name and a small lime dot

---

## [1.1.149](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.149) - 2026-12-01

- Changed: the app now uses plain solid surfaces instead of see-through glass, everywhere
- Changed: a solid strip appears behind the clock when a page scrolls

---

## [1.1.148](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.148) - 2026-12-01

- Fixed: the fade at the top of the screen is now smooth, with no hard line or extra blur

---

## [1.1.147](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.147) - 2026-12-01

- Improved: the glass at the top of the screen is cleaner and melts into the page without any visible edge

---

## [1.1.146](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.146) - 2026-12-01

- Fixed: the glass at the top of the screen now fades away smoothly instead of ending in a line
- Fixed: the navigation bar is glass only inside its rounded shape, and the page shows normally around it

---

## [1.1.145](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.145) - 2026-12-01

- Improved: scrolling Home, Downloads, Library or Settings now fades in a liquid-glass strip over the status bar

---

## [1.1.144](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.144) - 2026-12-01

- Improved: popups, confirmations and the Error log use the liquid-glass look
- Improved: notifications and Undo / View messages are floating glass pills
- Improved: player controls are glass over the picture, with a glass loading spinner
- Improved: selection bar and navigation bars have a soft shadow; the selection bar rises into place
- Improved: filter chips have a light glass tint

---

## [1.1.142](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.142) - 2026-12-01

- Fixed: every picture of a post with several photos showed the same thumbnail in the Library. Each card now shows its own picture
- Fixed: the Downloads list shows the first picture you selected instead of the post cover
- Improved: picture thumbnails work without internet

---

## [1.1.139](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.139) - 2026-12-01

- Fixed: downloading a playlist now keeps site settings and asks before using mobile data or a nearly full phone
- New: save subtitles for every video of a playlist (uses your Subtitle languages from Settings)
- Fixed: two downloads with the same name finishing together no longer clash in Download/Nexbyte
- Fixed: canceling an image download now also removes its leftover partial files
- Fixed: the download notification keeps running reliably during long downloads
- Improved: Library and Downloads load and save faster; your existing list moves over automatically

---

## [1.1.138](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.138) - 2026-11-30

- Improved: updating yt-dlp asks before using mobile data, and the automatic update only runs on Wi-Fi
- Fixed: turning off Retry automatically now stops the retries that are still waiting
- Improved: tap anywhere on a switch row in Settings to flip it
- Improved: the backup message shows the folder, and Restore says files from another phone show as missing
- Fixed: the Error log count in Settings now updates by itself
- Improved: GitHub issues copies the error log first, so you can paste it into the new issue

---

## [1.1.136](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.136) - 2026-11-30

- Improved: new loading screen while a link is read: the address, a scanning preview and a step label
- Fixed: the loading status text no longer overlaps itself when it changes
- New: links from any website that yt-dlp supports are accepted now, not only the sites on Home
- Improved: when a site fails, you see yt-dlp's own message and a note that some sites need a login or a region
- Fixed: the Subtitle languages setting now says it only preselects languages when you turn on Subtitles
- Fixed: older queued downloads with subtitles use your Subtitle languages from Settings
- Fixed: turning on Clipboard suggestion offers a copied link on Home right away
- Improved: the Wi-Fi only setting now says it applies to new downloads
- Improved: Settings is tidier, with the yt-dlp options in their own Engine card and clearer names
- Fixed: raising Max downloads starts waiting downloads right away

---

## [1.1.135](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.135) - 2026-11-29

- Improved: new loading screen while a link is read: the address, a scanning preview and a step label
- Fixed: the loading status text no longer overlaps itself when it changes
- New: links from any website that yt-dlp supports are accepted now, not only the sites on Home
- Improved: when a site fails, you see yt-dlp's own message and a note that some sites need a login or a region
- Fixed: the Subtitle languages setting now says it only preselects languages when you turn on Subtitles
- Fixed: older queued downloads with subtitles use your Subtitle languages from Settings
- Fixed: turning on Clipboard suggestion offers a copied link on Home right away
- Improved: the Wi-Fi only setting now says it applies to new downloads

---

## [1.1.134](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.134) - 2026-11-29

- Improved: new loading screen while a link is read: the address, a scanning preview and a step label
- Fixed: the loading status text no longer overlaps itself when it changes
- New: links from any website that yt-dlp supports are accepted now, not only the sites on Home
- Improved: when a site fails, you see yt-dlp's own message and a note that some sites need a login or a region

---

## [1.1.133](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.133) - 2026-11-29

- Improved: new loading screen while a link is read: the address, a scanning preview and a step label
- Fixed: the loading status text no longer overlaps itself when it changes

---

## [1.1.132](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.132) - 2026-11-29

- New: Browse any site inside Nexbyte (Home > Browse) and download from the page you are on
- New: sign in on any site in the browser; its login is used automatically for downloads from that site only
- New: Settings > Advanced > Logins: see, search and sign out of sites; cookies.txt import stays as a backup way
- Improved: new loading screen while a link is read: the address, a scanning preview and a step label
- Fixed: the loading status text no longer overlaps itself when it changes

---

## [1.1.131](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.131) - 2026-11-29

- New: sign in to a site inside Nexbyte (Settings > Advanced > Sign in with browser) for age-restricted or login-only links
- New: a "Sign in" button on the login-required error; after signing in the download is tried again
- New: a list of signed-in sites with Sign out
- Improved: cookies.txt import stays as another way to sign in
- Improved: new loading screen while a link is read: the address, a scanning preview and a step label
- Fixed: the loading status text no longer overlaps itself when it changes
- Improved: the sign-in browser is now a sheet over the app: site name and address, a privacy note, a rounded page and a big "I'm signed in" button

---

## [1.1.130](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.130) - 2026-11-29

- New: sign in to a site inside Nexbyte (Settings > Advanced > Sign in with browser) for age-restricted or login-only links
- New: a "Sign in" button on the login-required error; after signing in the download is tried again
- New: a list of signed-in sites with Sign out
- Improved: cookies.txt import stays as another way to sign in
- Improved: new loading screen while a link is read: the address, a scanning preview and a step label
- Fixed: the loading status text no longer overlaps itself when it changes

---

## [1.1.129](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.129) - 2026-11-29

- New: sign in to a site inside Nexbyte (Settings > Advanced > Sign in with browser) for age-restricted or login-only links
- New: a "Sign in" button on the login-required error; after signing in the download is tried again
- New: a list of signed-in sites with Sign out
- Improved: cookies.txt import stays as another way to sign in

---

## [1.1.128](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.128) - 2026-11-29

- New: failed downloads are retried automatically, with longer waits between tries
- New: back up and restore your settings and Library list (Settings > Backup & logs)
- New: an on-phone Error log you can copy to report a problem
- Improved: a failed yt-dlp update explains why and keeps using your current version
- New: tablet and landscape layout, a built-in player and "Paste & Download" on Home
- Improved: smoother scrolling and animations, and 90 / 120 Hz screens are used when available

---

## [1.1.127](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.127) - 2026-11-29

- New: failed downloads are retried automatically, with longer waits between tries
- New: back up and restore your settings and Library list (Settings > Backup & logs)
- New: an on-phone Error log you can copy to report a problem
- Improved: a failed yt-dlp update explains why and keeps using your current version
- New: tablet and landscape layout, a built-in player and "Paste & Download" on Home

---

## [1.1.123](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.123) - 2026-11-28

- New: videos and audio now play inside the app, from the Library, Downloads and Home
- New: tap a running download to see a large preview with live progress, speed and time left
- New: Home offers a link you just copied with a Paste & Download button (can be turned off in Settings)
- Improved: tablets and landscape get a side menu and a readable content width
- Improved: better screen reader labels and larger system fonts no longer cut off tabs and filters

---

## [1.1.122](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.122) - 2026-11-28

- Improved: smaller app size

---

## [1.1.121](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.121) - 2026-11-28

- Improved: smoother app and less battery use while downloads are running
- Improved: thumbnails and image carousels load faster and use less memory

---

## [1.1.120](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.120) - 2026-11-28

- New: the Library has a Subtitle filter that lists your saved caption files (.srt / .vtt)
- Improved: caption files show a subtitles icon in the Library and in Downloads

---

## [1.1.119](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.119) - 2026-11-28

- New: the Library has a Subtitle filter that lists your saved caption files (.srt / .vtt)
- Improved: caption files show a subtitles icon in the Library and in Downloads

---

## [1.1.118](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.118) - 2026-11-28

- Improved: the "How it works" guide is removed from Home, so Home stays clean until your first download
- New: the four steps now appear on the "Before you start" screen as a numbered timeline, with a tip about playlists and channels

---

## [1.1.117](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.117) - 2026-11-28

- New: the size is now shown for video, audio and image options on every site, also for sites that do not report it
- New: the Download button shows the size, for example "Download · ≈ 1.8 GB"
- New: a warning when the phone has little free space, and a question before a big download over mobile data

---

## [1.1.116](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.116) - 2026-11-28

- New: the size is now shown for video, audio and image options on every site, also for sites that do not report it
- New: the Download button shows the size, for example "Download · ≈ 1.8 GB"
- New: a warning when the phone has little free space, and a question before a big download over mobile data

---

## [1.1.115](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.115) - 2026-11-28

- Improved: the loading screen while a link is read now shows a preview of the coming screen, a moving progress bar and a status line that changes while you wait
- Improved: if a link takes long, a message says Nexbyte is still working, and a Cancel button lets you go back

---

## [1.1.114](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.114) - 2026-11-28

- Fixed: SoundCloud playlists and sets now show the real track names and the cover instead of "Untitled" and an empty picture

---

## [1.1.112](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.112) - 2026-11-27

- Improved: the Light theme now matches the Dark theme - same lime accent, same colored glows and the same frosted-glass cards and navigation bar
- Improved: softer, cleaner Light colors for text, borders and backgrounds

---

## [1.1.111](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.111) - 2026-11-27

- New: X (Twitter) is now supported - videos and GIFs from public posts, including t.co links
- New: Threads is now supported - public video posts
- New: Snapchat is now supported - Spotlight videos, public stories and short links
- New: LinkedIn is now supported - public video posts and lnkd.in links
- Improved: tracking parts are removed from these links automatically

---

## [1.1.110](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.110) - 2026-11-27

- New: TikTok is now supported - public videos, vm.tiktok.com short links and a person's videos
- New: Reddit is now supported - public video posts, share links and redd.it links
- New: Twitch is now supported - past broadcasts, clips, collections and a channel's videos
- New: Bilibili is now supported - videos, b23.tv short links, series parts and lists
- Improved: tracking parts are removed from these links automatically

---

## [1.1.109](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.109) - 2026-11-27

- New: Vimeo is now supported - public videos, unlisted links, showcases and channels
- New: Dailymotion is now supported - videos, dai.ly short links and playlists
- New: SoundCloud is now supported - save tracks and sets as M4A or MP3 (on.soundcloud.com links too)
- Improved: a password-protected Vimeo video now says so, instead of a general error

---

## [1.1.107](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.107) - 2026-11-27

- Fixed: Nexbyte no longer opens as several separate windows in the recent apps list - sharing a link or tapping a download notification now brings the one open Nexbyte forward

---

## [1.1.106](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.106) - 2026-11-27

- Improved: the supported sites on Home now show their real logos - YouTube, Instagram, Facebook, Pinterest, TikTok, X, Reddit, Vimeo, Dailymotion, Twitch, SoundCloud, Threads, Snapchat, LinkedIn and Bilibili
- Improved: logos are a little bigger and clearer, also for the sites that are coming soon

---

## [1.1.105](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.105) - 2026-11-26

- New: Pinterest is now supported - save public video pins and image pins (pin.it short links and country sites like pinterest.co.uk too)
- Improved: Pinterest links are cleaned up automatically, and image pins are saved in their original size

---

## [1.1.104](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.104) - 2026-11-26

- New: Facebook is now supported - save public videos, Reels and Watch videos (fb.watch short links too)
- Improved: Facebook videos that need a login now show a clear message
- Fixed: Public Facebook videos that showed "needs a login" now try the share link's real address and other forms of the link before giving up

---

## [1.1.103](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.103) - 2026-11-26

- New: Facebook is now supported - save public videos, Reels and Watch videos (fb.watch short links too)
- Improved: Facebook videos that need a login now show a clear message

---

## [1.1.101](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.101) - 2026-11-26

- Improved: The download queue (pause, resume, undo, Wi-Fi only) and app updates are now covered by automated tests, so future updates are safer

---

## [1.1.99](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.99) - 2026-11-26

- Fixed: A file deleted from your phone now shows "File missing" in the Library right away (when you open the tab, return to the app, or tap it)
- Removed: The "Storage used" card in the Library

---

## [1.1.97](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.97) - 2026-11-26

- New: Sort the Library by newest, oldest, title, size or type
- New: Long-press a file to select several, then share or delete them together (with Undo)
- New: Storage overview - total space and space per Video / Audio / Image
- Improved: Missing files are dimmed and marked, and can be removed from the list with one tap

---

## [1.1.95](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.95) - 2026-11-26

- New: Optional login cookies (Settings > Advanced) - import a cookies.txt from your own account so age-restricted and login-only links can work
- Improved: Login errors now offer a shortcut to the cookies setting
- Private by design: the file stays on your phone, is off by default and can be removed anytime


---

## [1.1.94](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.94) - 2026-11-26

- Removed: The "Cancel download?" question - the cross cancels at once, and Undo brings it back
- Improved: Each playlist card shows total progress, Completed / Downloading / Waiting counts, and Pause all / Resume all / Cancel all (finished songs are kept)
- Improved: Max downloads can now be 1 to 5

---

## [1.1.93](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.93) - 2026-11-26

- Improved: Finished downloads now make one notification that updates ("5 downloads complete") instead of one per file
- New: "Pause all" and "Cancel all" buttons on the download notification, so you can control downloads without opening the app

---

## [1.1.92](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.92) - 2026-11-26

- New: Big playlists and channels - "Load next 200 videos", search inside the list, and select a range by video number
- New: Choose the quality of a single playlist video (formats are read when you ask)
- New: Downloads shows one progress summary per playlist, with "Retry failed"

---

## [1.1.90](https://github.com/pabitra-senpai/Nexbyte/releases/tag/v1.1.90) - 2026-11-25

- Improved: Wi-Fi only downloads continue as soon as Wi-Fi returns, and wait if the Wi-Fi has no internet
- Improved: Opening the same link again is much faster
- Improved: Error messages are more reliable and match the real problem
- Fixed: A resumed or retried download no longer shows its old progress or file link
- Improved: Leftover temporary files are cleaned up, and a download that stops responding now fails so you can retry
- New: "Auto-update engine" switch in Settings, and "Check engine version" shows the last result
- New: Light theme and a Theme setting (System default, Light or Dark)
- New: Choose any folder for your downloads and name files with a template like {title}_{quality}_{date}
- New: Pick subtitle languages for each video, set defaults in Settings, or download only the subtitles
- Improved: A file with the same name is never overwritten: it becomes "name (1)", "name (2)" ...

---
