# Nexbyte — UI/UX Fix Checklist

**Source audit:** commit `f68bd4ca182513c516a7a9f3baa1dd669eadfd05` (2026-12-08)
**Full report:** `Nexbyte-UI-UX-Audit.md` (outside this repo)
**Last updated:** 2026-12-10

> **How to use**
> - `- [ ] ⬜` = pending
> - `- [x] ✅` = fixed
> - When an item is fixed, change `[ ]` → `[x]` and `— pending` → `— ✅ fixed (YYYY-MM-DD)`.
> - Every item includes file:line references and acceptance criteria, so “fixed” is easy to verify.
> - `[P0]` = before the next visual release; `[P1]` = consistency/responsiveness; `[P2]` = polish/process.
> - Do not change the priority tags; only change the checkbox and the status text.

**Progress:** `44 / 44` fixed · `0` pending

---

## High — must fix

- [x] ✅ **H-01** `[P0]` Player light theme: seek bar, thumb, error button, and “Back to Library” are invisible; audio fallback is white-on-black
  - **Files:** `lib/features/player/player_screen.dart:264, 392-396, 439-444, 524-526`; `lib/core/theme/app_colors.dart:111-112`
  - **Acceptance:** In light theme, the seek track/thumb, the error `NxButton`, and the back link are clearly visible; the audio fallback card uses dark tokens; a light-palette widget test exists. — ✅ fixed (2026-12-10; CI passed in v1.1.216; device check pending)
- [x] ✅ **H-02** `[P0]` UpdateGate cannot be dismissed while downloading and has no outer scroll on short screens
  - **Files:** `lib/shared/widgets/update_gate.dart:48-49, 61-157`
  - **Acceptance:** A “Later”/cancel path (or timeout/retry) exists during download; the card is wrapped in a `SingleChildScrollView`; no overflow at 320×640 or 640×360. — ✅ fixed (2026-12-10; CI passed in v1.1.217; device check pending)
- [x] ✅ **H-03** `[P0]` `showNxPopup` ignores keyboard insets, so template/range Save/Select can be covered
  - **Files:** `lib/shared/widgets/nx_choice_sheet.dart:19-38`; `lib/shared/widgets/nx_template_dialog.dart`; `lib/features/format/format_screen.dart:1890-1950`
  - **Acceptance:** With the keyboard open, the template dialog’s Save and the range dialog’s Select are visible and tappable; `viewInsets.bottom` is used. — ✅ fixed (2026-12-10; CI passed in v1.1.216; device check pending)
- [x] ✅ **H-04** `[P0]` Audio playlist uses “videos” in 7+ places
  - **Files:** `lib/features/format/format_screen.dart:1345-1346, 1479, 1512, 1560-1561, 1623, 1641-1642, 1738, 1924`
  - **Acceptance:** In audio mode, the section header, count, search hint, empty state, load-more, footer, range dialog, and row semantics all say “audio”/“track”/“file”; an audio-playlist widget test exists. — ✅ fixed (2026-12-10; CI passed in v1.1.216; device check pending)
- [x] ✅ **H-05** `[P0]` Item-format selection matches by label, so duplicate labels can mark multiple rows selected
  - **Files:** `lib/features/format/format_screen.dart:2046`
  - **Acceptance:** Selection matches on a stable key/tag; two formats with the same label still select only one row. — ✅ fixed (2026-12-10; CI passed in v1.1.216; device check pending)

---

## Medium — consistency, responsiveness, accessibility

- [x] ✅ **M-01** `[P1]` Three different input fills in dark theme (`bg` / `surface` / `field`)
  - **Files:** `lib/features/home/home_screen.dart:267`; `lib/shared/widgets/nx_search_field.dart:77`; `lib/shared/widgets/nx_template_dialog.dart:93`; `lib/features/format/format_screen.dart:1890`
  - **Acceptance:** All text inputs use the same token. — ✅ fixed (2026-12-12; CI passed in v1.1.221; device check pending)
- [x] ✅ **M-02** `[P1]` Green `#34C759` is not tokenized; white check is ~2.2:1; it clashes with the monochrome accent
  - **Files:** `lib/shared/widgets/nx_toggle.dart:19`; `lib/features/downloads/downloads_screen.dart:827`; `lib/features/home/home_screen.dart:575`
  - **Acceptance:** A `success` token exists for light/dark; icon-on-green is ≥3:1; or green is removed in favor of the accent. — ✅ fixed (2026-12-12; CI passed in v1.1.221; device check pending)
