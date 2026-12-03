# Test builds: brotli 1, zip 1

The maintainer's rule: a build that only checks that something works (the
zip's layout, the installer, a build or script change) uses **brotli level 1
and zip level 1**, so a test does not wait minutes for `xz -9e`.

```bash
LG_CFG_build_status=test LG_CFG_compression=br LG_CFG_compression_level=1 \
LG_CFG_zip_level=1 bash build.sh make litegapps lite arm64 37
```

- Pass them as `LG_CFG_*` overrides (`get_config()` reads them before the
  file). Never edit `config` for a test.
- `br`, not `brotli`: the build looks for `files.tar.<compression>`, `brotli -j`
  always writes `.br`, and the installer only accepts `files.tar.br`.
- `LG_CFG_build_status=test` names the zip `-unofficial`, so it can never pass
  for a release.
- No host brotli needed: `BIN_TEST` falls back to `bin/<arch>/brotli`, which
  runs on the VPS (unlike `bin/<arch>/xz`). The panel image has its own. The
  zip then carries `bin/<arch>/brotli` for the device to decompress with.
- **Delete the test output afterwards**:
  `output/litegapps/<arch>/<sdk>/<variant>/<date>/`. A batch release uploads a
  target's whole output tree, so a leftover test zip would be published. Look
  at the folder before deleting it: a real release of the same day lives there
  too.
- Releases and panel jobs stay at `xz -9e` / zip 9. Never pass these
  overrides to a panel job.

Measured 2026-12-04, lite arm64/37 on the VPS: xz -9e + zip 9 took 3 m 21 s
(112 MiB), brotli 1 + zip 1 took 10 s (158 MiB).
