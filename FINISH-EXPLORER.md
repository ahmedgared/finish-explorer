# Finish Explorer

A modified version of [Arke](https://github.com/Koimsurai/Arke) 0.15.0, renamed and rebuilt.
Arke is Copyright (C) 2026 Koimsurai, licensed under AGPL-3.0-only with additional terms under
section 7; see `NOTICE`, `LICENSE` and `TRADEMARK.md`. Finish Explorer is not affiliated with,
endorsed by or supported by Koimsurai.

## What was changed (2026-12-24)

- **Name.** The product name, window and taskbar titles, the About page, the Start menu shortcut,
  the exe's version resource and every interface text now say *Finish Explorer* instead of *Arke*
  (`crates/app/src/build_info.rs`, `crates/app/locales/*.yml`, `crates/app/arke.rc`).
- **Icon.** New artwork, no Arke logo: `crates/app/assets/brand/finish-explorer.svg`,
  `finish-explorer-small.svg`, and the generated `arke.ico`, `arke-32.png`, `arke-96.png`.
- **Its own self-updater.** `build_info::RELEASES_REPO` is `ahmedgared/finish-explorer`, so
  updates come from this build's own repository and nowhere else: the updater reads that repo's
  `releases/latest`, takes the `FinishExplorer-<version>-setup.exe` asset, and installs it only
  when its SHA-256 matches the `digest` the release publishes (no digest, no update). It runs the
  installer silently and exits. Nothing in the update path refers to `Koimsurai/Arke`.
- **Its own data.** `arke_platform::paths::APP_DIR` is `Finish Explorer`, so it keeps its settings
  apart from an installed Arke, and its Start menu shortcut is `Finish Explorer.lnk`.
- **Legal notices kept.** The `Copyright (C) 2026 Koimsurai` notice stays in every source file and
  in Settings › About, and the About page and `NOTICE` now say that this is a modified version,
  with the date of the change (license section 5, and sections 7(b) and 7(c) of `NOTICE`).

## Names that stay

Crate names (`arke-app`, `arke-core`, ...), the binary target names (`arke`, `arke-indexd`,
`arke-video-host`) and file paths keep their names: the license's trademark section says file,
crate and module names inside the source don't have to change, and renaming the binary targets
would mean touching the resource and link-argument wiring in `crates/app/build.rs`. The shipped
executable is renamed to `FinishExplorer.exe` after the build (see the workflow).

## Building

Windows x64, from a Windows machine or `windows-latest` on GitHub Actions:

```
cargo build --locked --profile release-fast -p arke-app -p arke-indexd -p arke-video-host --bins
```

The release profile (`lto = "fat"`, `codegen-units = 1`) is the upstream one; `release-fast` skips
LTO so the build finishes in a fraction of the time. Ship `arke.exe` (as `FinishExplorer.exe`),
`arke-indexd.exe` and `arke-video-host.exe` in one folder.

`.github/workflows/finish-explorer-build.yml` does exactly this and uploads the zip (and an
installer, when Inno Setup is present).
