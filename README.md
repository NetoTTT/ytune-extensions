# ytune-extensions

Catalog of browser extensions **validated for YTune**. The YTune Lite app (Windows, WebView2) reads [`index.json`](index.json) from this repository to show which extensions can be installed.

YTune does not develop ad blockers or any other extension. It provides an extension system; users choose what, if anything, to install.

## How the app consumes `index.json`

1. YTune fetches `https://raw.githubusercontent.com/NetoTTT/ytune-extensions/main/index.json`.
2. It lists the entries in `extensions` (filtered by `platforms` and `min_ytune`).
3. On install, it downloads `package.url` (a release asset of this repo), checks the file size and **sha256** against `package.size` / `package.sha256`, and refuses the package on mismatch.
4. It unpacks the zip (`manifest.json` is always at the zip root) and loads it as an unpacked extension.

Schema (version `1`):

| Field | Meaning |
|---|---|
| `id` | Stable catalog id |
| `name`, `description`, `description_pt` | Display text |
| `author`, `license`, `homepage`, `source` | Credits and where to get the source |
| `version` | Upstream version |
| `platforms`, `min_ytune` | Where it is offered |
| `min_ytune_by_platform` | Optional per-OS minimum (e.g. `{"linux": "0.3.1"}`); wins over `min_ytune` for that OS, older apps ignore it |
| `tiers` | Optional per-OS tier: `native` (full extension runtime, Windows) or `declarative` (Linux: the package's network rules, scriptlets and CSS only) |
| `package` | `url`, `sha256`, `size` (bytes) of the zip |
| `permissions`, `host_permissions` | Copied from the extension manifest, shown to the user |
| `validated` | YTune build, date and notes of the last manual validation |
| `pending_validation` | `true` when the version changed after the last validation |

## How entries are validated

Every entry is tested manually in YTune before it is accepted: install, load, playback for a number of tracks, checking for breakage. Changes reach `main` only through pull requests approved by the repository owner. Automated updates (see below) open a PR marked *pending validation*; the owner tests the new version, updates `validated`, and merges.

### Automatic uBOL updates

[`.github/workflows/update-ubol.yml`](.github/workflows/update-ubol.yml) runs weekly (and on demand). [`scripts/update-ubol.sh`](scripts/update-ubol.sh) fetches the latest uBOL-home release, takes the Chromium asset unmodified (re-zipped only if `manifest.json` is not at the root), publishes it as release `ubol-<version>` here, and updates the entry. If `index.json` changed, a PR is opened instead of pushing to `main`.

## Proposing an extension

Open an issue or a pull request with: the extension name, upstream repository, license (must allow redistribution), the exact release asset you propose, and what you tested in YTune. Packages must be unmodified upstream builds with public source.

## Credits and licensing

- **uBlock Origin Lite** by Raymond Hill (gorhill), licensed GPL-3.0, redistributed **unmodified**. Releases: <https://github.com/uBlockOrigin/uBOL-home>. Source: <https://github.com/gorhill/uBlock> (`platform/mv3`).
- This repository (catalog, scripts) is licensed under the [GNU GPL v3](LICENSE).
