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