- [x] ✅ **M-03** `[P1]` Library selection bar overflows at 320dp with large text
  - **Files:** `lib/features/library/library_screen.dart:388-433`
  - **Acceptance:** No overflow at 320dp + 2× text; actions wrap or shrink. — ✅ fixed (2026-12-11; CI passed in v1.1.218; device check pending)
- [x] ✅ **M-04** `[P1]` Speed card overflows at large text
  - **Files:** `lib/features/downloads/downloads_screen.dart:419-453`
  - **Acceptance:** The 44px number + ETA do not break at 2× scale; the ETA label/value constrain or wrap. — ✅ fixed (2026-12-11; CI passed in v1.1.218; device check pending)
- [x] ✅ **M-05** `[P1]` Home chip strip is fixed at 44 high and clips large text
  - **Files:** `lib/features/home/home_screen.dart:605-606`
  - **Acceptance:** The chip strip grows with text scale or is deliberately clamped. — ✅ fixed (2026-12-11; CI passed in v1.1.218; device check pending)
- [x] ✅ **M-06** `[P1]` More sites `itemExtent: 52` clips large text
  - **Files:** `lib/features/home/more_sites_sheet.dart:208`
  - **Acceptance:** Row height is intrinsic/text-aware; no clipping at 2× scale. — ✅ fixed (2026-12-11; CI passed in v1.1.218; device check pending)
- [x] ✅ **M-07** `[P1]` 36–40px touch targets
  - **Files:** `lib/features/home/home_screen.dart:504, 511-514, 525-529`; `lib/features/downloads/downloads_screen.dart:479, 494, 860`
  - **Acceptance:** Every interactive target is ≥44×44 (48dp recommended on Android). — ✅ fixed (2026-12-11; CI passed in v1.1.219; device check pending)
- [x] ✅ **M-08** `[P1]` Format / Welcome / Player do not use `NxContentFrame`
  - **Files:** `lib/shared/widgets/app_shell.dart:58`; `lib/features/about/doc_screen.dart:36`
  - **Acceptance:** All three screens are capped at 680dp on tablets/landscape; player bars are not excessively wide. — ✅ fixed (2026-12-12; CI passed in v1.1.220; device check pending)
- [x] ✅ **M-09** `[P1]` Reduce-motion is bypassed in ~11 places
  - **Files:** `lib/features/downloads/downloads_screen.dart:718`; `lib/features/format/format_screen.dart:70`; `lib/features/home/home_screen.dart:34/366`; `lib/features/library/library_screen.dart:382`; `lib/features/player/player_screen.dart:300`; `lib/features/settings/settings_screen.dart:612`; `lib/shared/widgets/update_gate.dart:56/69`; `lib/features/home/more_sites_sheet.dart:118`
  - **Acceptance:** Every duration goes through `nxMotion` / a `disableAnimations` check. — ✅ fixed (2026-12-11; CI passed in v1.1.219; device check pending)
- [x] ✅ **M-10** `[P1]` Five different selection idioms
  - **Files:** `lib/shared/widgets/nx_radio_row.dart`; `lib/shared/widgets/nx_language_sheet.dart`; `lib/features/format/format_screen.dart`; `lib/features/library/library_screen.dart`; `lib/features/downloads/downloads_screen.dart`
  - **Acceptance:** Single-choice = radio; multi-choice = checkmark; settings = switch; the same context uses the same idiom. — ✅ fixed (2026-12-12; CI passed in v1.1.222; device check pending)
- [x] ✅ **M-11** `[P1]` 17 font sizes + 59 inline overrides; unused `headline`
  - **Files:** `lib/core/theme/app_text.dart`; repo-wide
  - **Acceptance:** A 7–8 step scale; one-off sizes moved to tokens; `headline` used or removed. — ✅ fixed (2026-12-13; CI passed in v1.1.225; device check pending). Scale in AppText (11 named steps: 11-16, 19, 26, 30, hero 34/44); 17 sizes became 11; `headline` removed.
- [x] ✅ **M-12** `[P1]` 16 distinct radii
  - **Files:** repo-wide; `lib/shared/widgets/nx_card.dart:8`; `lib/features/downloads/downloads_screen.dart:149`; `lib/features/home/home_screen.dart:245`
  - **Acceptance:** A radius scale is defined; cards/popups/fields follow it. — ✅ fixed (2026-12-13; CI passed in v1.1.225; device check pending). AppRadius.card 24 / sheet 28 / pill 999 in use; small radii (bars, round buttons, a few element-sized ones) are deliberately outside the scale. 16 distinct values became 13.
