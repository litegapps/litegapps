// LiteGapps WebUI: pages, data and settings.
//
// The only root command is STATUS_CMD: the module's own read-only script,
// with no arguments. Values from the device are put on the page with
// textContent only, never as HTML.
(function () {
  "use strict";

  const MODDIR = "/data/adb/modules/litegapps";
  const STATUS_CMD = "sh " + MODDIR + "/webroot/scripts/status.sh";

  const LINKS = {
    website: "https://litegapps.github.io",
    channel: "https://t.me/litegapps",
    group: "https://t.me/litegappsgroup"
  };

  // build.sh get_android_version(), plus 19-20 for an app's minimum SDK
  const ANDROID = {
    19: "4.4", 20: "4.4W", 21: "5.0", 22: "5.1", 23: "6.0", 24: "7.0", 25: "7.1", 26: "8.0", 27: "8.1",
    28: "9", 29: "10", 30: "11", 31: "12", 32: "12.1", 33: "13", 34: "14",
    35: "15", 36: "16", 37: "17"
  };

  // The apps the Check page shows. LiteGapps microG (litegappsx) puts microG
  // under the same package names, plus Aurora Store.
  const APPS = [
    { id: "gms", name: "Google Play Services", icon: "hub" },
    { id: "vending", name: "Google Play Store", icon: "shop" },
    { id: "gsf", name: "Google Services Framework", icon: "settings_suggest" }
  ];
  const APPS_MICROG = [
    { id: "gms", name: "microG Services", icon: "hub" },
    { id: "vending", name: "microG Companion", icon: "shop" },
    { id: "gsf", name: "GsfProxy", icon: "settings_suggest" },
    { id: "aurora", name: "Aurora Store", icon: "storefront" }
  ];

  const MANAGERS = {
    magisk: "Magisk", kernelsu: "KernelSU", kernelsu_next: "KernelSU Next",
    apatch: "APatch", android: "Android", recovery: "Recovery"
  };

  const t = (k, v) => I18n.t(k, v);
  const $ = sel => document.querySelector(sel);
  const $$ = sel => Array.from(document.querySelectorAll(sel));

  let data = null;      // key -> value from status.sh
  let failure = null;   // "no-bridge" or an error message
  let loading = false;

  // ---------- helpers ----------

  function el(tag, cls, text) {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text !== undefined && text !== null) e.textContent = text;
    return e;
  }

  function icon(name, cls) {
    return el("i", cls, name);
  }

  function parse(stdout) {
    const out = {};
    stdout.split("\n").forEach(line => {
      const i = line.indexOf("=");
      if (i > 0) out[line.slice(0, i).trim()] = line.slice(i + 1).trim();
    });
    return out;
  }

  function get(key) {
    return (data && data[key]) || "";
  }

  // a litegapps_* value: the info block first, then module.prop (old zips)
  function info(key) {
    if (get("info." + key)) return get("info." + key);
    if (key === "version") return get("module.version");
    if (key === "version_code") return get("module.versionCode");
    if (key === "builder") return get("module.author");
    if (key === "build_status") return get("module.litegapps_status");
    return get("module.litegapps_" + key);
  }

  // LiteGapps microG: the variant in the info block, or the product type in
  // module.prop for a zip without the block
  function isMicrog() {
    return info("variant") === "microg" || get("module.litegapps_type") === "litegappsx";
  }

  function apps() {
    return isMicrog() ? APPS_MICROG : APPS;
  }

  function hasInfo() {
    return !!data && Object.keys(data).some(k => k.startsWith("info."));
  }

  function android(sdk) {
    return ANDROID[sdk] ? "Android " + ANDROID[sdk] + " (SDK " + sdk + ")" : (sdk ? "SDK " + sdk : "");
  }

  function title(s) {
    if (s === "microg") return "microG";
    return s ? s.charAt(0).toUpperCase() + s.slice(1) : "";
  }

  // 2026-12-01T14:03:00Z -> 2026-12-01 14:03 UTC
  function utc(value) {
    const m = /^(\d{4}-\d{2}-\d{2})T(\d{2}:\d{2})/.exec(value || "");
    return m ? m[1] + " " + m[2] + " UTC" : value;
  }

  function installLabel(type) {
    if (type === "systemless") return t("install.systemless");
    if (type === "kopi") return t("install.kopi");
    return type;
  }

  function managerLabel(m) {
    return MANAGERS[m] || m;
  }

  function list(value) {
    return value ? value.split(",").map(s => s.trim()).filter(Boolean) : [];
  }

  function fillRows(target, rows) {
    target.replaceChildren();
    rows.forEach(([key, value]) => {
      if (!value) return;
      const item = el("div", "row-item");
      item.append(el("dt", null, t(key)), el("dd", null, value));
      target.append(item);
    });
  }

  function fillChips(target, names) {
    target.replaceChildren();
    if (!names.length) {
      target.append(el("span", "muted", t("home.none")));
      return;
    }
    names.forEach(n => target.append(el("span", "chip small", n)));
  }

  // ---------- notices ----------

  function notices() {
    const items = [];
    if (failure === "no-bridge") {
      items.push({ kind: "info", icon: "info", title: t("notice.nobridge.title"), text: t("notice.nobridge.text") });
    } else if (failure) {
      items.push({ kind: "error", icon: "error", title: t("notice.error.title"), text: failure });
    }
    if (data) {
      if (get("module.remove")) items.push({ kind: "warn", icon: "delete", text: t("notice.remove") });
      else if (get("module.disable")) items.push({ kind: "warn", icon: "block", text: t("notice.disabled") });
      const type = get("info.install_type");
      if (type === "kopi") items.push({ kind: "warn", icon: "warning", text: t("notice.kopi_active") });
      else if (type === "systemless" && get("kopi.present")) items.push({ kind: "info", icon: "layers", text: t("notice.double") });
      if (!hasInfo() && get("module.version")) items.push({ kind: "info", icon: "info", text: t("notice.noinfo") });
    }
    $$(".notices").forEach(box => {
      box.replaceChildren();
      items.forEach(n => {
        const card = el("article", "notice " + n.kind);
        card.append(icon(n.icon));
        const body = el("div");
        if (n.title) body.append(el("div", "notice-title", n.title));
        body.append(el("div", "notice-text", n.text));
        card.append(body);
        box.append(card);
      });
    });
  }

  // ---------- home ----------

  function renderHome() {
    const variant = info("variant");
    const status = info("build_status");
    $("#hero-variant").textContent = title(variant);
    $("#hero-status").textContent = title(status);
    $("#hero-status").classList.toggle("official", status === "official");
    $("#hero-version").textContent = info("version") || "-";

    const sdk = info("sdk");
    const sub = [];
    if (sdk) sub.push("Android " + (ANDROID[sdk] || info("android") || sdk));
    if (info("arch")) sub.push(info("arch"));
    $("#hero-sub").textContent = sub.length ? sub.join(" · ") : (data || failure ? "-" : t("home.loading"));

    const inst = [installLabel(get("info.install_type")), managerLabel(get("info.install_manager"))].filter(Boolean);
    $("#hero-install").textContent = inst.length ? inst.join(" · ") : "-";

    $("#tile-android").textContent = get("device.android") || "-";
    $("#tile-arch").textContent = info("arch") || get("device.abi") || "-";
    $("#tile-build").textContent = info("build_date") || "-";
    $("#tile-root").textContent = managerLabel(get("device.root")) || "-";

    const comp = info("compression")
      ? info("compression") + (info("compression_level") ? " -" + info("compression_level") : "") +
        (info("zip_level") ? ", zip " + info("zip_level") : "")
      : "";
    const version = [info("version"), info("version_code") && "(" + info("version_code") + ")"].filter(Boolean).join(" ");
    fillRows($("#rows-litegapps"), [
      ["field.version", version],
      ["field.variant", title(variant)],
      ["field.codename", info("codename")],
      ["field.builder", info("builder")],
      ["field.build_status", status],
      ["field.target", [sdk ? android(sdk) : info("android"), info("arch")].filter(Boolean).join(" · ")],
      ["field.supports", [info("target_android") && "Android " + info("target_android"), list(info("target_arch")).join(", ")].filter(Boolean).join(" · ")],
      ["field.type", info("type")],
      ["field.build_date", info("build_date")],
      ["field.build_time", utc(info("build_time"))],
      ["field.build_commit", info("build_commit")],
      ["field.gapps_source", info("gapps_source")],
      ["field.compression", comp],
      ["field.install_type", installLabel(get("info.install_type"))],
      ["field.install_manager", managerLabel(get("info.install_manager"))],
      ["field.install_date", get("info.install_date")],
      ["field.install_time", utc(get("info.install_time"))],
      ["field.zip", info("zip")]
    ]);

    const model = [get("device.brand"), get("device.model")].filter(Boolean).join(" ");
    const root = [managerLabel(get("device.root")), get("device.root_version")].filter(Boolean).join(" ");
    fillRows($("#rows-device"), [
      ["field.model", model],
      ["field.codename_device", get("device.codename")],
      ["field.rom", get("device.rom")],
      ["field.android", get("device.sdk") ? android(get("device.sdk")) : get("device.android")],
      ["field.patch", get("device.patch")],
      ["field.abi", get("device.abi")],
      ["field.kernel", get("device.kernel")],
      ["field.selinux", get("device.selinux")],
      ["field.root", root]
    ]);

    fillChips($("#chips-installed"), list(info("installed") || info("gapps")));
    fillChips($("#chips-removed"), list(get("info.removed")));
    fillChips($("#chips-modules"), list(info("modules")));
    const versions = list(info("apps_version")).map(v => v.replace(":", " "));
    $("#versions-block").hidden = !versions.length;
    fillChips($("#chips-versions"), versions);
  }

  // ---------- check ----------

  function appState(id) {
    if (get(id + ".installed") !== "1") return "missing";
    const ok = get(id + ".enabled") === "1" &&
      get(id + ".mode") === "644" &&
      get(id + ".selinux") === "u:object_r:system_file:s0";
    return ok ? "ok" : "problem";
  }

  function check(ok, text) {
    const row = el("li", "check " + (ok ? "pass" : "fail"));
    row.append(icon(ok ? "check_circle" : "cancel"), el("span", null, text));
    return row;
  }

  function renderCheck() {
    const box = $("#app-cards");
    box.replaceChildren();
    if (!data) {
      $("#summary-icon").textContent = failure ? "error" : "hourglass_empty";
      $("#summary-title").textContent = failure ? t("notice.error.title") : t("home.loading");
      $("#summary-text").textContent = "";
      $("#check-summary").className = "summary";
      return;
    }

    let good = 0;
    const list = apps();
    list.forEach(app => {
      const id = app.id;
      const state = appState(id);
      if (state === "ok") good++;

      const card = el("article", "card app " + state);
      const head = el("div", "app-head");
      const avatar = el("div", "app-icon");
      avatar.append(icon(app.icon));
      const names = el("div", "app-names");
      names.append(el("div", "app-name", app.name), el("div", "app-package", get(id + ".package")));
      const badge = el("span", "chip small state " + state,
        t(state === "ok" ? "check.ok" : state === "missing" ? "check.missing" : "check.problem"));
      head.append(avatar, names, badge);
      card.append(head);

      const checks = el("ul", "checks");
      if (state === "missing") {
        checks.append(check(false, t("check.not_installed")));
      } else {
        checks.append(check(true, t("check.installed")));
        checks.append(check(get(id + ".enabled") === "1", t(get(id + ".enabled") === "1" ? "check.enabled" : "check.disabled")));
        if (get(id + ".path_system")) {
          const mode = get(id + ".mode");
          checks.append(check(mode === "644", mode === "644" ? t("check.mode_ok") : t("check.mode_bad", { mode: mode || "?" })));
          const label = get(id + ".selinux");
          const lok = label === "u:object_r:system_file:s0";
          checks.append(check(lok, lok ? t("check.selinux_ok") : t("check.selinux_bad", { label: label || "?" })));
        } else {
          checks.append(check(false, t("check.no_system")));
        }
      }
      card.append(checks);

      const rows = el("dl", "rows");
      fillRows(rows, [
        ["check.version", get(id + ".version")],
        ["check.min", android(get(id + ".min_sdk"))],
        ["check.target", android(get(id + ".target_sdk"))],
        ["check.path_system", get(id + ".path_system")],
        ["check.path_app", get(id + ".path_app")]
      ]);
      if (rows.childElementCount) card.append(rows);
      box.append(card);
    });

    const all = good === list.length;
    $("#check-summary").className = "summary " + (all ? "ok" : "problem");
    $("#summary-icon").textContent = all ? "verified" : "warning";
    $("#summary-title").textContent = all ? t("check.summary_all") : t("check.summary_bad");
    $("#summary-text").textContent = t("check.summary", { ok: good, total: list.length });
  }

  // ---------- settings ----------

  function renderSettings() {
    $$("#theme-group button").forEach(b => b.classList.toggle("active", b.dataset.value === Theme.choice()));
    $$("#language-group button").forEach(b => b.classList.toggle("active", b.dataset.value === I18n.choice()));
    $("#about-version").textContent = [info("version"), get("module.versionCode") && "(" + get("module.versionCode") + ")"]
      .filter(Boolean).join(" ") || "-";
  }

  function renderProduct() {
    const microg = isMicrog();
    $("#home-eyebrow").textContent = t(microg ? "home.eyebrow_microg" : "home.eyebrow");
    $("#check-eyebrow").textContent = t(microg ? "check.subtitle_microg" : "check.subtitle");
    $("#home-title").textContent = microg ? "LiteGapps microG" : "LiteGapps";
  }

  function render() {
    I18n.apply();
    renderProduct();
    notices();
    renderHome();
    renderCheck();
    renderSettings();
  }

  // ---------- data ----------

  async function load() {
    if (loading) return;
    loading = true;
    $$(".refresh").forEach(b => { b.disabled = true; b.classList.add("spinning"); });
    try {
      const res = await Bridge.exec(STATUS_CMD, 30000);
      const parsed = parse(res.stdout);
      if (!parsed["status.done"]) throw new Error(res.stderr.trim() || "status.sh exited with " + res.code);
      data = parsed;
      failure = null;
    } catch (err) {
      failure = err && err.message === "no-bridge" ? "no-bridge" : String((err && err.message) || err);
    } finally {
      loading = false;
      $$(".refresh").forEach(b => { b.disabled = false; b.classList.remove("spinning"); });
      render();
    }
  }

  // ---------- events ----------

  function showPage(name) {
    $$(".page").forEach(p => p.classList.toggle("active", p.id === "page-" + name));
    $$("#nav a").forEach(a => a.classList.toggle("active", a.dataset.page === name));
    window.scrollTo(0, 0);
  }

  $$("#nav a").forEach(a => a.addEventListener("click", () => showPage(a.dataset.page)));
  $$(".refresh").forEach(b => b.addEventListener("click", load));
  $$("#theme-group button").forEach(b => b.addEventListener("click", () => {
    Theme.set(b.dataset.value);
    renderSettings();
  }));
  $$("#language-group button").forEach(b => b.addEventListener("click", () => {
    I18n.set(b.dataset.value);
    render();
  }));
  $$("[data-link]").forEach(b => b.addEventListener("click", () => {
    const url = LINKS[b.dataset.link];
    if (url) Bridge.openUrl(url);
  }));

  render();
  load();
})();
