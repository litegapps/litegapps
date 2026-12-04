#!/usr/bin/env python3
"""Cut the WebUI's icon font down to the icons it uses.

The systemless module's WebUI (installer/webroot/) must work offline, so it
ships its own Material Symbols Rounded font, and the full font is ~520 KiB.
This keeps only the glyphs of icon names that appear in index.html (<i>name</i>)
and in js/*.js (any quoted word that is an icon name), plus the letters the
ligatures are typed with. Run it again after using a new icon.

Needs fontTools and brotli (pip install fonttools brotli) and the full font,
e.g. from the BeerCSS package the WebUI uses:

    npm pack beercss@5.0.3 && tar -xzf beercss-5.0.3.tgz
    python3 tools/webui-icons.py package/dist/cdn/material-symbols-rounded.woff2
"""
import pathlib
import re
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = pathlib.Path(__file__).resolve().parent.parent / "installer" / "webroot"
OUT = ROOT / "css" / "material-symbols-rounded.woff2"


def wanted_words():
    words = set()
    html = (ROOT / "index.html").read_text(encoding="utf-8")
    words.update(re.findall(r"<i[^>]*>\s*([a-z0-9_]+)\s*</i>", html))
    for js in sorted((ROOT / "js").glob("*.js")):
        text = js.read_text(encoding="utf-8")
        words.update(re.findall(r"[\"']([a-z][a-z0-9_]*)[\"']", text))
    return words


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    source = sys.argv[1]
    names = set(TTFont(source).getGlyphOrder())
    icons = sorted(w for w in wanted_words() if w in names and len(w) > 1)
    # the FILL axis swaps an icon for its "<name>.fill" glyph
    glyphs = icons + [w + ".fill" for w in icons if w + ".fill" in names]
    letters = "abcdefghijklmnopqrstuvwxyz0123456789_"

    options = subset.Options()
    options.flavor = "woff2"
    options.layout_features = ["*"]
    # keep only the ligature rules whose result is one of the icons
    options.layout_closure = False
    options.name_IDs = ["*"]
    options.notdef_outline = True
    font = TTFont(source)
    sub = subset.Subsetter(options)
    sub.populate(glyphs=glyphs, text=letters)
    sub.subset(font)
    font.flavor = "woff2"
    font.save(OUT)
    print(f"{len(icons)} icons, {OUT.stat().st_size} bytes -> {OUT}")
    print(" ".join(icons))


if __name__ == "__main__":
    main()
