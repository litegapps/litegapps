---
paths:
  - "installer/webroot/**"
  - "installer/action.sh"
  - "tools/webui-icons.py"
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
- Theme setting **Auto / Light / Dark** (Auto follows the system and changes
  with it), applied as `body.light` / `body.dark` CSS variables. One colour
  scheme for now (Material 3 tonal spot from seed `#3DDC84`); Yurikey-style
  colour presets may come later.
- Language setting **Auto / English / Indonesia**, every text in both
  languages in `js/i18n.js` (same keys in `en` and `id`).
- Material Symbols icons. Large, airy page titles and generous spacing, like
  Yurikey's home page.
- Phone first: it runs in a WebView on a phone screen, portrait.

## Constraints

- **LiteGapps' own identity.** Take Yurikey's style, never its name, logo,
  wallpaper or texts. Yurikey is GPL-3.0, so code adapted from it (e.g. its
  `bridge.js`) is allowed: keep GPL, and credit Yurikey and BeerCSS in the
  file header and in `webroot/LICENSES.md` (with the license texts). The
  WebUI itself shows **no credits** section (the maintainer, 2026-12-04).
- **Fully offline.** CSS, JS, fonts and icons are bundled in `webroot/`.
  Nothing is loaded from the internet (Yurikey loads Google Fonts; we do not).
  Use the system font or a bundled one, and a subset of the icon font.
- **Root commands only from a fixed list.** Anything that runs through
  `ksu.exec` is a known command or a script in the module, and every value
  put into a command (a package name) is checked first, e.g.
  `^[a-zA-Z0-9._]+$`. Risky actions (disabling GMS, clearing data) ask for
  confirmation.
- **`action.sh` stays as it is.** The WebUI is an addition, not a move: do
  not take its checks out of `action.sh`, shorten it or point it at the
  WebUI. Magisk users without MMRL/KsuWebUI only have the action button, and
  Kopi installs have no WebUI at all (the maintainer, 2026-12-04).
- **The WebUI reads the litegapps info block** of `/system/bin/litegapps`
  (`litegapps-info.md`), the copy Android uses, and shows **every key** of
  it (version and code, codename, variant, built-for Android/arch, build
  status, builder, build date/time, commit, gapps source, compression, zip,
  install mode/manager/date/time, installed and replaced apps, modules), plus
  the other details from `status.sh`: module.prop, the device, the root
  manager and the app checks. Never guess what is installed. A key added to
  the info block gets a row (or chips) on Home, with its text in both
  languages; an older zip without the block falls back to module.prop.

## How it is built

- `make_flashable_litegapps` (`lib/litegapps.sh`) copies `installer/webroot/`
  into the zip root. Magisk/KernelSU unpack it to
  `/data/adb/modules/litegapps/webroot/`; the kopi installer only copies the
  partition trees, so it never reaches `/system`.
- Pages (`index.html`): Home (the info block, device, installed and replaced
  apps), Check (for LiteGapps microG: microG Services, Companion, GsfProxy and
  Aurora Store, see `litegapps-microg.md`; otherwise what `action.sh` checks for GmsCore, Play Store and GSF:
  installed, enabled, file mode 644, `system_file` label, version, min/target
  SDK, paths), Settings (theme, language, about: module version and links).
- The **only root command** is `sh /data/adb/modules/litegapps/webroot/scripts/status.sh`
  (`STATUS_CMD` in `js/app.js`): read-only, no arguments, prints `key=value`
  lines (`info.*`, `module.*`, `device.*`, `<app>.*`, ending `status.done=1`).
  New data goes into that script, not into new commands. It must run under
  mksh, toybox/busybox `sh` and dash: no bash.
- Device values are shown with `textContent` only.
- `css/beer.min.css` is BeerCSS 5.0.3 with its four CDN-backed icon
  `@font-face` rules replaced by one local font. Beer adds `margin-top: 1rem`
  to any following article/heading/p/ul/nav and uses `!important` on `.fill`;
  `style.css` cancels the first inside `main`, and avoids `.fill`.
- `css/material-symbols-rounded.woff2` holds only the icons used (~9 KiB of
  ~520). After using a new icon, run `tools/webui-icons.py <full font>` (see
  its header): it scans `index.html` and `js/*.js` and also keeps each
  icon's `.fill` glyph. Icon names follow the current font (`mobile`, not
  `smartphone`).
- Third-party notices: `webroot/LICENSES.md` and `LICENSE-APACHE-2.0`.

## Testing

- `status.sh`: run it on the host with stub `pm`, `dumpsys`, `getprop` on
  `PATH`, under `sh`, `dash` and `busybox sh`.
- Pages: copy `webroot/` to a folder under the home directory (snap Chromium
  cannot read `/tmp`), add a test-only `window.ksu` mock that returns a
  `status.sh` output, and take `chromium --headless=new --screenshot`
  shots at `--window-size=412,<h>`. Never ship the mock; delete the copy.
- Then a test build (`test-builds.md`), check `unzip -l` shows `webroot/`,
  and delete the test output.
