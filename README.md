# OpenPonk CI Scripts & Reusable Workflows

Shared GitHub Actions workflows and packaging scripts used across [OpenPonk](https://openponk.org) Pharo repositories.

## Reusable Workflows (`.github/workflows/`)

- `test-nightly.yml` — Runs SmalltalkCI tests on Linux and Windows and triggers downstream builds listed in `.github/dependent-repositories.txt`.
- `test-release.yml` — Runs SmalltalkCI tests for tagged release workflows.
- `test-tag.yml` — Runs SmalltalkCI tests for an explicit Git ref/tag.
- `publish-nightly.yml` — Tests, packages Windows/Linux/macOS (Intel & ARM) portable zip archives, and publishes the `nightly` pre-release.
- `publish-release.yml` — Tests, packages portable zip archives, and uploads them to a versioned GitHub Release.
- `ci-scripts.yml` — Triggers downstream nightly builds when `ci-scripts` itself changes.

The target Pharo version (`PHARO_VERSION`) is configured centrally in these workflows.

## Packaging & Helper Scripts (`.github/scripts/`)

- `build-win.ps1`, `build-linux.sh`, `build-mac.sh` — Package portable OpenPonk zip archives with platform launchers, bundled offline user guide (`image/docs/user-guide/`), `OPVersion` metadata, and generated `README.txt`.
- `bundle-user-guide.sh` — Merges the core `openponk` user guide and installed plugin notation docs from SmalltalkCI's Iceberg directory and the checked-out workspace into `image/docs/user-guide/` (used by `build-linux.sh` and `build-mac.sh`; matching logic runs inline in `build-win.ps1`).
- `readmecommon.txt` — Short end-user pointer section appended to every packaged `README.txt` (getting started, opening the bundled or online User Guide, saving reminder, hang recovery).
- `prepare-patched-pharo-vm.sh`, `check-line-endings.sh`, `preLoad.st`, `postLoad.st`, `save-stats.sh` — VM preparation, LF line-ending verification, SmalltalkCI load hooks, and download statistics preservation.

## Documentation

For the full repository catalog and architecture overview, see [`OpenPonk/.github`](https://github.com/OpenPonk/.github/blob/main/profile/README.md).
