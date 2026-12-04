# Official repositories: github.com/litegapps

The maintainer's rule (2026-12-04): the **official home of LiteGapps is the
GitHub organization https://github.com/litegapps**. Its repositories are the
reference for code, tools and published metadata; look there first before
writing a tool of your own, and take anything "official" (links, update
JSONs, builders) from there.

| Repository | What it is |
|---|---|
| `litegapps` | this repo: the build tool, installer and web panel |
| `lico-source` | Lico, the LiteGapps Controller app (reads the info block) |
| `litegapps-controller` | the older LiteGapps Controller |
| `litegapps-permissions` | **permissions builder**: `make.sh` writes `<package>.xml` privapp permission files from APKs with `aapt2 dump permissions` |
| `updater` | the `update.json` files and changelogs Magisk/KernelSU read (`updateJson` in `module.prop`) |
| `litegapps.github.io` | the website and its download page |
| `packages` | the addon packages |
| `litegapps-remover` | the remover zip |
| `busybox-android`, `cgapps-extractor`, `litegapps-old` | older tools and the old source tree |

- Other places are not official: **gitlab.com/litegapps no longer exists**
  (it was where the microG sources came from), and OpenDesktop is no longer
  used for releases.
- Releases and build sources are on **SourceForge** (`litegapps` project,
  public FRS); see the release sections of CLAUDE.md.
- Changing another repo of the organization (updater, website, Lico) is
  outward-facing: do it only when the maintainer asks.
