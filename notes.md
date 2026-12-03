# Notes

Findings and decisions that are not obvious from the code. Newest first.

## 2026-12-04 - Installed LiteGapps info in /system/bin/litegapps, for Lico

**Decision (maintainer):** what is installed is written into the existing
`/system/bin/litegapps` rather than a new file or `ro.*` props. Lico already
looks for that file (`RomInfo.LITEGAPPS_BIN`). The build writes as much as it
knows (`_litegapps_write_info` in `lib/litegapps.sh`) and the installer adds
what only the device knows (`write_litegapps_info` in `installer/customize.sh`).

```
# >>> litegapps info: written by the build and the installer, read by Lico. Do not edit.
litegapps_version=v5.1                      <- build
litegapps_version_code=51
litegapps_codename=stable
litegapps_variant=lite
litegapps_arch=arm64
litegapps_sdk=37
litegapps_android=17.0
litegapps_build_status=official
litegapps_builder=wahyu6070
litegapps_build_date=2026-12-04             (local date, as in the zip name)
litegapps_build_time=2026-12-03T22:39:35Z   (UTC)
litegapps_build_commit=e4837bd
litegapps_zip=LiteGapps-arm64-17.0-20261204-official.zip
litegapps_gapps_source=37-lite
litegapps_compression=xz
litegapps_compression_level=9
litegapps_zip_level=9
litegapps_gapps=GmsCore,GoogleServicesFramework,Phonesky
litegapps_modules=
litegapps_install_type=kopi                 <- installer (or systemless)
litegapps_install_manager=recovery          (magisk/kernelsu/kernelsu_next/apatch/android)
litegapps_install_date=2026-12-04
litegapps_install_time=2026-12-04T01:02:03Z
litegapps_installed=GmsCore,GoogleServicesFramework,Phonesky
litegapps_removed=ManagedProvisioning,Provision
# <<< litegapps info
```

The build part above comes from a real build of lite arm64/37 (2026-12-04).
The install part is an example.

- `litegapps_installed` lists the app folders that really went in, which can
  differ from `litegapps_gapps` + `litegapps_modules` (MIUI skips SetupWizard,
  `litegapps.config` can turn packages off).
- `litegapps_removed` comes from `list-package-remove` for kopi, and from the
  debloat entries for systemless (`.replace` for Magisk, a char device for
  KernelSU/APatch). It shares the kopi gap noted below for Provision: after a
  second flash the names are no longer known.

- Why not props: AOSP (main) gives an unlisted name like `ro.litegapps.*` the
  `default_prop` label, and no rule lets a normal app read it, so Lico without
  root would see nothing. Not checked per Android version.
- Why `_` and not `.`: the lines are in a shell script, and `litegapps.version=x`
  would run as a command (`not found`) every time the menu starts.
- **Kopi and systemless installed at the same time:** each install writes its
  own copy. The systemless module's copy is mounted over `/system/bin/litegapps`
  while the module is enabled, so the visible block always names the install
  Android is really using. If the module is disabled or removed, the kopi copy
  shows again. The installer warns when it finds the other install
  (`warn_other_install`). Lico can see a kopi install even when the module
  hides it: `/system/etc/kopi/modules/litegapps/module.prop` can be read
  without root.
- Zips built before this have no block. A zip whose build part is missing gets
  the whole block from `module.prop` at install time, under the shebang if
  the menu script has no marker. Old zips get `build_date` from
  `date=DD-MM-YYYY` and an empty `build_status`.
- Lico still has to be changed to read the block (lico-source, not done). It
  should fall back to "LiteGapps, version unknown" when the block is missing,
  as happens for old zips and the old LiteGapps Controller module.
- Tested 2026-12-04. Three real builds of lite arm64/37 (xz 9, brotli 1,
  brotli 1 with `build_status=test`) put the build part into the zip's
  `bin/litegapps`, which still passes `sh -n`. The installer part was tested
  on the host with `busybox sh` and `dash`: Magisk `.replace` and KernelSU char
  device debloat, kopi `list-package-remove`, the 2026-10-01 template and
  `module.prop`, and a value carrying `$(...)` (filtered out). **Not yet
  tested on a device**, and not with a variant that has modules (core needs
  the package source, which is not on this tree).

## 2026-11-11 - PixelSetupWizard removed from Android 17 (arm64/37)

**Decision (maintainer):** PixelSetupWizard (`com.google.android.pixel.setupwizard`,
`system_ext/priv-app/SetupWizardPixelPrebuilt`) is no longer shipped for
Android 17. On LineageOS it force-closes during setup, most likely because it
clashes with LineageOS' own setup wizard (`LineageSetupWizard`). Google
SetupWizard (`com.google.android.setupwizard`) stays.

How it is removed: in the package source `files-server/package/arm64/37.zip`
(changed 2026-10-12) the package moved from `core/PixelSetupWizard/` to
`gapps_etc/PixelSetupWizard/`. No variant copies `gapps_etc/`
(`_litegapps_prep_modules` in `lib/litegapps.sh` only uses `core/`, `gapps/`
and `go/`), so it is out of every arm64/37 build. The panel's package lists
(`package_lists`) are empty, i.e. not involved.

