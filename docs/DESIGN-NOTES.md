# Design notes

Short, written decisions about how Nexbyte looks and feels, so they are not guessed again.

## Touch feedback (UI checklist M-18)

Nexbyte is deliberately a **hybrid** of an iOS-like look and Android behavior:

- **Look:** iOS-like. Inter font, rounded solid cards, hairline borders, one check-mark style, no elevation shadows on cards.
- **Press feedback:** two layers, on purpose.
  - A small scale-down while a finger is down (`NxPressable`, `NxButton`). This is the iOS-like part.
  - A Material ink ripple on tappable rows (`InkWell`, `splashFactory: InkRipple`). Android users expect it, and it shows exactly where the tap landed on a long row.
- **Rule:** a new tappable card or row uses both. A control that must feel quiet (for example the player controls over a video) may use the scale only.

If the ripple is ever dropped, change `splashFactory` in `lib/core/theme/app_theme.dart` and review every `InkWell`.

## Surfaces (UI checklist M-17)

`NxGlass` is the only surface. `NxGlass.liquid = false` (the default) means **every** surface is solid, including the floating bottom navigation bar: no blur, no see-through gradient. `liquid = true` turns on the frosted look everywhere at once, including the bottom bar.

Surfaces over a video or photo use `NxGlass.overMediaFill` / `overMediaBorder`. They stay dark in both themes on purpose.

## Detail screens (UI checklist L-18)

Full-screen detail routes (Format, About documents) have no top veil: they use a plain header row inside `NxContentFrame`, because their content does not scroll under the status bar. The Home, Downloads, Library and Settings tabs use the top veil because their lists do.

## Type and corner scales (UI checklist M-11, M-12)

- Font sizes come from `AppText` (`caption` 11 ... `large` 16, `sheetTitle` 19, `titleSize` 26, `largeTitleSize` 30, `hero` 34, `heroNumber` 44). Do not write a size number in a screen; pick the nearest step.
- Corner radii come from `AppRadius` (`card` 24, `sheet` 28, `pill` 999). Radii of bars, dots and round buttons that equal half of the element's height are the exception.

## Navigation bars (UI checklist M-13)

Bottom and side bars show every tab as an icon with its name (11px), on the same solid material. The selected tab sits on the accent pill.
