---
paths:
  - "installer/**"
  - "lib/litegapps.sh"
---

# litegapps info block in /system/bin/litegapps

The installed `/system/bin/litegapps` carries a block of `litegapps_*` lines
describing that install. It is a **contract with Lico** (lico-source), which
reads it without root: it is the only LiteGapps file an app can read, since a
custom `ro.litegapps.*` prop would get the `default_prop` label, which apps
cannot read. Do not switch it to props.

It is written in two parts:

1. **Build**: `_litegapps_write_info` in `lib/litegapps.sh` (called just
   before `make_zip`) replaces the template's `# @LITEGAPPS_INFO@` line in the
   zip's `bin/litegapps`. It writes version, code, codename, variant, arch,
   sdk, android, build status/builder/date/time/commit, zip name, gapps
   source, compression and level, zip level, `litegapps_gapps` and
   `litegapps_modules`. It leaves `# @LITEGAPPS_INSTALL_INFO@`.
2. **Installer**: `write_litegapps_info` in `installer/customize.sh` fills
   that line with `install_type`, `install_manager`, install date/time,
   `litegapps_installed` and `litegapps_removed`. If the build part is
   missing (an older zip), it writes the whole block from `module.prop`.

Keep these, or Lico breaks or the script breaks:

- Names use `_`, never `.`. The lines are shell, and `a.b=c` runs as a
  command on every start of the menu.
- The `# >>> litegapps info` and `# <<< litegapps info` marker lines.
- Every value is filtered to `[A-Za-z0-9._,:-]`, in both the build and the
  installer, so nothing can break or run in the script. Lists are comma
  separated.
- Adding a key is fine. Renaming or removing one needs the same change in Lico.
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
