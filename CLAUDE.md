# CLAUDE.md

Guidance for Claude Code when working in this repository.

## What this is

LiteGapps is a small, systemless Google Apps package for Android, flashed as a
Magisk/Kopi module. **This repo is the build tool** that packages gapps files
into flashable zips. The build itself is entirely POSIX shell (`sh`/`bash`)
with no compiler and no test suite; `web/` is the one exception — a Next.js
admin panel with its own `package.json`, which drives those same shell
scripts rather than replacing them.

## Who builds this, and on what

The build is **not** only run on the maintainer's VPS. Anyone may clone the
repo and build LiteGapps on their own hardware, and the devices differ a lot:

- the maintainer's VPS (8 cores, 24 GB RAM) through the web panel;
- GitHub Actions runners (4 cores, 16 GB);
- ordinary Linux PCs and laptops of any size;
- **Android phones in Termux, without root** - often 4-8 slow cores that
  throttle when hot, 1-8 GB RAM, and an Android that kills processes which
  use too much memory.

So never tune the build for one machine. Anything that depends on the
hardware must adapt to the machine it runs on and fail safe on a small one:

- read the real core count (`nproc`) and **available** memory
  (`MemAvailable` in `/proc/meminfo`) at run time instead of assuming them,
  and fall back to one thread / one job when they cannot be read;
- keep the default the safe, sequential behaviour; extra parallelism is
  opt-in or capped by what the machine can afford (`xz_threads()` is the
  example: 8 threads on the VPS, 1 on a 1-3 GB phone);
- no root, no `sudo`, no system packages beyond what a normal Termux or
  Linux install has; `build.sh` runs under plain `sh`, so no bash-only
  syntax there (`PIPESTATUS`, arrays, `wait -n` belong in bash scripts only);
- never change the output to make a small machine cope (e.g. lowering the
  xz level behind the user's back) - warn in the log and let the builder
  decide; the official releases stay at `xz -9e` / zip 9.

Installing is a different matter: a finished zip only needs ~65 MiB to
decompress on the phone, whatever machine built it.

For the full working guide, see the `build-litegapps` skill
(`.claude/skills/build-litegapps/SKILL.md`). Topic rules live in
`.claude/rules/`: `test-builds.md` (brotli 1 / zip 1 for test builds) and
`litegapps-info.md` (the info block in `/system/bin/litegapps` that Lico reads). `AGENTS.md` is the short version
of the rules in this file, for agents that do not read this one.

## Build commands

Run from the repo root:

```bash
sh build.sh restore   # download bin.zip + gapps files (needs internet); run ONCE first
sh build.sh make      # build zips per config
sh build.sh clean     # reset tree (removes downloads, output, logs)

# build a single target, ignoring config:
bash build.sh make litegapps <variant> <arch> <sdk>   # e.g. lite arm64 36

# restore a single target, ignoring config (variants comma separated):
sh build.sh restore bin                               # bin.zip only
sh build.sh restore litegapps <variant,...> <arch> <sdk>
bash packages/make restore <arch> <sdk>
```

With no arguments both `restore` commands behave as before and read their
config (`litegapps.restore` + each variant's `restore.arch`/`restore.sdk`, and
`packages/config`); the arguments only override it.

Output: `output/litegapps/<arch>/<sdk>/<variant>/<date>/LiteGapps-*.zip`
Logs: `log/make.log` and `log/make_live.log` — **read these first when a build fails.**

## Layout

- `build.sh` — thin CLI/dispatcher + shared helpers (`get_config`, `make_zip`,
  `make_archive`, `make_tar_arch`, `get_android_version`, `printlog`, `del`, `cdir`,
  `clean_variant_dirs`). Subcommands `restore`/`make`/`clean`/`upload`/`update-gapps-server`
  dispatch to the product functions in `lib/`.
- `installer/27-litegapps.sh` — addon.d script that keeps a Kopi (system) install
  across ROM updates. It is run by the ROM's backuptool in recovery
  (`backuptool.sh`, or `backuptool_ab.sh` at postinstall on A/B), once per stage
  and as a separate process. Follow that contract, never guess mount points:
  address files through `$S` (`$S/product/...`, `$S/system_ext/...`, which the
  V3 backuptool mounts), keep state in `$C` (A/B has no `/tmp`), and write only
  through `backup_file`/`restore_file`/`get_output_path` so A/B lands in the new
  slot under `/postinstall`. Keep the `. /tmp/backuptool.functions` line verbatim
  (backuptool_ab rewrites it) and use `exit`, not `return`, at top level. The
  install lists it replays (`list_install_<partition>`) are written by the Kopi
  `update-binary`, relative to each partition root. The previous version guessed
  `/mnt/product`, so GmsCore (product) and GSF (system_ext) were lost on every
  ROM update, and on A/B it restored nothing into the new slot.
- `lib/litegapps.sh` / `lib/litegappsx.sh` — per-product build logic, each exposing
  `<product>_restore`, `<product>_make`, `<product>_clean`. Sourced by `build.sh`.
  (This replaced the old `core/*/make.sh`, `core/litegapps/restore.sh`, and the
  per-variant `clean.sh` files — none of those exist any more.)
- `installer/` — flashable-zip installer payload copied into every zip (Kopi installer,
  `customize.sh`, `action.sh`, `module.prop`, `LICENSE`, post-fs scripts). Referenced as
  `$utils` in the build code. (Was `core/utils/`.) The build writes the zip's target
  into `module.prop` as `litegapps_arch=` / `litegapps_sdk=`, and `customize.sh`
  checks them against the device **before** touching `bin/<arch>`, so a wrong zip
  fails with "this zip is for arm, but this device is arm64" instead of a chmod
  error. It also writes `litegapps_android=`, `litegapps_status=` and
  `litegapps_build_date=` there. The **litegapps info block** is a run of
  `litegapps_*` lines in `/system/bin/litegapps`, written in two parts.
  `_litegapps_write_info` (`lib/litegapps.sh`, just before `make_zip`)
  replaces the template's `# @LITEGAPPS_INFO@` line in the zip's
  `bin/litegapps` with what the build knows: version, code, codename, variant,
  arch, sdk, android, build status/builder/date/time (UTC)/commit, zip name,
  gapps source, compression and its level, zip level, `litegapps_gapps` (base
  app folders) and `litegapps_modules`. It leaves `# @LITEGAPPS_INSTALL_INFO@`,
  which `write_litegapps_info` (`customize.sh`) fills on the device:
  `install_type` (kopi/systemless), `install_manager`
  (magisk/kernelsu/kernelsu_next/apatch/recovery/android), install date and
  time, `litegapps_installed` (app folders really installed) and
  `litegapps_removed` (ROM apps it debloated). A zip built without the build
  part gets the whole block from `module.prop` at install time. Lists are
  comma separated.
  That block is the **contract with Lico** (lico-source), which reads it
  without root: it is the only LiteGapps file an app can read, because a custom
  `ro.litegapps.*` prop would get `default_prop`, which apps cannot read. Keep
  the names (`_`, never `.`: the lines are shell, and `a.b=c` runs as a
  command), the `# >>> litegapps info` / `# <<< litegapps info` markers, and the
  `[A-Za-z0-9._,:-]` filter on every value (in both the build and the installer). Each install writes its own copy, so
  with kopi and systemless both installed, the visible copy (the module's,
  while it is enabled) names the install Android uses; `warn_other_install`
  prints a warning then. For kopi the file is in `list_install_system`, so
  addon.d carries the block across ROM updates unchanged. On any failure `report_bug` writes the reason into the log before
  `make_log` packs it. The log is `[LOG]litegapps_<version>.tar.gz`, packed with
  the environment's own `tar`/`gzip` (toybox has `tar` since Android 7 and `gzip`
  since Android 9; Magisk/KernelSU/APatch busybox has both, and TWRP builds carry
  busybox or toybox) — never with a binary from the zip, which is absent on
  exactly that failure. `log_tool` finds them as linked applets on PATH, or
  through `busybox <applet>` / `toybox <applet>` for recoveries that ship the
  multi-call binary without applet symlinks. Without gzip it
  is a plain `.tar`; without tar the `log/` folder is kept. No `zip` binary is
  shipped in flashable zips any more.
