// LiteGapps WebUI: theme mode (auto / light / dark).
// Loaded first thing in <body>, so the page never flashes the wrong theme.
// BeerCSS reads the colours from body.light / body.dark (css/style.css).
(function (global) {
  "use strict";

  const KEY = "lg.theme";
  const MODES = ["auto", "light", "dark"];
  const media = global.matchMedia ? global.matchMedia("(prefers-color-scheme: dark)") : null;

  function choice() {
    const v = localStorage.getItem(KEY);
    return MODES.includes(v) ? v : "auto";
  }

  function resolved() {
    const c = choice();
    if (c !== "auto") return c;
    return media && media.matches ? "dark" : "light";
  }

  function apply() {
    const mode = resolved();
    document.body.classList.toggle("dark", mode === "dark");
    document.body.classList.toggle("light", mode === "light");
    const meta = document.querySelector('meta[name="theme-color"]');
    if (meta) meta.content = getComputedStyle(document.body).getPropertyValue("--surface").trim() || (mode === "dark" ? "#101510" : "#f6fbf3");
  }

  function set(mode) {
    if (!MODES.includes(mode)) return;
    localStorage.setItem(KEY, mode);
    apply();
  }

  if (media) {
    const onChange = () => { if (choice() === "auto") apply(); };
    if (media.addEventListener) media.addEventListener("change", onChange);
    else if (media.addListener) media.addListener(onChange);
  }

  global.Theme = { apply, set, choice, resolved };
  apply();
})(window);