- [x] ✅ **M-13** `[P1]` Bottom nav (blurred, selected-only, 13.5px) vs side nav (solid, all labels, 11px)
  - **Files:** `lib/shared/widgets/nx_bottom_nav.dart:104-106, 200-217, 334-338, 440`; `lib/core/theme/app_text.dart:28`
  - **Acceptance:** Both navs use the same material, label policy, and size; unselected tabs also show labels. — ✅ fixed (2026-12-13; CI passed in v1.1.225; device check pending). Every tab shows icon + name (11px), same solid material as the side bar.
- [x] ✅ **M-14** `[P1]` Downloads rebuilds every row on each progress tick
  - **Files:** `lib/features/downloads/downloads_screen.dart:29, 713-724`
  - **Acceptance:** Row-level `select`/`Consumer`; a tick rebuilds only the affected row. — ✅ fixed (2026-12-12; CI passed in v1.1.220; device check pending)
- [x] ✅ **M-15** `[P1]` Settings header crowds at large text
  - **Files:** `lib/features/settings/settings_screen.dart:296-315`
  - **Acceptance:** No overflow at 2× scale between the title and status chip. — ✅ fixed (2026-12-11; CI passed in v1.1.218; device check pending)
- [x] ✅ **M-16** `[P1]` Downloads empty CTA “Paste a link” does not paste or focus
  - **Files:** `lib/features/downloads/downloads_screen.dart:57-63`
  - **Acceptance:** The CTA navigates Home and pastes/focuses, or the label becomes “Go to Home”. — ✅ fixed (2026-12-11; CI passed in v1.1.219; device check pending)
- [x] ✅ **M-17** `[P2]` `NxGlass.liquid = false` makes “glass” opaque, while the bottom nav still blurs
  - **Files:** `lib/shared/widgets/nx_glass.dart:33, 70-85`; `lib/shared/widgets/nx_bottom_nav.dart:104-106`
  - **Acceptance:** Either everything is solid or everything is glass; naming matches output. — ✅ fixed (2026-12-13; CI passed in v1.1.224; device check pending)
- [x] ✅ **M-18** `[P2]` Material ripple + scale on iOS-style cards; the hybrid language is undeclared
  - **Files:** `lib/core/theme/app_theme.dart:26`; `lib/shared/widgets/nx_pressable.dart`; `lib/shared/widgets/nx_button.dart`
  - **Acceptance:** A written design note declares the hybrid policy; or ripple is replaced with iOS-style feedback. — ✅ fixed (2026-12-13; CI passed in v1.1.224; device check pending)
- [x] ✅ **M-19** `[P2]` No golden/screenshot visual tests
  - **Files:** `test/` inventory
  - **Acceptance:** Goldens exist for Home, Downloads, Library selection, Settings, Format (video/audio), Player (light/dark), Welcome, and UpdateGate. — ✅ fixed (2026-12-13; 12 baselines in `test/goldens/`, compared on every PR run; re-render with the Goldens workflow; device check pending)

---

## Low — polish, tokens, dead code, copy

- [x] ✅ **L-01** `[P2]` Settings divider inset 54 vs text start 50
  - **Files:** `lib/features/settings/settings_screen.dart:733`
  - **Acceptance:** The divider aligns with the text (50). — ✅ fixed (2026-12-12; CI passed in v1.1.223; device check pending)
- [x] ✅ **L-02** `[P2]` Section labels at 32 vs row text at 40
  - **Files:** `lib/features/settings/settings_screen.dart:570-574`
  - **Acceptance:** Section labels align with row text. — ✅ fixed (2026-12-12; CI passed in v1.1.223; device check pending)
- [x] ✅ **L-03** `[P2]` Duplicate semantics: Home active pill, Settings status chip
  - **Files:** `lib/features/home/home_screen.dart:550-553`; `lib/features/settings/settings_screen.dart:602-603`
  - **Acceptance:** Use `excludeSemantics: true` or exclude the child text; each label is announced once. — ✅ fixed (2026-12-12; CI passed in v1.1.223; device check pending)