- `config` — top-level build config (version, compression, which products/variants).
- `core/litegapps/<variant>/` — one dir per variant
  (`lite core go micro pixel nano basic user superlite`), each with its own `config`,
  `restore/`, `gapps/`, `modules/`, `utils/README.md`. They do not all restore the
  same gapps zip - see "Variants and where their gapps come from" below, which
  is the rule superlite, lite and go all hang off.
- `core/litegappsx/` — second product, `microg` only, off by default (`litegappsx.build=false`).
- `packages/` — addon/apk packaging tool (a vendored standalone sub-project; called as a
  black box via `bash packages/make make $ARCH $SDK`, has its own `packages/utils` installer).
- `sf-build.sh` — legacy maintainer auto-build, runs on the **SourceForge build VPS**
  (`$HOMEE=/home/frs/project/litegapps`) which has a **4-hour job time limit**;
  builds must fit that window. Interactive. Not for casual local builds.
  Menu option 6 ("Build All") batches through every arm64/arm/x86/x86_64 ×
  SDK 24-37 (Android 7.0-17) combination, `$BUILD_ALL_BATCH` (4) targets per
  run, tracked in `sf-build-progress.log` (gitignored) — stop, reboot the
  VPS job, and re-pick option 6 to resume where it left off.
  The checkout it runs from lives at `$HOMEE/build/litegapps`. Two different
  SourceForge hosts serve it, and they are not interchangeable:
  `ssh -t <user>@shell.sourceforge.net create` gives a real shell (this is the
  only way to *run* anything there), while `<user>@web.sourceforge.net` is a
  restricted account that can copy files but never execute a command.
  To push repo changes up, rsync a `git archive HEAD` export (no `--delete`,
  or you wipe the downloaded gapps under `bin/`, `core/**/gapps`, `output/`)
  and **exclude `web/`** — the FRS is world-readable and that directory holds
  the panel's compose file and `.env.example`; the SourceForge box does not
  run the panel anyway.
  Two things that trip this up: rsync cannot create or update dot-entries
  there — `.github/` and `.claude/` fail to mkdir, and the `.gitignore` already
  sitting there cannot be overwritten — so treat those as unsyncable; and the
  server keeps its own `config` tuned for releases (xz, compression 9, zip 9,
  `litegapps.tar=multi`) — leave it alone rather than overwriting it with the
  local one. `$HOMEE` is the public File Release System: everything placed
  there is downloadable by anyone, so never copy `.env` or keys into it.
- `vps-build.sh` — **unattended full build for a self-hosted VPS** (no time limit).
  Loops all ARCH × SDK, per target: download package source → build+upload addon →
  download gapps → build+upload every litegapps variant → **delete sources/output
  before the next target** (low-memory friendly). Config in `.env` (gitignored;
  `SF_USER` etc.). On failure it logs to `vps-build-logs/vps-build-failed.log` and
  continues. Its consolidated log lives in `vps-build-logs/`, separate from
  `build.sh`'s own `log/` (which appends across runs).
  Run detached so it survives SSH logout — via Docker (`Dockerfile` /
  `docker-compose.yml`) or `tmux`/`nohup`.
