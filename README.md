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

- `build-win.ps1`, `build-linux.sh`, `build-mac.sh` — Package portable OpenPonk zip archives with platform launchers, `OPVersion` metadata, and generated `README.txt`.
- `readmecommon.txt` — Common end-user instructions appended to every packaged `README.txt` (projects/models/diagrams, saving, snapping, keyboard shortcuts).
- `prepare-patched-pharo-vm.sh`, `check-line-endings.sh`, `preLoad.st`, `postLoad.st`, `save-stats.sh` — VM preparation, LF line-ending verification, SmalltalkCI load hooks, and download statistics preservation.

## Documentation

For the full repository catalog and architecture overview, see [`OpenPonk/.github`](https://github.com/OpenPonk/.github/blob/main/profile/README.md).
