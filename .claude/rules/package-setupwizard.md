---
paths:
  - "packages/**"
  - "lib/litegapps.sh"
---

# Pixel Setup Wizard is never a core package

The maintainer's rule (2026-12-04): **Pixel Setup Wizard**
(`SetupWizardPixelPrebuilt` / `PixelSetupWizard`, in `system_ext`) must not
be in the package sources' `core/` folder. It bootloops and clashes with the
setup wizard of LineageOS-based ROMs (LineageSetupWizard): every package in
`core/` is installed by the core, pixel, micro, nano, basic, user and go
variants (`_litegapps_prep_modules` in `lib/litegapps.sh`), so three setup
wizards ended up fighting over first boot, and its `list-rm` also removes the
ROM's `Provision` and `ManagedProvisioning`.

- **arm64**: it lives in `gapps_etc/PixelSetupWizard/` ("Google extras"), so
  it is only an addon a user installs on purpose.
- **arm, x86_64, x86**: it is not shipped at all.
- Google's own **SetupWizard** (`core/SetupWizard`, `product`) stays in
  `core/`; only the Pixel one was the problem.

Applied on 2026-12-04 to `files-server/package/<arch>/<sdk>.zip` for
arm64/arm 31-36 and x86_64 32, 33, 36 (x86_64 31, 34, 35 never had it; SDK 37 was
fixed by the maintainer by hand). The zips were edited in place: entries
renamed with `zipnote -w` (arm64) or removed with `zip -d`, no recompression,
then uploaded with `scp -p` like `packages/files/*/*/upload.sh`. When a new
package source zip is made, check it again:

```bash
unzip -l <sdk>.zip | awk '{print $4}' | grep '^core/PixelSetupWizard/'   # must print nothing
```

The released addons were cleaned the same day: rsync uploads `addon/` without
`--delete`, so the old `addon/<arch>/<sdk>/core/PixelSetupWizard/` (26
targets, plus two 2022 `core/PixelSetupWizard_LiteGapps_Addon_*_12.1.zip`)
stayed on the FRS and in the addon index Lico reads, after the source moved.
They were deleted with an sftp `rm`/`rmdir` batch and `web/make-addon-api.sh`
was run for every target. Moving or removing a package therefore also needs
its old folder deleted on the FRS by hand. Old LiteGapps releases that still
carry it are **kept** on purpose (the maintainer's choice; retention prunes
them in time).

A source change only reaches users after the addon (`packages/output/`) and
the variants are rebuilt: `_litegapps_build_addon` reuses an existing
`packages/output/<arch>/<sdk>`, so delete it first.