- `web/` — **build panel**: a Next.js app (MySQL + Docker) that runs the build work
  from a browser. The whole site is admin-only — `/` requires a login and every
  route sends `noindex` — **except `/api/addon/*` and `/api/litegapps/*`**,
  the public JSON indexes (see File API below; never put a login on them). It is opened at
  `http://<VPS IP>:3020` (`WEB_PORT` because 3000/3010 are taken by other
  projects on the VPS) and also served at `https://litegapps.magisk.dev`
  through Cloudflare. The container imports only the SourceForge key from a
  read-only mount and runs as the host uid (`PUID`/`PGID`), so builds never
  leave root-owned files in the checkout. It never reimplements build logic: every action shells out to
  `build.sh` / `packages/make` / `web/make-status.sh` through a fixed allowlist
  in `src/lib/jobs.ts`, spawned as an argv array with no shell. Builds are
  guarded three ways: the running-job row, a scan for build processes started
  outside the panel (`src/lib/procs.ts`), and `flock -n web/.job.lock` held by
  the job process (the server must close its own copy of that fd, or the lock
  outlives the job). The
  availability matrix comes from `web/status.json` (written by
  `web/make-status.sh`, whose `SDK_MAP` covers Android 7.0-17, SDK 24-37),
  never from a live SourceForge call inside a request. Releases from before
  dated folders existed (zips straight in `<variant>/`, version in the name,
  e.g. `..._v2.5_official.zip` - all Android 7.0-8.0 has) are reported as
  `legacy` and shown as "v2.5 · lama".
  MySQL stores only the admin account, sessions, job history and panel settings
  (including the build forms' last selection, so they resume where they were).
  Every job's output is tailed by an inline terminal panel under the form that
  started it (`src/components/JobTerminal.tsx` + `Terminal.tsx`, fed by
  `?job=<id>` or `/api/jobs/running`); progress is parsed from the
  `=== [n/m] ... ===` markers the scripts print. A batch build also gets a
  progress table under the checklist (`src/components/BatchProgress.tsx` ->
  `/api/jobs/<id>/batch` -> `src/lib/batchlog.ts`): per target the addon step,
  every variant's state (queued / restoring / building / done / failed with
  the reason) and whether the zips reached SourceForge, plus how many builds
  are left and a rough ETA. It parses the log `web/build-batch.sh` already
  prints - the script keeps no state of its own - server-side, because that
  log grows to megabytes while the table stays a few KB. A successful upload
  prints no marker, so it is inferred from a release section that ends without
  `! zip upload failed`; `! addon upload failed` and `! prune failed` are
  warnings on the row, not upload failures. Keep those messages in step with
  the parser if the script's output changes. A step that dies mid-message
  (out of disk space) leaves `! build failed <...>` glued to the end of its
  last line, so `eventLines()` also picks the outcome markers out of a line's
  tail. Once a batch job is over, the table offers **retry**
  (`BatchRetry.tsx` -> `retryBatchAction`): every failed variant, addon and
  zip upload (plus, for a run cut off before its summary, what it never got
  to) as ticked chips, started as a new `build-batch` job labelled
  `retry #<id>`. The action re-reads the old job's log and accepts only items
  `retryItems()` lists there. A retry always restores: it passes per-target
  steps (`<arch>:<sdk>@fresh+addon+upload=<variants>`; `fresh` runs
  `clean-sources.sh` first so a broken download is not reused), rebuilds only
  the ticked variants, and releases a target again only when its upload is
  ticked or "Upload ke SourceForge" is on. A spec without `@` behaves exactly
  as before. `/info` holds the release matrices (gapps/package source,
  published releases) and the status refresh.
  The build forms fold: `src/components/Fold.tsx` turns a form section into a
  drawer with a one-line summary when it is closed (Multi's target matrix,
  options and target detail; Config target's variant matrix; each package
  list), and the progress card folds away too (the state is remembered in
  `localStorage`) so
  a 33-row table does not bury the log below it. Each build tab (**Multi** and
  **Single**) also has a "Bersihkan data & log" button: it drops that tab's job
  rows and their log files (`clearJobs()`), then runs `web/clear-output.sh` as
  a job, which deletes `output/`, `packages/output/` and `log/` but keeps the
  sources under `bin/` and `core/*/gapps`. Unreleased zips are gone for good,
  so it confirms first and refuses while a job runs.
  `/` offers a checklist that turns ticked arch x SDK combinations into one
  batch job (`web/build-batch.sh`, continue-on-failure, optional auto-restore
  and per-target source cleanup). Which variants each target is built with
  and which addon apps go into each variant, come from the panel's "Config
  target" tab and live in its database (`build_targets`, `package_lists`),
  never in `config` or `core/*/config`: the panel resolves them before a job
  starts and passes them in argv (`<arch>:<sdk>=<variant,...>`) and in the
  environment (`LG_PKGS_<VARIANT>`, `LG_CORE_KEEP`, honoured by
  `lib/litegapps.sh`), then invokes
  `bash build.sh make litegapps <variant> <arch> <sdk>` per target, exactly
  like `LITE()`/`CORE()`/`PIXEL()` in `sf-build.sh`. Targets with no row
  follow `defaultVariants()`. The batch job can also build the addon per
  target (`MAKE_ADDON` equivalent) and, only when explicitly ticked, release
  addon and zips to the SourceForge FRS. The repo `config` is a **neutral
  default** (`name.builder=yourname`, `build.status=unofficial`) because anyone
  may clone and build; this VPS's identity and version (`version`,
  `version.code`, `codename`, `name.builder`, `build.status`) live in the panel
  database (`build_config`) and reach jobs as `LG_CFG_<key>` (dots become
  underscores), which `get_config()` in `build.sh` and `web/make-status.sh`
  read before the file. Never put a maintainer's builder name or official key
  back into the repo `config`. Compression, zip level and signer still come
  from the file. `/restore` restores sources per arch/SDK with the target arguments above,
  defaulting the gapps variants to the same per-target list the build uses, and
  `web/clean-sources.sh` deletes a target's sources again. `/config` edits the
  shell configs (`config`, `packages/config`, per-variant `config`) in place —
  it only ever replaces the value of a key the file already has, keeping
  comments and order, and refuses to save while a job runs. `/files` is a file
  manager over the checkout (detail/rename/move/delete per entry) with every
  path resolved inside the repo root and `.git`/`.env`/`.ssh`/`node_modules`
  refused at any depth.
  `/mirror` keeps a second copy of the **sources** (`files-server/`: gapps,
  package, bin, base - about 37 GB) on Google Drive, updated from SourceForge
  with `web/gdrive-mirror.sh check|sync`. rclone reads the FRS over SFTP with
  the same key as everything else (that account runs no commands, so the
  source remote uses `shell_type=none` and no remote hashing; files are
  compared by size and modification time) and streams straight to Drive, so
  nothing is staged on this disk. It is `rclone copy`, **never `rclone
  sync`** - the mirror only ever gains files, so a mistake on SourceForge
  cannot wipe it. The rclone token (a plaintext OAuth refresh token) lives
  **outside the checkout** in `${RCLONE_DIR:-~/.config/rclone}`, mounted
  read-only and copied into the container by `docker-entrypoint.sh`, exactly
  like the SourceForge key; `/files` and git therefore never see it. The page
  reads `web/mirror-status.json` (written by the job, gitignored) and
  `rcloneSetup()` for the local install - never rclone or the network inside a
  request. The target remote and folder live in `settings` (`mirror.remote`,
  `mirror.dir`). Every check/sync/file job also writes `web/mirror-files.json`
  (`rclone lsjson` of both sides, Drive with `--metadata` for its upload time)
  and appends each copy to `web/mirror-copied.tsv`, because Drive keeps the
  SourceForge mtime and its own creation time never moves on an update; the
  page's file list (`MirrorFileList.tsx`) shows per file whether the copy is
  current and a three-dot menu with **Update source** (`gdrive-mirror.sh file
  <path>`, job `mirror-file`) and **Detail** (last copied to Drive, last
  changed on SourceForge). rclone prints a stats block every 5 s
  (`--stats 5s --stats-file-name-length 0`); `src/lib/mirrorlog.ts` parses
  the latest one for the live per-file progress card (`MirrorProgress.tsx`).
  The pipes in that script must stay line-buffered (`grep --line-buffered`,
  `sed -u`) or the log - and the live view - stays empty until rclone exits.
  **Restore can download from the mirror**: Build > Settings "Sumber restore"
  (`settings` row `source.prefer`, `sf`/`drive`) reaches every job that can
  restore (`SOURCE_KINDS` in `jobs.ts`) as `LG_SOURCE` / `LG_GDRIVE_REMOTE` /
  `LG_GDRIVE_DIR`. `fetch_source()` in `build.sh` (gapps via
  `lib/litegapps.sh`, `bin.zip`) and its copy `fetch_package()` in
  `packages/make` then try `rclone copyto` from the mirror first and fall back
  to SourceForge when rclone is missing, the file is not mirrored or the copy
  fails `unzip -t`. Per-variant addon modules (`addon/`) are not mirrored and
  always come from SourceForge. Downloads go through `rclone_get()`, which
  shows progress (rclone's live bar on a terminal, a stats line every 3 s in a
  job log - no pipe, since `build.sh` runs under plain `sh` without
  `PIPESTATUS`) and passes `--drive-acknowledge-abuse`: Google flags
  `bin.zip` (Android binaries) as "malware or spam" and answers 403
  `cannotDownloadAbusiveFile` without it, which made that file always fall
  back to SourceForge unnoticed. Measured 2026-09-23 on the same 128 MB zip:
  Drive 22.7 MB/s, SourceForge 2 MB/s.
  **Monthly auto build** has its own Build tab, **Auto**: the schedule
  (on/off toggle, day, hour - `AutoBuildForm.tsx`, `settings` rows
  `autobuild.on/day/hour/last`) and its **own checklist** of targets and
  options, the Multi form in `profile="auto"` saved under `form.auto`
  (`readAutoPrefs()`, seeded once from Multi's list), so ticking something
  for a manual Multi build never changes the monthly release. The
  in-process scheduler (`buildTick()` in `src/lib/scheduler.ts`) starts one
  `build-batch` per calendar month from that list - Config target variants,
  Build > Settings restore source (Drive when on) and retention - labelled
  `auto bulanan`; nothing ticked skips the month. It catches up on a missed
  slot (VPS off, another job running) but **switching it on or moving the
  slot after this month's slot has passed marks the month done**
  (`saveAutoBuildAction`), so enabling it never fires a build at once - the
  first version did, and started job #73 the moment it was switched on.
  Auto and manual builds share the one job slot. The panel container runs in
  the host's time zone (`TZ` in `web/.env`, filled by `start.sh`), so
  "00:00" means midnight WIB.
  A restore from Drive that misses a file first mirrors it from SourceForge
  (`gdrive-mirror.sh file` with `MIRROR_QUICK=1`), then errors only if
  SourceForge lacks it too. That script lists the file on SourceForge first
  and exits 4 when it is not there, so `fetch_source`/`fetch_package` stop
  at once instead of retrying rclone three times and then curl for a 404.
  **File API** (`/file-api`, tabs Addon / Rilis LiteGapps) publishes two
  JSON indexes on `https://litegapps.magisk.dev` (the panel behind
  Cloudflare): the addon list the LiteGapps Controller app
  ([lico-source](https://github.com/litegapps/lico-source)) downloads addons
  from, `GET /api/addon/<arch>/<sdk>.json` + `/api/addon/index.json`, and the
  newest release of every variant per target, `GET
  /api/litegapps/<arch>/<sdk>.json` + `/api/litegapps/index.json`. These
  routes are the **only public, login-free routes** in the panel, on purpose
  - apps fetch them anonymously; the `/file-api` page itself is admin-only.
  The files live in `web/api/` (gitignored), written by
  `web/make-addon-api.sh` / `web/make-release-api.sh [<arch> <sdk>]` (jobs
  `addon-api` / `release-api`, no build lock): an `rsync --list-only` of
  `<FRS>/addon/` or `<FRS>/litegapps/` run with `TZ=UTC`, turned into JSON by
  `web/addon-api.mjs` / `web/release-api.mjs` (shared helpers in
  `web/api-common.mjs`). The addon job also writes the same list as
  `README.md` into `addon/`, `addon/<arch>/` and `addon/<arch>/<sdk>/` and
  uploads them (rsync from inside `addon/`: from the project root rsync fails
  to set its permissions, exit 23), so SourceForge's Files page shows the
  full list under each folder; the per-target one replaces the short README
  `packages/make` writes. The release index takes each variant's newest
  `YYYY-MM-DD` folder, lists every zip in it (`files`, flavours `auto` /
  `maksu` / `recovery` on 2024 releases) and repeats the first at the top;
  variants with only undated zips (Android 7.0-8.0, `[AUTO]..._v2.5_...`) are
  `legacy`. Both are refreshed by the scheduler every `addonapi.days` days
  (default 4, switch `addonapi.auto`, own `addonapi.last` /
  `releaseapi.last`; one job per tick). The format is
  lico's own `assets/addon-index` schema 1 (`arch` is an object keyed by
  arch; entries `id name category file url size md5 updated`), so keep it
  compatible: `url` must stay `sourceforge.net/projects/litegapps/files/
  <path>/download` (the app derives its mirror fallbacks from it), and `md5`
  is only filled from provably the same file (previous index or
  `packages/output` with equal size+mtime, else SourceForge's RSS feed) and
  left empty otherwise, because the app rejects a download whose md5
  differs. An empty or failed listing keeps the existing file, and writes are
  atomic (tmp + rename). `web/build-batch.sh` regenerates a target's addon
  JSON after its addons uploaded and its release JSON after the zips uploaded
  and old releases were pruned (`! addon api failed <A/S>` / `! release api
  failed <A/S>` are warnings on the progress row). Verified 2026-09-24: all 1388 entries matched lico's bundled
  index.
  `/backup` dumps everything the panel keeps except credentials (all tables
  but `users`/`sessions`, plus `web/job-logs/`, `web/api/`, the mirror
  state files and the `/config` values minus the build identity; never
  `.env`, keys or tokens) with `web/db-tool.mjs`, **always AES-256-GCM encrypted** because
  the upload target `$HOMEE/db` is world readable - with a key derived from
  the SourceForge ssh key, so a new VPS with that key restores every backup
  (`DB_BACKUP_KEY` only opens older backups made with a random per-VPS key;
  moving the panel: `.claude/skills/migrate-panel/SKILL.md`),
  and uploads it with rsync of a staged directory (that restricted account
  cannot mkdir and its rsync has no `--mkpath`). A switch on that page turns
  on a daily backup, run by an in-process scheduler
  (`src/instrumentation.ts` -> `src/lib/scheduler.ts`, state in the `settings`
  table) because the image has no cron.
  Deploy with **`bash web/start.sh`** (one-shot, idempotent) — it refuses to
  run while a panel job is running, since recreating the container kills it;
  `--force` overrides. Never start the
  stack under another compose project name than `litegapps-web` — it prefixes
  the MySQL volume, and a different name comes up with an empty database.
  **Never sync `web/` to the SourceForge FRS** — see the `sf-build.sh` note above.
  Details in `web/README.md`.
- `bin/`, `output/`, `files/`, gapps dirs, `*.zip/*.tar/*.apk`, logs — all gitignored.
  Careful with `.gitignore`: the artifact names there (`log`, `bin`, `output`,
  `files`, `tmp`) have no leading slash, so they match at **any** depth — that
  silently swallowed `web/src/app/api/jobs/[id]/log/`, hence the `!web/src/**`
  rule. Check `git check-ignore -v <path>` before assuming a new file is tracked.

## Working on the panel

- Deploy with `bash web/start.sh`; it refuses while a job runs (see the `web/`
  entry above) because recreating the container kills that job.
- Config the panel owns lives in **its database**, not in the repo: the
  build identity and version (`build_config`), the per-target variant list
  (`build_targets`), the per-variant package lists (`package_lists`), the
  daily-backup switch and the build forms' last selection (`settings`). The
  build gets them through argv and the environment, so `config` and
  `core/*/config` stay out of it except for compression, zip level and signer.
- Changing where a build reads its identity is a release-affecting change:
  make the new source hold the right values **before** anything can start a
  build with the old one gone. On 2026-09-16 the repo `config` was neutralised
  and the panel redeployed before `build_config` was filled; a release job
  started in between built `-unofficial` zips as `yourname` and uploaded seven
  of them to the FRS before it was stopped and they were deleted.
- Never edit `build.sh`, `packages/make` or a `web/*.sh` in place while a
  job runs: a running shell reads its script as it goes and resumes at a
  shifted offset. Write a new file and `mv` it over the old one (the running
  process keeps the old inode), or wait for the job.
- Jobs are the only way the panel touches the tree, they are serialised three
  ways (running-job row, process scan, `flock`), and each one's output is
  tailed by the terminal panel on the page that started it.
- Verification is manual and against the live VPS panel — there is no test
  suite. See AGENTS.md for how.

## Conventions

- Match the existing shell style: tab indentation, config via `getp`/`get_config`/`read_config`,
  logging via `printlog`/`sedlog`, and `del`/`cdir` instead of raw `rm -rf`/`mkdir -p`.
- **Write everything inside files in English** — `#` comments, `print`/`ui_print` strings,
  log messages, commit messages. This is an English-language project. Some legacy
  Indonesian comments exist in the tree; do not add more, and do not mirror the
  language of the chat into the code (replying to the user in Indonesian is fine).
- `restore` and `upload`/`update-gapps-server` hit the network (Sourceforge, GitHub).
  **Do not run `upload`/`update-gapps-server` unless explicitly asked** — they push to
  the release server and prompt for a Sourceforge username.
- Do not commit generated/gitignored artifacts.
- Only commit or push when the user asks.

## Variants and where their gapps come from

The variants are **not** the same files with different app lists: three
different gapps bases feed them, which is why several rules elsewhere in this
file key on the variant.

| Variant | gapps zip restored | Set by |
|---|---|---|
| core, pixel, micro, nano, basic, user, go | `<sdk>.zip` | (default) |
| lite | `<sdk>-lite.zip`, falling back to `<sdk>.zip` when the server has none | `restore.suffix=-lite` |
| superlite | `superlite.zip` | `restore.filename=superlite` |

**superlite is the odd one**: that zip is the gapps release the Android version
originally shipped with, so its app versions differ from every other variant of
the same SDK. It must always be built from its own gapps - never from another
variant's files - which is what the per-gapps-base cache key below guarantees.
Both superlite and go are built for arm64 SDK 29+ only (see Supported
targets).

## Releasing to SourceForge

`web/build-batch.sh` uploads **per target, not per variant**: all variants of
one `<arch>/<sdk>` are built first, then `release_target` sends the addon tree
and the zip tree in one `rsync -a -R -v` each (`-R` is what creates the remote
directories - that account cannot run `mkdir`). Consequences worth knowing:

- Zips appear on the FRS in bursts, one target at a time; a run stopped
  mid-target uploads nothing for that target.
- rsync exits non-zero (23) if **any single file** fails and names it, so one
  bad file marks the whole target `! zip upload failed <A/S>`, and the prune is
  then skipped so no old release is lost over a broken upload. `-v` lists every
  file that went up.
- A target whose builds all failed has no output directory; that prints
  `- nothing to upload <A/S>` instead of passing silently as a success.
- `vps-build.sh` differs on purpose: it uploads **per variant**, right after
  each one is built, with `scp_tree`.

## Reading a failed batch run

A batch job continues past a failure and ends non-zero; the panel's progress
table lists every failure with its reason. In practice they are almost always
the **sources**, not the build code, so read the reason before touching
anything:

- `restore gagal` with `! <path> is not on SourceForge either` - that source
  zip exists nowhere (seen on `arm/32`, `arm/33`, `x86_64/31-33`). Downloads
  use `curl -f`, so SourceForge's 404 page (~48 KB of HTML) is no longer
  saved as the zip and misreported as `Extract status : Failed`.
- `- <...>-lite.zip is not on SourceForge` / `is not on SourceForge either`
  followed by `<N-lite.zip> unavailable, falling back to N.zip` is normal for
  lite on non-arm64 targets (and arm64 24-28 and 34): their `-lite.zip`
  sources were deleted on purpose. Only superlite and go are limited to
  arm64 by rule; lite just falls back to `<sdk>.zip`.
- `! file <packages/zip-server/<arch>/<sdk>.zip> is not found` - no addon
  source for that target; only the addon step fails, the zips still build.
- `source tidak ada` - the gapps were missing and auto-restore was off.

Rebuild only what failed afterwards with the progress table's **Restore &
build ulang** button (it restores those targets anew and builds only the
failed variants, addons and uploads, as a new job); nothing in the run needs
to be repeated wholesale.

## Release retention on SourceForge

Each variant folder on the FRS (`litegapps/<arch>/<sdk>/<variant>/`) keeps only
its **newest 15 dated releases** (`YYYY-MM-DD` folders, `SF_KEEP_RELEASES`
overrides the number); after a release is published the older ones are deleted.
Every publishing path applies it: the panel batch and `vps-build.sh` call
`web/sf-prune.sh <arch> <sdk>` after a successful upload (remote, via
`rsync --list-only` + an sftp `rm`/`rmdir` batch, verified by relisting, and it
refuses to prune on a failed or empty listing), and `sf-build.sh` runs
`PRUNE_RELEASES` locally since it writes to the FRS directly. Folders that are
not ISO dates (old `v3.0` or `20-02-2024` releases) are neither counted nor
deleted. `web/sf-prune.sh ... --dry-run` shows what would go.
`SF_PRUNE=0` turns it off. In the panel both the switch and the count live in
Build > Settings (`settings` rows `release.prune` / `release.keep`) and reach
batch jobs as `SF_PRUNE` / `SF_KEEP_RELEASES`; `vps-build.sh` takes them from
`.env`.

## Compression: smallest output first

`files.tar` is compressed with **`xz -T<n> -9e`** (`make_archive` in
`build.sh`), and the zip around it with `zip -9`. The thread count is the
`corecompressing` key in `config`: `multi` (default) or `single` (`-T1`); the
output is the same size either way. `multi` does **not** pass `-T0`:
`xz_threads()` in `build.sh` counts the machine's cores (`nproc`) and
`MemAvailable`, allows ~1250 MiB per `-9e` thread within 80 % of that, and
passes the number explicitly (`LG_XZ_THREADS` overrides). Builds run on very
different hardware, and `-T0` behaves differently per xz version: the panel
image's xz 5.4.1 caps itself at 25 % of RAM ("Reduced the number of threads
from 8 to 4" on the 24 GB VPS), the host's 5.4.5 takes every core however
little memory is free. Examples: 24 GB VPS -> 8, 6 GB free -> 3, 1-3 GB -> 1.
More threads only help a `files.tar` with more blocks than threads (see
below), so on typical gapps sizes the real gain comes from building several
targets at once, not from xz alone. The repo `config`
carries the key too (editable from the panel's `/config`), because the
`/config` editor can only change keys a file already has. **xz is used because it is
designed to make the output as small as possible**, and that is the goal for
every release: the maintainer chose `-9e` and zip level 9 on purpose, so do
not lower them or trade size for speed.

`-T0` only adds threads. xz splits its input into blocks and compresses one
block per thread; at `-9` the default block is 3 x the 64 MiB dictionary =
192 MiB, so a `files.tar` smaller than that is still one block on one core,
and a 260 MiB one is two blocks. That default is kept deliberately - do **not**
add `--block-size`. Measured 2026-09-23 on a real 260 MiB arm64/36 tar with
8 cores:

| xz options | time | output |
|---|---|---|
| `-9e` (before) | 262 s | 94.01 MiB |
| `-9e -T0` (used) | 190-199 s | 94.14 MiB |
| `-9e -T0 --block-size=32MiB` | 36 s | 94.98 MiB (+1 %) |

The smaller blocks were rejected: faster, but every release would grow ~1 %.
A multi-block `.xz` is plain standard xz: the `xz` in `bin.zip` (XZ Utils
5.2.4, what devices decompress with) and busybox `unxz` (XZ Embedded) both
read it byte-identical. `BIN_TEST` prefers the host's own `xz` and only falls
back to `bin/<arch>/xz`, which is an Android binary and hangs on the VPS - so
the host must have xz installed (the panel image does). `zip -9` on an
already-xz'd file costs ~3 s and is not worth parallelising.

### Test builds: brotli 1, zip 1

A build that only checks that something works (the zip's layout, the
installer, a script change) uses **brotli level 1 and zip level 1**. It is
the maintainer's rule, so a test does not wait for `xz -9e`. Pass them as
`LG_CFG_*` overrides (read by `get_config()` before the file), never by
editing `config`:

```bash
LG_CFG_build_status=test LG_CFG_compression=br LG_CFG_compression_level=1 \
LG_CFG_zip_level=1 bash build.sh make litegapps lite arm64 37
```

- The value is `br`, not `brotli`: the build looks for the archive as
  `files.tar.<compression>` and `brotli -j` always writes `.br`, which is
  also the only name the installer accepts (`files.tar.br`).
- `build_status=test` names the zip `-unofficial`, so it is never mistaken
  for a release.
- Measured 2026-12-04 on lite arm64/37 (VPS, 8 cores): `xz -9e` + zip 9 took
  3 m 21 s and 112 MiB, brotli 1 + zip 1 took 10 s and 158 MiB.
- The host needs no brotli: `BIN_TEST` falls back to `bin/<arch>/brotli`,
  which runs on the VPS (unlike `bin/<arch>/xz`). The panel image has its own.
  The zip then carries `bin/<arch>/brotli` for the device to decompress with.
- **Delete the test output afterwards**: `output/litegapps/<arch>/<sdk>/<variant>/<date>/`.
  A batch release uploads whatever is in a target's output tree, so a
  leftover brotli-1 zip would be published.
- Releases and anything uploaded stay at `xz -9e` / zip 9; never pass these
  overrides to a panel job.

## Shared files.tar (litegapps.tar=multi)

`litegapps.tar=multi` in `config` (editable from the panel's `/config`) makes
one arch/SDK build its `files.tar.<compression>` once and reuse it for the
other variants, instead of running xz again per variant. It is a **per
arch/SDK** cache, not one archive for several architectures.

The cache lives in `tmp_files/litegapps/<arch>/<sdk>/<key>/`, and the key is
**the zip the gapps were really extracted from**: the restore writes it to
`gapps/<arch>/<sdk>/.gapps-source` (a dot file, so the `*` copy into the build
never packs it) and `_litegapps_build_variant` (`lib/litegapps.sh`) reads it
as `src-<zip>`. Variants that ended up on the same zip share one archive -
identical files, identical output - and anything with a zip of its own gets
its own key:

- lite on arm/x86/x86_64 has no `<sdk>-lite.zip` any more, falls back to
  `<sdk>.zip` and now shares core's archive (one xz run per target instead
  of two; batch #71 ran xz 7 times for 7 zips and reused nothing);
- **superlite carries a different gapps version** - the release the Android
  version originally shipped with - *when `superlite.zip` exists*; then its
  key is `src-superlite` and it never inherits another variant's archive.
  While the server has no `superlite.zip` it falls back to `<sdk>.zip` and
  shares that archive, because the files are then literally the same;
- sources restored before the marker existed use the old key from the
  variant config (`sdk`, `sdk-lite`, `superlite`).

`web/build-batch.sh` prints how long each build, addon and release took
(`- build ok <V A S> (3m12s)`), so further speed-ups can be measured.

## Supported targets

Android 7.0 (SDK 24) is the **oldest** target on every arch; Android 5.0, 5.1
and 6.0 (SDK 21-23) were dropped. The floor is `MIN_SDK` in `build.sh`
(checked by `target_supported()`, copied into `packages/make`) and in
`web/src/lib/targets.ts`, whose `SDKS`/`ANDROID` no longer list 21-23. The
panel's shell argument checks (`web/build-batch.sh`, `web/sf-prune.sh`,
`web/clean-sources.sh`), `vps-build.sh` and the full GitHub workflow start at
24 too. On 2026-09-27 everything for 21-23 was deleted from the FRS
(`litegapps/`, `addon/`, `files-server/litegapps/`; `files-server/package`
never had them) and from the Drive mirror, and their `web/api` indexes were
removed by hand: `release-api.mjs` never deletes a target's JSON, it only
skips targets with no listing. The device-side
`get_android_version()` copies in `installer/` and `packages/utils/` keep the
21-23 names on purpose, so an old zip still prints its Android version when it
is flashed.

x86 (32-bit) is supported **up to Android 11 (SDK 30) only** and arm (32-bit)
**up to Android 16 (SDK 36) only**; arm64 and x86_64 have no limit. The rule
lives in `target_supported()` / `X86_LAST_SDK` in `build.sh` (copied into standalone `packages/make`, and applied in
`sf-build.sh`, `vps-build.sh` and both GitHub workflows), and in
`targetSupported()` / `X86_LAST_SDK` in `web/src/lib/targets.ts` for the
panel, which refuses such jobs server-side and disables those cells in its
forms. Reason: Android 11 is the last version Google published a 32-bit x86
phone image with GMS for, and x86 was ~0.5% of downloads (Sep 2025–Sep 2026).
The cut-off was SDK 35 until 2026-09-23, when it moved down to SDK 30; x86
releases already on the FRS for SDK 31-35 were left in place. Do not add x86
builds for SDK 31+; keep both copies of the constant in step if it ever moves.
The arm cut-off is `ARM_LAST_SDK` next to it, in the same places (and
`unsupported_reason()` / `unsupportedReason()` name the right one in skip
messages and refused jobs). Reason, checked 2026-09: Google's SDK repository
has no armeabi-v7a image after SDK 25 and the Android 16/17 GSIs are arm64 and
x86_64 only; MindTheGapps ships Android 17 for arm only as an Android TV
build; LineageOS (newest 23.2 = Android 16) maintains no 32-bit arm phone at
all. Do not add arm builds for SDK 37+.

The **go** and **superlite** variants are built for **arm64 Android 10 (SDK
29) and up only**: go because Google's Go apps it is made of do not exist for
the other targets, superlite because it is only released for that range
(since 2026-09-23; before that arm/x86/x86_64 got it from SDK 29). The rule is
`variant_supported()` / `GO_MIN_SDK` in `build.sh` (checked by both the make
and the restore loop in `lib/litegapps.sh`), `GO()` in `sf-build.sh`,
`variants_for()` in `vps-build.sh`, and `variantSupported()` in
`web/src/lib/targets.ts`, which the panel uses to disable the go box on other
targets, drop it from stored per-target lists, and refuse such jobs.

## Adding Android/SDK support

Add the SDK→version mapping in `get_android_version()` in `build.sh` (the `case`
around line 296), add the SDK to the relevant variant `config` (`sdk=`/`restore.sdk=`),
and ensure `restore/<arch>/<sdk>/` gapps exist. Commit `98396d6` (A17 = SDK 36) is
the reference example.

## In progress (handoff, updated 2026-09-23)

Read this first; delete it once everything below is done.

**Google Drive source mirror** is live: first sync (job #65, 2026-09-22,
~5 h, no errors) copied all of `files-server/` - litegapps 56 files, package
37, bin 1, base 5, ~37 GB - to `gdrive:litegapps-mirror/files-server`, and a
check afterwards found nothing left to copy. Things learned setting it up:
- The token is **reused from `../unpackgamesnew/.env`** (`GDRIVE_CLIENT_ID`,
  `GDRIVE_CLIENT_SECRET`, `GDRIVE_REFRESH_TOKEN`, full `drive` scope, same
  Google account, 5 TiB). The refresh token does not expire; rclone refreshes
  the hourly access token itself.
- rclone **rejects a `token` whose `access_token` is empty** ("Loaded invalid
  token ... ignoring") and then overwrites it without the refresh token. Build
  `rclone.conf` with a real access token from one refresh call plus its
  expiry, and never print the file (it holds the client secret).
- `web/start.sh` does not recreate the container when the image is unchanged,
  so a new or changed `~/.config/rclone/rclone.conf` needs
  `sudo docker compose -p litegapps-web restart web` for the entrypoint to
  copy it in.
- Restoring from the mirror is wired in and verified (panel job #70 restored
  lite arm64/29 from Drive; a missing Drive folder fell back to SourceForge).
  The setting was left on **Google Drive** after that test.

**Other open items:**
- Missing sources on SourceForge (the cause of every failed restore):
  gapps `arm/32`, `arm/33`, `x86_64/31-33`; addon `package/arm/31`,
  `x86/29`, `x86_64/29`, `x86_64/31`. They now fail with "not on SourceForge
  either" instead of a bogus extract error; the files still need uploading.
- 2026-09-23: the non-arm64 `files-server/litegapps/*/<sdk>-lite.zip` were
  deleted on the user's request (arm/34-36, x86/35, x86_64/34-37); lite on
  those targets now restores from `<sdk>.zip`.
- Offered, not done: `sf.mirror=phoenixnap` in `config` (measured 18 MB/s vs
  9 MB/s default) - the user decides.
- Unproven: the per-gapps-base `files.tar` cache key - build lite and superlite
  for one target with `litegapps.tar=multi` and marker files, then compare the
  two zips' `files.tar.xz`, on a free tree.
- **Bug (reported 2026-10-27, open): Setup Wizard stops after a ROM update.**
  The user updated the ROM over a Kopi (system) install; `27-litegapps.sh`
  restored LiteGapps, and on first boot Setup Wizard crashes ("has stopped").
  Not reproduced or diagnosed yet. Needed first: the device, ROM (before and
  after), arch/SDK and variant, the recovery log of the addon.d run (does
  every stage print, is anything skipped), and `adb logcat -b crash` /
  `adb logcat | grep -iE 'setupwizard|AndroidRuntime'` from the crash.
  Suspects to check, none confirmed:
  - a file the wizard needs was not restored: backup only saves entries of
    `list_install_<part>` that are regular files under `$S`, so anything the
    ROM's backuptool did not mount, or a list path that does not resolve
    under `$S`, is silently dropped (GmsCore, GSF, SetupWizard, the
    `etc/permissions` / `privapp-permissions` xml, `etc/sysconfig`);
  - SELinux labels / permissions of the restored files (`restore_file` copies
    with `cp -dp`);
  - the debloat replay removing a ROM app the new ROM's setup flow relies on
    (e.g. `Provision`) while LiteGapps' own wizard was not restored;
  - the Setup Wizard props patched into `build.prop` (`set_prop`, non-lite
    variants) clashing with what the new ROM ships;
  - old restored GMS apps against the new ROM's framework (fresh flash of the
    same LiteGapps zip after the update would rule this in or out).
