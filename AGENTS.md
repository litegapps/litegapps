# AGENTS.md

Notes for any coding agent working in this repository. The full working guide
is **[CLAUDE.md](CLAUDE.md)** — read that first; this file is the short list of
rules that are easy to get wrong.

## What this repo is

The LiteGapps build tool: POSIX shell (`build.sh`, `lib/`, `packages/`) that
packages Google Apps into flashable zips, plus `web/` — a Next.js + MySQL +
Docker admin panel that drives those same scripts from a browser. The panel
never reimplements build logic.

## Hard rules

- Builds run on very different hardware (VPS, GitHub runners, Linux PCs, Android phones in Termux without root): adapt to the machine at run time (`nproc`, `MemAvailable`), default to safe/sequential, no root, POSIX `sh` in `build.sh`.
- **Everything inside files is English** — `#` comments, `print`/`ui_print`
  strings, log messages, commit messages. Replies to the user can be
  Indonesian; the code stays English. (User-facing panel strings are
  Indonesian, since that is the panel's UI language.)
- **Never commit secrets**: `web/.env`, ssh keys, passwords, database dumps.
  `git check-ignore -v <path>` before assuming a new file is tracked — the
  artifact names in `.gitignore` (`log`, `bin`, `files`, `output`, `tmp`) match
  at *any* depth, which is why `!web/src/**` exists.
- **Commit and push only when the user asks.**
- **Do not run `upload` / `update-gapps-server`** unless explicitly asked; they
  publish to the release server.
- **Never sync `web/` to the SourceForge FRS** — it is world-readable and that
  directory holds the panel's compose file and `.env.example`.
- The repo `config` is a neutral default (`name.builder=yourname`,
  `build.status=unofficial`). A maintainer's identity lives in the panel
  database and reaches builds as `LG_CFG_*`; never commit it back into
  `config`.
- Android 7.0 (SDK 24) is the oldest target (`MIN_SDK`); Android 5.0-6.0
  (SDK 21-23) were dropped. Do not add them back.
- The variants restore three different gapps bases: `<sdk>.zip` (most),
  `<sdk>-lite.zip` (lite), `superlite.zip` (superlite, the release the Android
  version originally shipped with). superlite must always build from its own
  gapps - never reuse another variant's `files.tar` for it.
- The panel's batch uploads per target (one `rsync -R` for all variants of an
  `<arch>/<sdk>`), `vps-build.sh` uploads per variant.
- arm (32-bit) is supported up to Android 16 (SDK 36) only (`ARM_LAST_SDK`).
  Do not add arm builds or sources for SDK 37+.
- x86 (32-bit) is supported up to Android 11 (SDK 30) only. Do not add x86
  builds or sources for SDK 31+ (`target_supported()` in `build.sh`,
  `targetSupported()` in `web/src/lib/targets.ts`).
- Anything uploaded to `$HOMEE` (`/home/frs/project/litegapps`) is public.
  Database backups that go to `<project>/db/` are therefore always encrypted,
  with a key derived from the SourceForge ssh key so a new VPS with that key
  can restore them. Moving the panel: `.claude/skills/migrate-panel/SKILL.md`.
- The official repositories are the GitHub organization
  https://github.com/litegapps (`.claude/rules/litegapps-org.md`); use its
  tools (e.g. `litegapps-permissions` for privapp XMLs) before writing new ones.

## Before deploying the panel

`bash web/start.sh` recreates the web container, which **kills a running
build** — the job dies half way and is recorded as failed. The script now
refuses to deploy while a job is running (database row or `web/.job.lock`);
wait for it, or pass `--force` when you really mean it.

## Testing

There is no test suite. Verify against the live panel on the VPS: `npx tsc
--noEmit -p web`, deploy, then drive the UI with the Playwright image
(`mcr.microsoft.com/playwright:v1.48.0-jammy`, `--network host`). Test files
must live under a home directory — snap Docker cannot see `/tmp`. Clean up
test files and any test rows/jobs afterwards.

A test build (checking that the zip, installer or build scripts work) uses
**brotli level 1 and zip level 1**, through overrides, never by editing
`config`. It takes ~10 s where `xz -9e` takes minutes:

```bash
LG_CFG_build_status=test LG_CFG_compression=br LG_CFG_compression_level=1 \
LG_CFG_zip_level=1 bash build.sh make litegapps lite arm64 37
```

Use `br`, not `brotli`. Delete the test zip's
`output/litegapps/<arch>/<sdk>/<variant>/<date>/` afterwards, since a batch
release uploads that tree. Releases stay `xz -9e` / zip 9. Details are in
`.claude/rules/test-builds.md`; topic rules in general live in `.claude/rules/`.