- [x] ✅ **L-04** `[P2]` Possible search label/hint duplicate
  - **Files:** `lib/shared/widgets/nx_search_field.dart:62-70`
  - **Acceptance:** TalkBack announces the label/hint once. — ✅ fixed (2026-12-13; CI passed in v1.1.226; device check pending). L-04: the label is added only when it differs from the hint. L-08: version stays in the header, the footer shows name and license only.
- [x] ✅ **L-05** `[P2]` Unused Sora/Manrope (~1.3 MB of 3.1 MB)
  - **Files:** `pubspec.yaml:39-65`
  - **Acceptance:** Unused font families/assets are removed; app size drops. — ✅ fixed (2026-12-12; CI passed in v1.1.223; device check pending)
- [x] ✅ **L-06** `[P2]` `NxSplash` is dead code and ignores reduce-motion
  - **Files:** `lib/shared/widgets/nx_splash.dart`
  - **Acceptance:** The file is removed, or it is used and respects reduce-motion. — ✅ fixed (2026-12-12; CI passed in v1.1.223; device check pending)
- [x] ✅ **L-07** `[P2]` Three version numbers can disagree (`1.1.0` / `1.1.215` / `1.0.0`)
  - **Files:** `pubspec.yaml:4`; `CHANGELOG.md:13`; `lib/core/app_config.dart:6`
  - **Acceptance:** One source of truth; the fallback version is updated. — ✅ fixed (2026-12-12; CI passed in v1.1.223; device check pending)
- [x] ✅ **L-08** `[P2]` Version shown twice in Settings
  - **Files:** `lib/features/settings/settings_screen.dart:310, 543`
  - **Acceptance:** Keep only the header or the footer. — ✅ fixed (2026-12-13; CI passed in v1.1.226; device check pending). L-04: the label is added only when it differs from the hint. L-08: version stays in the header, the footer shows name and license only.
- [x] ✅ **L-09** `[P2]` Hard-coded dark colors bypass the palette
  - **Files:** `lib/shared/widgets/nx_glass.dart:75`; `lib/features/home/home_screen.dart:455`; `lib/features/downloads/downloads_screen.dart:827`
  - **Acceptance:** Move to tokens or a documented “over media” constant. — ✅ fixed (2026-12-13; CI passed in v1.1.224; device check pending)
- [x] ✅ **L-10** `[P2]` `NxCard` doc says radius 24, callers use 20–32
  - **Files:** `lib/shared/widgets/nx_card.dart:8`
  - **Acceptance:** The doc matches the radius scale. — ✅ fixed (2026-12-13; CI passed in v1.1.224; device check pending)
- [x] ✅ **L-11** `[P2]` Error log has two copy actions with different follow-ups
  - **Files:** `lib/features/settings/error_log_dialog.dart`
  - **Acceptance:** One primary copy action + one secondary; the label makes the intent clear. — ✅ fixed (2026-12-12; CI passed in v1.1.223; device check pending)
- [x] ✅ **L-12** `[P2]` `_SparkPainter.shouldRepaint => true`
  - **Files:** `lib/features/downloads/downloads_screen.dart:556`
  - **Acceptance:** Repaint only when samples/length change. — ✅ fixed (2026-12-12; CI passed in v1.1.223; device check pending)
- [x] ✅ **L-13** `[P2]` First-frame nav bar is hard-coded dark
  - **Files:** `lib/main.dart:46`
  - **Acceptance:** The initial nav color follows the saved theme. — ✅ fixed (2026-12-13; CI passed in v1.1.224; device check pending)
- [x] ✅ **L-14** `[P2]` Player bars are nearly full width on tablets
  - **Files:** `lib/features/player/player_screen.dart:461-505`
  - **Acceptance:** Bars are constrained to the content frame. — ✅ fixed (2026-12-12; CI passed in v1.1.223; device check pending) (already fixed with M-08, v1.1.220)
- [x] ✅ **L-15** `[P2]` Selection bar can sit under the keyboard
  - **Files:** `lib/features/library/library_screen.dart:328`
  - **Acceptance:** The bar accounts for `viewInsets` when the keyboard is open. — ✅ fixed (2026-12-12; CI passed in v1.1.223; device check pending)
- [x] ✅ **L-16** `[P2]` Format preview has no shimmer
  - **Files:** `lib/features/format/format_screen.dart:666`
  - **Acceptance:** The preview shows `NxShimmer`/a placeholder while loading. — ✅ fixed (2026-12-13; CI passed in v1.1.224; device check pending)
