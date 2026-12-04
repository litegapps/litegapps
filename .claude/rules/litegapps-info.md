---
paths:
  - "installer/**"
  - "lib/litegapps.sh"
  - "lib/litegappsx.sh"
---

# litegapps info block in /system/bin/litegapps

The installed `/system/bin/litegapps` carries a block of `litegapps_*` lines
describing that install. It is a **contract with Lico** (lico-source), which
reads it without root: it is the only LiteGapps file an app can read, since a
custom `ro.litegapps.*` prop would get the `default_prop` label, which apps
cannot read. Do not switch it to props.

It is written in **two steps**, both always (the maintainer's rule,
2026-12-04). Neither may be skipped for any product or install mode:

1. **Build, into the tmp build tree before the zip is made**, for **both
   products**: `_litegapps_write_info` (`lib/litegapps.sh`, LiteGapps) and
   `_litegappsx_write_info` (`lib/litegappsx.sh`, LiteGapps microG) replace
   the template's `# @LITEGAPPS_INFO@` line in `$tmp77/bin/litegapps`, called
   just before `make_zip`. So every zip already carries who built it, when,
   which variant and the rest, before it is installed anywhere. LiteGapps
   writes version, code, codename, variant, arch, sdk, android, build
   status/builder/date/time/commit, zip name, gapps source, compression and
   level, zip level, `litegapps_gapps` and `litegapps_modules`; microG the
   same without arch/sdk/android (see below). Both leave
   `# @LITEGAPPS_INSTALL_INFO@`.
2. **Installer, for both install modes**: `write_litegapps_info` in
   `installer/customize.sh` fills that line with `install_type`,
   `install_manager`, install date/time, `litegapps_installed` and
   `litegapps_removed` (plus the device's arch/sdk/android for microG). It is
   called unconditionally on `$MODPATH/system/bin/litegapps`:
   - **systemless**: `$MODPATH` is the module, so the file is the module's
     `/system/bin/litegapps`;
   - **kopi (non-systemless)**: the kopi `update-binary` sources
     `customize.sh` first (that writes the block into `$kopi/system/bin/`),
     then records `list_install_system` and only then copies `system/` to
     the partition. Keep that order.
   If the build part is missing (an older zip), it writes the whole block
   from `module.prop`.

Keep these, or Lico breaks or the script breaks:

- Names use `_`, never `.`. The lines are shell, and `a.b=c` runs as a
  command on every start of the menu.
- The `# >>> litegapps info` and `# <<< litegapps info` marker lines.
- Every value is filtered to `[A-Za-z0-9._,:-]`, in both the build and the
  installer, so nothing can break or run in the script. Lists are comma
  separated.
- Adding a key is fine. Renaming or removing one needs the same change in Lico.
- **LiteGapps microG** (`lib/litegappsx.sh`, `_litegappsx_write_info`) writes
  the same build part for its universal zip, with `litegapps_type=litegappsx`,
  `litegapps_target_arch` / `litegapps_target_sdk` / `litegapps_target_android`
  (what it supports) and `litegapps_apps_version` (`apps.version` in
  `core/litegappsx/microg/config`) instead of `litegapps_arch` / `_sdk` /
  `_android`. When the build part has no `litegapps_arch=`, the installer adds
  the device's `litegapps_arch`, `litegapps_sdk` and `litegapps_android` to
  the install part, so Lico finds them in every install.
- The systemless WebUI reads the block too (`installer/webroot/scripts/status.sh`
  prints it as `info.<key>`) and shows every key; a new key also gets a row
  there (`webui.md`).
- Each install writes its own copy. With kopi and systemless installed at
  once, the visible copy (the module's, while it is enabled) names the install
  Android uses, and `warn_other_install` warns.
- For kopi the file is in `list_install_system`, so addon.d carries it across
  ROM updates. Nothing in `27-litegapps.sh` writes it.

After a change: run `sh -n` on the result, and do a test build (see
`test-builds.md`) and read the block from the zip:

```bash
unzip -p <zip> bin/litegapps | sed -n '/>>> litegapps info/,/<<< litegapps info/p'
```
