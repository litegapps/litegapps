// LiteGapps WebUI: texts in English and Indonesian.
// Keep both languages with the same keys. Elements take their text from
// data-i18n="key"; app.js uses t("key", {name: value}) for {name} slots.
(function (global) {
  "use strict";

  const STRINGS = {
    en: {
      "nav.home": "Home",
      "nav.check": "Check",
      "nav.settings": "Settings",
      "action.refresh": "Refresh",

      "home.eyebrow": "Systemless module",
      "home.eyebrow_microg": "Systemless module · microG",
      "home.loading": "Reading the device...",
      "home.litegapps": "LiteGapps",
      "home.device": "Device",
      "home.apps": "Installed apps",
      "home.removed": "ROM apps replaced",
      "home.none": "None",
      "home.tile.android": "Android",
      "home.tile.arch": "Architecture",
      "home.tile.build": "Build date",
      "home.tile.root": "Root manager",

      "field.codename": "Codename",
      "field.variant": "Variant",
      "field.builder": "Builder",
      "field.build_status": "Build status",
      "field.build_date": "Build date",
      "field.gapps_source": "Gapps source",
      "field.compression": "Compression",
      "field.install_type": "Install mode",
      "field.install_manager": "Installed with",
      "field.install_date": "Install date",
      "field.zip": "Zip",
      "field.version": "Version",
      "field.target": "Built for",
      "field.build_time": "Build time",
      "field.build_commit": "Build commit",
      "field.install_time": "Install time",
      "home.modules": "Modules",
      "home.versions": "App versions",
      "field.supports": "Supports",
      "field.type": "Type",
      "field.model": "Model",
      "field.codename_device": "Device",
      "field.rom": "ROM",
      "field.android": "Android",
      "field.patch": "Security patch",
      "field.abi": "CPU ABI",
      "field.kernel": "Kernel",
      "field.selinux": "SELinux",
      "field.root": "Root",

      "install.systemless": "Systemless",
      "install.kopi": "Kopi (system)",

      "notice.nobridge.title": "Open this page from your root manager",
      "notice.nobridge.text": "The WebUI needs KernelSU, KernelSU Next or APatch, or MMRL / KsuWebUI on Magisk, to read the device.",
      "notice.error.title": "Could not read the device",
      "notice.disabled": "This module is disabled. LiteGapps is not loaded until you enable it and reboot.",
      "notice.remove": "This module will be removed on the next reboot.",
      "notice.kopi_active": "Android is using the LiteGapps installed in the system (Kopi), not this module.",
      "notice.double": "LiteGapps is installed twice: in the system (Kopi) and as this module. Android uses this module.",
      "notice.noinfo": "This zip has no LiteGapps info block yet; some details come from module.prop.",

      "check.title": "Check",
      "check.subtitle": "Whether Google apps are installed correctly",
      "check.subtitle_microg": "Whether microG is installed correctly",
      "check.summary": "{ok} of {total} apps are fine",
      "check.summary_all": "Everything is installed correctly",
      "check.summary_bad": "Something needs attention",
      "check.ok": "OK",
      "check.problem": "Problem",
      "check.missing": "Not installed",
      "check.installed": "Package installed",
      "check.not_installed": "Package not found",
      "check.enabled": "App enabled",
      "check.disabled": "App disabled",
      "check.mode_ok": "File permission 644",
      "check.mode_bad": "File permission is {mode}, not 644",
      "check.selinux_ok": "SELinux label system_file",
      "check.selinux_bad": "SELinux label is {label}",
      "check.no_system": "No copy on the system partition",
      "check.version": "Version",
      "check.min": "Minimum Android",
      "check.target": "Target Android",
      "check.path_system": "System path",
      "check.path_app": "App path",

      "settings.title": "Settings",
      "settings.theme": "Theme",
      "settings.theme_desc": "Follow the system, or always light or dark",
      "settings.theme.auto": "Auto",
      "settings.theme.light": "Light",
      "settings.theme.dark": "Dark",
      "settings.language": "Language",
      "settings.language_desc": "Auto follows the device language",
      "settings.language.auto": "Auto",
      "settings.about": "About",
      "settings.about_text": "A small, systemless Google Apps package for Android.",
      "settings.version": "Module version",
      "settings.links": "Links",
      "settings.website": "Website",
      "settings.channel": "Telegram channel",
      "settings.group": "Telegram group"
    },

    id: {
      "nav.home": "Beranda",
      "nav.check": "Periksa",
      "nav.settings": "Pengaturan",
      "action.refresh": "Muat ulang",

      "home.eyebrow": "Modul systemless",
      "home.eyebrow_microg": "Modul systemless · microG",
      "home.loading": "Membaca perangkat...",
      "home.litegapps": "LiteGapps",
      "home.device": "Perangkat",
      "home.apps": "Aplikasi terpasang",
      "home.removed": "Aplikasi ROM yang diganti",
      "home.none": "Tidak ada",
      "home.tile.android": "Android",
      "home.tile.arch": "Arsitektur",
      "home.tile.build": "Tanggal build",
      "home.tile.root": "Root manager",

      "field.codename": "Nama kode",
      "field.variant": "Varian",
      "field.builder": "Pembuat",
      "field.build_status": "Status build",
      "field.build_date": "Tanggal build",
      "field.gapps_source": "Sumber gapps",
      "field.compression": "Kompresi",
      "field.install_type": "Mode instalasi",
      "field.install_manager": "Dipasang dengan",
      "field.install_date": "Tanggal pasang",
      "field.zip": "Zip",
      "field.version": "Versi",
      "field.target": "Dibuat untuk",
      "field.build_time": "Waktu build",
      "field.build_commit": "Commit build",
      "field.install_time": "Waktu pasang",
      "home.modules": "Modul",
      "home.versions": "Versi aplikasi",
      "field.supports": "Mendukung",
      "field.type": "Tipe",
      "field.model": "Model",
      "field.codename_device": "Perangkat",
      "field.rom": "ROM",
      "field.android": "Android",
      "field.patch": "Patch keamanan",
      "field.abi": "CPU ABI",
      "field.kernel": "Kernel",
      "field.selinux": "SELinux",
      "field.root": "Root",

      "install.systemless": "Systemless",
      "install.kopi": "Kopi (system)",

      "notice.nobridge.title": "Buka halaman ini dari root manager",
      "notice.nobridge.text": "WebUI butuh KernelSU, KernelSU Next atau APatch, atau MMRL / KsuWebUI di Magisk, untuk membaca perangkat.",
      "notice.error.title": "Gagal membaca perangkat",
      "notice.disabled": "Modul ini dinonaktifkan. LiteGapps tidak dimuat sampai Anda mengaktifkannya dan reboot.",
      "notice.remove": "Modul ini akan dihapus saat reboot berikutnya.",
      "notice.kopi_active": "Android memakai LiteGapps yang terpasang di system (Kopi), bukan modul ini.",
      "notice.double": "LiteGapps terpasang dua kali: di system (Kopi) dan sebagai modul ini. Android memakai modul ini.",
      "notice.noinfo": "Zip ini belum punya blok info LiteGapps; sebagian detail diambil dari module.prop.",

      "check.title": "Periksa",
      "check.subtitle": "Apakah aplikasi Google terpasang dengan benar",
      "check.subtitle_microg": "Apakah microG terpasang dengan benar",
      "check.summary": "{ok} dari {total} aplikasi baik",
      "check.summary_all": "Semua terpasang dengan benar",
      "check.summary_bad": "Ada yang perlu diperhatikan",
      "check.ok": "Baik",
      "check.problem": "Masalah",
      "check.missing": "Tidak terpasang",
      "check.installed": "Paket terpasang",
      "check.not_installed": "Paket tidak ditemukan",
      "check.enabled": "Aplikasi aktif",
      "check.disabled": "Aplikasi dinonaktifkan",
      "check.mode_ok": "Izin file 644",
      "check.mode_bad": "Izin file {mode}, bukan 644",
      "check.selinux_ok": "Label SELinux system_file",
      "check.selinux_bad": "Label SELinux {label}",
      "check.no_system": "Tidak ada salinan di partisi system",
      "check.version": "Versi",
      "check.min": "Android minimum",
      "check.target": "Android target",
      "check.path_system": "Lokasi system",
      "check.path_app": "Lokasi aplikasi",

      "settings.title": "Pengaturan",
      "settings.theme": "Tema",
      "settings.theme_desc": "Ikuti sistem, atau selalu terang atau gelap",
      "settings.theme.auto": "Otomatis",
      "settings.theme.light": "Terang",
      "settings.theme.dark": "Gelap",
      "settings.language": "Bahasa",
      "settings.language_desc": "Otomatis mengikuti bahasa perangkat",
      "settings.language.auto": "Otomatis",
      "settings.about": "Tentang",
      "settings.about_text": "Paket Google Apps kecil dan systemless untuk Android.",
      "settings.version": "Versi modul",
      "settings.links": "Tautan",
      "settings.website": "Situs web",
      "settings.channel": "Kanal Telegram",
      "settings.group": "Grup Telegram"
    }
  };

  const KEY = "lg.language";
  const LANGS = ["auto", "en", "id"];

  function choice() {
    const v = localStorage.getItem(KEY);
    return LANGS.includes(v) ? v : "auto";
  }

  function current() {
    const c = choice();
    if (c !== "auto") return c;
    return /^(id|in)\b/i.test(navigator.language || "") ? "id" : "en";
  }

  function t(key, vars) {
    const lang = current();
    let s = (STRINGS[lang] && STRINGS[lang][key]) || STRINGS.en[key] || key;
    if (vars) s = s.replace(/\{(\w+)\}/g, (m, k) => (k in vars ? String(vars[k]) : m));
    return s;
  }

  function apply(root) {
    document.documentElement.lang = current();
    (root || document).querySelectorAll("[data-i18n]").forEach(el => {
      el.textContent = t(el.dataset.i18n);
    });
    (root || document).querySelectorAll("[data-i18n-label]").forEach(el => {
      el.setAttribute("aria-label", t(el.dataset.i18nLabel));
      el.title = t(el.dataset.i18nLabel);
    });
  }

  function set(lang) {
    if (!LANGS.includes(lang)) return;
    localStorage.setItem(KEY, lang);
    apply();
  }

  global.I18n = { t, apply, set, choice, current };
})(window);
