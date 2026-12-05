---
paths:
  - "lib/litegappsx.sh"
  - "core/litegappsx/**"
---

# LiteGapps microG (litegappsx)

The second product: microG in place of Google Play Services, built by
`lib/litegappsx.sh` from `core/litegappsx/microg/`. Off by default
(`litegappsx.build=false`); build it with `bash build.sh make litegappsx`.

## What it is

- **One universal zip** for every arch and SDK, not one per target:
  `output/litegappsx/microg/v<version>/LiteGappsX-MicroG-v<version>-<status>.zip`.
  It carries `bin/` for arm, arm64, x86 and x86_64 (the installer stops when
  `bin/<device arch>` is missing) and writes no `litegapps_arch` /
  `litegapps_sdk` into `module.prop`, so the installer takes the device's own
  for the litegapps info block. `litegapps_variant=microg`,
  `litegapps_type=litegappsx`.
- The version is LiteGapps' own (`version` / `version.code`), as every
  microG release has been (v3.2, v4.8, v5.1).
- At install, `litegappsx()` in `installer/customize.sh` merges
  `cross_sdk/<device sdk>` + `arch/<arch>` (optional, unused) +
  `cross_system`; from SDK 29 everything goes under `system/product`.
  `cross_system` is copied last, so its `com.google.android.gms.xml` replaces
  the Google one from `cross_sdk`.

## Sources

`core/litegappsx/microg/{gapps,files}` (gitignored), restored from
`files-server/litegappsx/microg/{sdk,cross_system}.zip` on SourceForge with
`fetch_source` (Drive mirror first when it is on). The old source,
gitlab.com/litegapps, no longer exists (checked 2026-12-04), nor does the
FRS's `litegapps++/` folder.

- `cross_system/system/priv-app/`: GmsCore (microG Services), Phonesky
  (microG Companion), GoogleFrameworkServices (GsfProxy), Aurora (Aurora
  Store), and `etc/permissions/<package>.xml` + `default-permissions`.
- `cross_sdk/<sdk>/`: Google's framework files for that Android (permissions,
  sysconfig, maps/media-effects jars), taken from the **pixel** variant's
  gapps of that SDK: `system/product/{etc,framework}` of
  `core/litegapps/pixel/gapps/arm64/<sdk>`. 24-37, the supported range.

## Updating the apps