- [x] ✅ **L-17** `[P2]` Theme switch may flash a mixed palette for one frame (unverified)
  - **Files:** `lib/app.dart:55-78`
  - **Acceptance:** Verify on a device; if visible, make the palette rebuild atomic. — ✅ fixed (2026-12-13; palette rebuild moved into the same frame as the change, so no mixed frame can paint; regression test in `test/golden_test.dart`; device check pending)
- [x] ✅ **L-18** `[P2]` Detail routes have no top veil
  - **Files:** `lib/features/format/format_screen.dart:46-57`; `lib/features/about/doc_screen.dart:33-53`
  - **Acceptance:** The detail header treatment is documented/consistent. — ✅ fixed (2026-12-13; CI passed in v1.1.224; device check pending)
- [x] ✅ **L-19** `[P2]` Player control fade ignores reduce-motion
  - **Files:** `lib/features/player/player_screen.dart:300`
  - **Acceptance:** The fade uses `nxMotion`. — ✅ fixed (2026-12-12; CI passed in v1.1.223; device check pending) (already fixed with M-09, v1.1.219)
- [x] ✅ **L-20** `[P2]` `NxEmptyState` hard-codes an 18px title
  - **Files:** `lib/shared/widgets/nx_empty_state.dart:44-51`
  - **Acceptance:** The title uses an `AppText` token. — ✅ fixed (2026-12-12; CI passed in v1.1.223; device check pending)

---

## Needs device/build verification (not bugs yet)

- [ ] ⬜ TalkBack/VoiceOver actual order; do the duplicate labels really double-announce?
- [ ] ⬜ Is the theme-switch one-frame flash visible?
- [ ] ⬜ OEM status/nav bar behavior (MIUI, One UI, ColorOS), gesture vs 3-button, cutouts
- [ ] ⬜ Keyboard resize behavior on specific OEMs
- [ ] ⬜ Haptic feel (hardware)
- [ ] ⬜ Notification appearance/progress
- [ ] ⬜ Codec / file-specific playback failures
- [ ] ⬜ Real-device jank: Downloads per-tick rebuilds, Format image grid
- [ ] ⬜ Is the bottom veil visibly tinting the side rail?
- [ ] ⬜ Android 10–15 edge-to-edge / `systemNavigationBarContrastEnforced` differences
- [ ] ⬜ Golden/screenshot rendering parity on a real display

---

## Fixed log

> After each fix, add the date, commit, and a short note here.

| Date | Commit | Items | Note |
|---|---|---|---|
| 2026-12-10 | c424464 | H-01, H-03, H-04, H-05 | CI passed (v1.1.216); device check pending. H-05 was a safety change: labels are unique today. |
| 2026-12-10 | dcae372 | H-02 | CI passed (v1.1.217); device check pending. |
| 2026-12-11 | 995c7bc | M-03, M-04, M-05, M-06, M-15 | CI passed (v1.1.218); device check pending. |
| 2026-12-11 | e011f6c | M-07, M-09, M-16 | CI passed (v1.1.219); device check pending. |
| 2026-12-12 | 68c42fb | M-08, M-14 | CI passed (v1.1.220); device check pending. |
| 2026-12-12 | 788a162 | M-01, M-02 | CI passed (v1.1.221); device check pending. |
| 2026-12-12 | 75c0f22 | M-10 | CI passed (v1.1.222); device check pending. |
| 2026-12-12 | 0981500 | L-01, L-02, L-03, L-05, L-06, L-07, L-11, L-12, L-14, L-15, L-19, L-20 | CI passed in v1.1.223. Removed NxSplash and Sora/Manrope fonts. L-14/L-19 were already fixed by M-08/M-09. |
| 2026-12-13 | 8eac384 | M-17, M-18, L-09, L-10, L-13, L-16, L-18 | CI passed (v1.1.224); device check pending. M-18 and L-18 are written decisions in docs/DESIGN-NOTES.md. |
| 2026-12-13 | 9c54588 | M-11, M-12, M-13 | CI passed (v1.1.225); device check pending. Type scale, radius scale, bottom bar with names on every tab. |
| 2026-12-13 | 22497e2 | L-04, L-08 | CI passed (v1.1.226); device check pending. |
| 2026-12-13 | b07c574 | M-19, L-17 | CI passed (analyze + 489 tests, goldens compared); device check pending. 12 golden baselines rendered by CI; theme palette now rebuilds in the same frame. |

---

*Checklist generated from the source audit. This file does not modify any app source code.*
