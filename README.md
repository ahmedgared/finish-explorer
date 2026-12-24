<p align="center"><img src="crates/app/assets/brand/finish-explorer.svg" width="96" alt="Finish Explorer icon"></p>

<h1 align="center">Finish Explorer</h1>

<p align="center"><b>A fast file explorer for Windows.</b><br>
GPU-rendered, written in Rust, one small exe.</p>

<p align="center">
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011-c2410c" alt="Windows 10 and 11">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-AGPL--3.0-c2410c" alt="AGPL-3.0"></a>
</p>

## Download

- **Installer:** [FinishExplorer-setup.exe](https://github.com/ahmedgared/finish-explorer/releases/download/v0.15.3/FinishExplorer-0.15.3-setup.exe) — Start menu entry, uninstaller, an entry in Settings › Apps.
- **Portable:** [FinishExplorer-windows-x64.zip](https://github.com/ahmedgared/finish-explorer/releases/download/v0.15.3/FinishExplorer-windows-x64.zip) — unzip it and run `FinishExplorer.exe`.

Every release: https://github.com/ahmedgared/finish-explorer/releases

Windows 10/11 x64. Keep the three programs in the same folder: `FinishExplorer.exe`, `arke-indexd.exe` and `arke-video-host.exe` (the app starts the other two from its own folder). Settings live in `%APPDATA%\Finish Explorer`, apart from an installed Arke.

There is no telemetry. The app updates itself from this repository only: Settings › About checks
`ahmedgared/finish-explorer` for a newer release, downloads its installer, and installs it only
after the download matches the SHA-256 the release publishes. It never contacts the upstream
project. You can also update by hand: download a newer release.

## Arabic file names

Arabic, and other right-to-left, file and folder names work normally, and the text fields handle right-to-left text. The interface itself is translated into English, 简体中文, 繁體中文, Deutsch, Español, Português (BR), 日本語, Русский, Français, 한국어 and ไทย; Arabic is not one of them yet.

## What this is, and where it comes from

Finish Explorer is a **modified version of Arke 0.15.0**, Copyright (C) 2026 Koimsurai, used under the GNU Affero General Public License, version 3 only, together with the additional terms under section 7 of that license, which are kept:

- the notice "Copyright (C) 2026 Koimsurai" stays in the source and in Settings › About;
- this version is marked as a modified version of Arke, with the date of the change, here and in the About page;
- the name Koimsurai is not used to promote it, and no rights to the Arke name or logo are claimed.

It is not affiliated with, endorsed by or supported by the original author, and it is not the Arke project.

In short, what changed: it is renamed to Finish Explorer, it has a new icon, its self-updater is removed, and it keeps its own data folder. The full list, and the names that were deliberately left alone, is in [FINISH-EXPLORER.md](FINISH-EXPLORER.md).

- Upstream source: https://github.com/Koimsurai/Arke
- License: [LICENSE](LICENSE) (AGPL-3.0-only), additional terms in [NOTICE](NOTICE)
- Third-party material: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md), [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)
- Trademarks: [TRADEMARK.md](TRADEMARK.md)

## Building

Windows x64, from a Windows machine or `windows-latest` on GitHub Actions:

```
cargo build --locked --profile release-fast -p arke-app -p arke-indexd -p arke-video-host --bins
```

Ship `arke.exe` as `FinishExplorer.exe`, next to `arke-indexd.exe` and `arke-video-host.exe`. `.github/workflows/finish-explorer-build.yml` does exactly this on every push to `main` and uploads the portable zip and the installer as artifacts.
