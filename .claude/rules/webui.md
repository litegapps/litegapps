---
paths:
  - "installer/webroot/**"
  - "installer/action.sh"
---

# WebUI of the systemless module

The maintainer's decision (2026-12-04): the WebUI is designed in **modern
Google Material 3** (Material You), in the style of Yurikey Manager
(https://github.com/Yurii0307/yurikey). It ships in the zip as `webroot/` (source:
`installer/webroot/`) and is used only by the systemless module, through the
root manager's WebUI (KernelSU, KernelSU Next, APatch; MMRL or KsuWebUI on
Magisk). Kopi installs have no WebUI.

## Design

- Material 3 throughout, with **BeerCSS** (MIT), as Yurikey uses: rounded
  cards, a bottom navigation bar, filled/tonal buttons, chips, switches and
  dialogs from Material 3, not hand-made look-alikes.
- Dark, light and follow-the-system themes, with colour presets (Yurikey has
  ocean, rose, forest, sunset, violet), applied through CSS variables.
- Material Symbols icons. Large, airy page titles and generous spacing, like
  Yurikey's home page.
- Phone first: it runs in a WebView on a phone screen, portrait.

## Constraints

- **LiteGapps' own identity.** Take Yurikey's style, never its name, logo,
  wallpaper or texts. Yurikey is GPL-3.0, so code adapted from it (e.g. its
  `bridge.js`) is allowed: keep GPL, and credit Yurikey and BeerCSS on the
  About page and in the file header.
- **Fully offline.** CSS, JS, fonts and icons are bundled in `webroot/`.
  Nothing is loaded from the internet (Yurikey loads Google Fonts; we do not).
  Use the system font or a bundled one, and a subset of the icon font.
- **Root commands only from a fixed list.** Anything that runs through
  `ksu.exec` is a known command or a script in the module, and every value
  put into a command (a package name) is checked first, e.g.
  `^[a-zA-Z0-9._]+$`. Risky actions (disabling GMS, clearing data) ask for
  confirmation.
- Read what is installed from the litegapps info block in
  `/system/bin/litegapps` (`litegapps-info.md`), not from guesses.