- It affects every variant with `modules=true` (core, pixel, micro, nano, basic,
  user, go): they all take the `core/` modules. lite and superlite have
  `modules=false` and never had it.
- **The releases on the FRS dated 2026-10-01 for arm64/37 still contain it**
  (core, go, micro, pixel, nano, basic, user). Only lite and superlite were
  rebuilt since (2026-10-12). A rebuild of arm64/37 is needed for the fix to
  reach users.
- Do not move it back to `core/` without testing a setup on LineageOS. It is
  still in `core/` for other SDKs (e.g. arm64/36). Check them before
  rebuilding, if LineageOS users report the same crash there.

## 2026-11-11 - Analysis of `LiteGapps-core-arm64-17.0-20261001-official.zip`

Downloaded from the FRS (MD5 `52d7a470ad47be3dce1504e03a149f8e`, matches
`web/api/litegapps/arm64/37.json`), unpacked and checked with `aapt2`.

Contents:

| Part | Package | Version | targetSdk | Partition |
|---|---|---|---|---|
| base | GmsCore `com.google.android.gms` | 26.15.32 | 37 | product |
| base | Phonesky `com.android.vending` | 50.7.34-31 | 36 | product |
| base | GSF `com.google.android.gsf` | 17 | 37 | system_ext |
| base | Calendar / Contacts sync adapters | 2024.14 / 12 | 34 / 31 | product |
| module | SetupWizard `com.google.android.setupwizard` | 235.751727206 | 35 | product |
| module | PixelSetupWizard `com.google.android.pixel.setupwizard` | 1.36.876621435 | 36 | system_ext |
| module | GoogleRestore `com.google.android.apps.restore` | 1.0.882455745 | 36 | product |
| module | PartnerSetup `com.google.android.partnersetup` | 100.740061114 | 36 | product |
| module | GoogleExtShared, Common (permission/sysconfig xml) | - | - | product |

`module.prop`: `litegapps_variant=core`, `litegapps_arch=arm64`,
`litegapps_sdk=37`, v5.0. `bin/27-litegapps.sh` is identical to
`installer/27-litegapps.sh`. No symlinks anywhere in the payload.

What is fine:

- **Privileged permission allowlists are complete.** Every app in a `priv-app`
  folder has an allowlist in its own partition's `etc/permissions`, and every
  `android.permission.*` it requests is in it. A missing allowlist entry is not
  the cause of a Setup Wizard crash on this zip.
- `privapp-permissions-google-se.xml` and `com.google.android.gsf.xml` ship
  identically in both `product/` and `system_ext/`. That is harmless:
  allowlists only apply to apps in the same partition.
- The `Common` module repeats the base's `etc/` files byte for byte, except
  `product/framework/com.google.android.dialer.support.jar` (same size, different
  content; the module's copy wins because it is installed after the base).

Bug found (not fixed yet):

- **`files.tar.xz` is packed twice.** The zip carries the same 113 MiB archive
  at the root and in `files/` (the installer only reads `files/`). That is why
  this core zip is 245 MiB and not ~132 MiB. Cause, in `lib/litegapps.sh`: the
  zip is made from `$tmp` (`tmp77=$tmp`). With `litegapps.tar=multi`, the
  variant that misses the cache runs `make_archive`, which writes
  `$tmp/files.tar.xz` and then copies it into `tmp_files/`.
  `make_flashable_litegapps` then sees the cache and copies that copy into
  `$tmp/files/`. It only deletes `$tmp/files.tar.xz` in the non-cache branch,
  so the root copy is zipped too.
- It hits a variant that misses the cache, i.e. usually the **first variant
  built per gapps source of a target**. On 2026-11-12 the central directory of
  every newest release in `web/api/litegapps` was read with HTTP range
  requests: **61 zips** have both `files.tar.xz` and `files/files.tar.xz`. They
  are:
  - lite on every arm (24-25, 27-36), x86 (24-30, 33) and x86_64 (24-37) target;
  - arm64: lite 29-36, and core 24-33 and 35-37;
  - superlite arm64/33; user arm64/34-35; micro arm64/36-37; core x86/33.

  arm/26 lite could not be read. All of them are 2026-10-01/02 releases, except
  x86/33 (2026-09-21). The arm64/37 lite and superlite rebuilt on 2026-10-12 are
  clean. Each affected zip is one compressed gapps archive larger than it needs
  to be (~50-113 MiB). Fix: delete `$tmp/files.tar.<compression>` in both
  branches, then rebuild the affected targets.

## Open: Setup Wizard force-closes after a ROM update (addon.d restore)

Reported 2026-10-27 with the core variant. The analysis and the list of
suspects are in the `CLAUDE.md` handoff section. Logs from the device are still
needed. The zip itself checks out (see above), so the restore by
`27-litegapps.sh` remains the main suspect: folder permissions and SELinux
labels, `setupwizard.theme`, and no SDK check. PixelSetupWizard clashing with
LineageSetupWizard (above) is a further candidate, if that report was on
LineageOS.