1. Take the releases from GitHub `microg/GmsCore` (and `microg/GsfProxy`):
   the **plain** `com.google.android.gms-<code>.apk` and
   `com.android.vending-<code>.apk`, never the `-hw` ones (those are for
   Huawei's stock EMUI/HarmonyOS; v4.8 shipped `-hw` by mistake) nor
   `-user`. Check each against its `.asc` with the microG key
   `22F7 96D6 E62E 6625 A0BC EFEA 7F97 9A66 F3E0 8422`. Aurora comes from the
   AuroraOSS GitLab release. Check the signing certificate matches the
   previous APK, or updating an installed device breaks.
2. Copy them over the APKs in `cross_system/system/priv-app/<Dir>/<Dir>.apk`.
3. **Write the privapp permission XMLs again** with the organization's
   builder, `github.com/litegapps/litegapps-permissions` (`make.sh`, see
   `litegapps-org.md`): put the four APKs in its `input/` folder (lower case;
   the repo ships `Input/`), run `bash make.sh` with `aapt2` on `PATH`, and
   copy `output/permissions/*.xml` over
   `cross_system/system/etc/permissions/`. `aapt2` needs no SDK: it is the
   `aapt2` binary inside `com.android.tools.build:aapt2:<ver>:linux` on
   Google's Maven (dl.google.com/android/maven2). The builder lists every
   permission the APK requests or declares.
   Why it matters: a priv-app requesting a privileged permission that no
   `etc/permissions` XML grants stops Android from booting on ROMs with
   `ro.control_privapp_permissions=enforce` (bootloop). A grant always wins
   over a `deny-permission`, and granting a permission that is not
   privileged is ignored, so "everything requested" is safe and complete.
   Check before release (done for 0.3.18 on 2026-12-04, no gaps):
   - every `uses-permission` / `uses-permission-sdk-23` of each APK that is
     `privileged` in AOSP's `frameworks/base/core/res/AndroidManifest.xml`
     (pie-release, android10/15/16-release and main) is in its XML - microG
     Services asks for 15 such (`DUMP`, `MODIFY_PHONE_STATE`,
     `NETWORK_SCAN`, `INTERACT_ACROSS_USERS`, `UPDATE_APP_OPS_STATS`, ...),
     microG Companion for 4, GsfProxy and Aurora for none;
   - no `deny-permission` for these packages in any `cross_sdk` XML;
   - every XML parses;
   - the XML lands on the same partition as its APK (`system/product` from
     SDK 29, `system` before), which `litegappsx()` does.
4. Set `apps.version` in `core/litegappsx/microg/config` to the new
   versions (`<dir>:<version>,...`). It goes into the litegapps info block as
   `litegapps_apps_version`; the build cannot read APK versions itself (no
   `aapt` on Termux and most PCs).
5. New Android: add `cross_sdk/<sdk>` from the pixel gapps of that SDK.
6. Zip `cross_sdk` as `sdk.zip` and `cross_system` as `cross_system.zip`
   (from inside `gapps/`), test-build (`test-builds.md`), and only upload
   the sources to `files-server/litegappsx/microg/` when the maintainer says
   so.

## Publishing

Releases go to **SourceForge**, no longer OpenDesktop (the maintainer,
2026-12-04): `litegappsx/microg/v<version>/` on the FRS, the same layout as
the build output, and the sources to `files-server/litegappsx/microg/`. Like
every upload, only when the maintainer asks for it.

- Build the release with the panel's identity (`build_config`: version,
  version.code, name.builder, build.status) as `LG_CFG_*`, xz 9 / zip 9, and
  hold `web/.job.lock` (`flock -n`) so no panel job shares `tmp/`.
- Upload like `release_target` in `web/build-batch.sh`: from `output/`,
  `rsync -a -R -v ./litegappsx/microg/v<version> <FRS>/`; the sources from a
  staging dir holding `litegappsx/microg/{sdk,cross_system}.zip`, to
  `<FRS>/files-server/`. A new file's public `/download` URL answers 404 for
  a few minutes.
- v5.1 (microG 0.3.18, Aurora 4.8.5) was released this way on 2026-12-04,
  `LiteGappsX-MicroG-v5.1-official.zip`. It was rebuilt and replaced the same
  day so that it carries the build's litegapps info block; the zip online is
  md5 `ee0bf90bab8c0f342854ed60db7cba3b` (the first upload,
  `8615c126...`, had no build part).
- The website's MicroG button (`litegapps.github.io`, `content/download.html`)
  opens the folder `sourceforge.net/projects/litegapps/files/litegappsx/microg/`,
  so a new release needs no website change.
- Still not done: the `updateJson` in `module.prop`
  (`litegapps/updater` `core/litegappsx/microg/update.json`) does not exist,
  so root managers cannot offer the update.

## Recognised by

- The WebUI (`webui.md`): `variant=microg` / `litegapps_type=litegappsx`
  switches the Check page to microG Services, microG Companion, GsfProxy and
  Aurora Store.
- `action.sh` is left as it is (`webui.md`); it still looks for Google's
  folder names.
- The panel only edits `core/litegappsx/microg/config`; it has no microG
  build or release.
- Lico counts it as LiteGapps (same packages + `/system/bin/litegapps`). Since
  2026-12-04 (not released yet) it reads the info block: microG's certificate
  is expected, it checks signature spoofing, and it refuses Google's GmsCore /
  PlayStore / GSF core addons over microG (lico-source
  `.claude/rules/litegapps-info.md`).
