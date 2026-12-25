<h1 align="center">FastFetch Atelier</h1>

<p align="center">
  <b>Make your terminal yours.</b><br>
  A curated customization suite for FastFetch — 6 polished presets, 415 optimized stickers,<br>
  93 curated ASCII &amp; ANSI artworks, real Kitty screenshots, and an optional Material 3 showcase gallery.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/platform-Linux-2EA043?style=for-the-badge&logo=linux&logoColor=white" alt="Linux">
  <img src="https://img.shields.io/badge/configs-6%20presets-6750A4?style=for-the-badge" alt="6 Config Presets">
  <img src="https://img.shields.io/badge/stickers-415-0061A4?style=for-the-badge" alt="415 Stickers">
  <img src="https://img.shields.io/badge/ASCII%2FANSI-93-7D5260?style=for-the-badge" alt="93 ASCII/ANSI Artworks">
  <a href="https://mohit-bhole.github.io/fastfetch-atelier/">
    <img src="https://img.shields.io/badge/optional%20gallery-live-4F378B?style=for-the-badge&logo=githubpages&logoColor=white" alt="Optional Web Gallery">
  </a>
</p>

<p align="center">
  <a href="#configuration-showcase">Configs</a> ·
  <a href="#sticker-preview">Stickers</a> ·
  <a href="#ascii--ansi-preview">ASCII</a> ·
  <a href="#quick-install-recommended">Install</a> ·
  <a href="#cli-reference">CLI</a> ·
  <a href="#terminal-compatibility">Terminals</a> ·
  <a href="#credits--licenses">Licenses</a>
</p>

---

## Configuration Showcase

Actual `1280×720` (16:9) screenshots captured inside Kitty (`JetBrainsMono Nerd Font Mono`) with sanitized demo host/user/IP/disk/age values.

<div align="center">
<table>
  <tr>
    <td width="50%" align="center">
      <a href="assets/screenshots/configs/startup.png"><img src="assets/screenshots/configs/startup.png" alt="Startup preset screenshot" width="100%"></a><br>
      <b>Startup</b> · <code>startup.jsonc</code>
    </td>
    <td width="50%" align="center">
      <a href="assets/screenshots/configs/config.png"><img src="assets/screenshots/configs/config.png" alt="Default preset screenshot" width="100%"></a><br>
      <b>Default</b> · <code>config.jsonc</code>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <a href="assets/screenshots/configs/minimal.png"><img src="assets/screenshots/configs/minimal.png" alt="Minimal preset screenshot" width="100%"></a><br>
      <b>Minimal</b> · <code>configs/minimal.jsonc</code>
    </td>
    <td width="50%" align="center">
      <a href="assets/screenshots/configs/detailed.png"><img src="assets/screenshots/configs/detailed.png" alt="Detailed preset screenshot" width="100%"></a><br>
      <b>Detailed</b> · <code>configs/detailed.jsonc</code>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <a href="assets/screenshots/configs/ascii.png"><img src="assets/screenshots/configs/ascii.png" alt="ASCII preset screenshot" width="100%"></a><br>
      <b>ASCII</b> · <code>configs/ascii.jsonc</code>
    </td>
    <td width="50%" align="center">
      <a href="assets/screenshots/configs/cyberpunk.png"><img src="assets/screenshots/configs/cyberpunk.png" alt="Cyberpunk preset screenshot" width="100%"></a><br>
      <b>Cyberpunk</b> · <code>configs/cyberpunk.jsonc</code>
    </td>
  </tr>
</table>
</div>

| Preset | Filename | Modules | Purpose | Launch command |
| --- | --- | :---: | --- | --- |
| **Default** | [`config.jsonc`](config.jsonc) | 18 | Balanced everyday system overview | `./launch.sh -c config` |
| **Startup** | [`startup.jsonc`](startup.jsonc) | 17 | Default launcher preset for new terminal sessions | `./launch.sh` |
| **Minimal** | [`configs/minimal.jsonc`](configs/minimal.jsonc) | 9 | Clean, compact essentials for quick checks | `./launch.sh -c minimal` |
| **Detailed** | [`configs/detailed.jsonc`](configs/detailed.jsonc) | 23 | Expanded hardware, display, audio, and network stats | `./launch.sh -c detailed` |
| **ASCII** | [`configs/ascii.jsonc`](configs/ascii.jsonc) | 13 | Built for plain-text & ANSI artwork across any terminal | `./launch.sh -m ascii -c ascii` |
| **Cyberpunk** | [`configs/cyberpunk.jsonc`](configs/cyberpunk.jsonc) | 14 | High-contrast neon styling with bold dividers | `./launch.sh -c cyberpunk` |

---

## Sticker Preview

A curated 15-sticker sample from the 415-sticker collection, rendered using lightweight WebP thumbnails (`≤512px`). Runtime installs use optimized `768px` PNGs so Kitty graphics rendering works natively without downloading the `~970 MiB` originals.

<div align="center">
<table>
  <tr>
    <td width="20%" align="center"><img src="assets/thumbnails/stickers/001.webp" alt="Sticker 001" height="120"></td>
    <td width="20%" align="center"><img src="assets/thumbnails/stickers/014.webp" alt="Sticker 014" height="120"></td>
    <td width="20%" align="center"><img src="assets/thumbnails/stickers/020.webp" alt="Sticker 020" height="120"></td>
    <td width="20%" align="center"><img src="assets/thumbnails/stickers/028.webp" alt="Sticker 028" height="120"></td>
    <td width="20%" align="center"><img src="assets/thumbnails/stickers/032.webp" alt="Sticker 032" height="120"></td>
  </tr>
  <tr>
    <td width="20%" align="center"><img src="assets/thumbnails/stickers/038.webp" alt="Sticker 038" height="120"></td>
    <td width="20%" align="center"><img src="assets/thumbnails/stickers/043.webp" alt="Sticker 043" height="120"></td>
    <td width="20%" align="center"><img src="assets/thumbnails/stickers/253.webp" alt="Sticker 253" height="120"></td>
    <td width="20%" align="center"><img src="assets/thumbnails/stickers/260.webp" alt="Sticker 260" height="120"></td>
    <td width="20%" align="center"><img src="assets/thumbnails/stickers/300.webp" alt="Sticker 300" height="120"></td>
  </tr>
  <tr>
    <td width="20%" align="center"><img src="assets/thumbnails/stickers/350.webp" alt="Sticker 350" height="120"></td>
    <td width="20%" align="center"><img src="assets/thumbnails/stickers/400.webp" alt="Sticker 400" height="120"></td>
    <td width="20%" align="center"><img src="assets/thumbnails/stickers/450.webp" alt="Sticker 450" height="120"></td>
    <td width="20%" align="center"><img src="assets/thumbnails/stickers/500.webp" alt="Sticker 500" height="120"></td>
    <td width="20%" align="center"><img src="assets/thumbnails/stickers/572.webp" alt="Sticker 572" height="120"></td>
  </tr>
</table>
</div>

<p align="center">
  <b><a href="https://mohit-bhole.github.io/fastfetch-atelier/">Browse all 415 stickers in the optional web gallery →</a></b>
</p>

---

## ASCII & ANSI Preview

93 curated artworks organized across 7 categories (`logos`: 35, `retro`: 29, `minimal`: 12, `abstract`: 11, `gaming`: 3, `anime`: 2, `animals`: 1). Below are verbatim plain-text excerpts:

**[`assets/ascii/minimal/cat.txt`](assets/ascii/minimal/cat.txt)** (Starter asset · 18×3):
```text
   |\\__/,|   (`\\
 _.|o o  |_   ) )
-(((---(((--------
```

**[`assets/ascii/logos/ghostbsd.txt`](assets/ascii/logos/ghostbsd.txt)** (FastFetch Contributors · MIT · 20×13):
```text
           ,gggggg.
        ,agg9*   .g)
      .agg* ._.,gg*
    ,gga*  (ggg*'
   ,ga*       ,ga*
  ,ga'     .ag*
 ,ga'   .agga'
 9g' .agg'g*,a
 'gggg*',gga'
      .gg*'
    .gga*
  .gga*
 (ga*
```

**[`assets/ascii/retro/roy-estd.txt`](assets/ascii/retro/roy-estd.txt)** (Carsten Cumbrowski / Roy/SAC · [FAL-1.3](assets/ascii/licenses/FAL-1.3.txt) · 30×8):
```text
▄█▀██   ■▄
▓█ ▓▀  ▄  ▌─── ▄ ─ ▄  ▄▄ ▄ ──┐
▓█▄   █ ▀ █▄  █ █ █ █ ▓ █ █ r│
▓█ ▄▄  ▀▄ █ ▄ ▓▀  ▓▀  ▒ ▀ █ o│
▀█▄▓█ █▄▀ ▀▄▓ ▀▄█ ▀▄█ ░  ▐▌ y│
 ─ ────────────── ■▄ ── ▄▀ ──┘
                     ▀▀
```

> **ANSI-colored artwork:** Plain GitHub Markdown does not interpret terminal escape sequences. View colored works like [`assets/ascii/abstract/chess.ansi`](assets/ascii/abstract/chess.ansi) and [`assets/ascii/gaming/gamebtw.ansi`](assets/ascii/gaming/gamebtw.ansi) (both **GPL-3.0** by NNBnh) in your terminal via `./launch.sh --mode ascii` or in the [optional web gallery](https://mohit-bhole.github.io/fastfetch-atelier/). Full attribution is recorded in [`assets/ascii/CREDITS.md`](assets/ascii/CREDITS.md).

---

## Quick Install (Recommended)

**Download only what you need.** `install.sh` is pure Bash (`curl` or `wget`, `tar`, `sha256sum`) — **no Git, Python, Node, or Pillow required**. It installs into `${XDG_DATA_HOME:-$HOME/.local/share}/fastfetch-atelier` by default and refuses to overwrite `~/.config/fastfetch`. If an older `fastfetch-stickers` installation exists, it is left untouched (no automatic migration).

> [!NOTE]
> **Release & repository status:** `v1.0.0` excludes sticker assets (only core code/configs, `LICENSE`, and the ASCII/ANSI pack are included in the release archives). Sticker packs can still be built later with `scripts/build_release.sh --include-stickers`.

### Measured release package sizes (`v1.0.0`)

| Artifact | Exact Size | Contents |
| --- | ---: | --- |
| `fastfetch-atelier-core-v1.0.0.tar.gz` | **6.65 KiB** (6,809 B) | `LICENSE`, `launch.sh`, all 6 `.jsonc` configs, `configs.json` |
| `fastfetch-atelier-ascii-pack-v1.0.0.tar.gz` | **41.33 KiB** (42,324 B) | 93 normalized artworks, `metadata.json`, `ascii.json`, `CREDITS.md`, 3 license files |
| `SHA256SUMS.txt` | **212 B** (212 B) | SHA-256 checksums for both release archives |

> Sticker archives and individual `sticker-*.png` files are **not included** in `v1.0.0`. Running `install.sh --stickers` or `--all-stickers` against `v1.0.0` exits with a clear error before making changes.

### Download & run `install.sh`

```sh
curl -fsSL "https://raw.githubusercontent.com/Mohit-Bhole/fastfetch-atelier/v1.0.0/install.sh" -o install.sh
chmod +x install.sh
./install.sh --config ascii --ascii-category logos
```

### Selective install examples

```sh
./install.sh
./install.sh --config minimal
./install.sh --config ascii --ascii-category logos,retro
./install.sh --config ascii --ascii-file logos/arch.txt
./install.sh --configs minimal,detailed,cyberpunk
```

Add an alias to `~/.bashrc` or `~/.zshrc`:

```sh
alias ff="$HOME/.local/share/fastfetch-atelier/launch.sh"
```

### Updating & Uninstalling

`install.sh` records ownership and SHA-256 hashes in `.installed-manifest`.

```sh
./install.sh --update
./install.sh --update --version v1.0.1
./install.sh --uninstall
```

### Developer / Maintainer Clone

> **Large clone:** The repository contains approximately 970 MiB of original sticker images. `--depth 1` skips commit history, not tracked assets.

```sh
git clone --depth 1 https://github.com/Mohit-Bhole/fastfetch-atelier.git ~/fastfetch-atelier
cd ~/fastfetch-atelier
./launch.sh
```

---

## CLI Reference

### `install.sh`

| Flag | Description |
| --- | --- |
| `--config <preset>` | Install one preset and save it as `.default-config` |
| `--configs <p1,p2,...>` | Install multiple presets |
| `--stickers <id1,id2,...>` | Download individual optimized sticker PNGs (releases built with `--include-stickers`; rejected in `v1.0.0`) |
| `--all-stickers` | Download the full runtime sticker archive (releases built with `--include-stickers`; rejected in `v1.0.0`) |
| `--ascii-category <c1,c2,...>` | Install selected ASCII/ANSI categories |
| `--ascii-file <rel/path>` | Install specific artwork files |
| `--update` | Update saved components, preserving locally modified files |
| `--uninstall` | Remove only tracked installed files |
| `--dir <path>` | Custom install path; refuses `$HOME/.config/fastfetch` |
| `--version <ver>` | Pin a release tag |
| `--base-url <url>` | Override download base URL |
| `-n, --dry-run` | Print planned actions without changing files |
| `-h, --help` | Show help |

### `launch.sh`

| Flag | Description |
| --- | --- |
| `-m, --mode <sticker\|ascii>` | Select sticker or ASCII mode |
| `-c, --config <name\|path>` | Select preset or explicit JSONC config |
| `-r, --random` | Select a random asset |
| `-s, --sequential` | Cycle sequentially |
| `-n, --dry-run` | Print resolved FastFetch command |
| `-h, --help` | Show help and installed presets |

```sh
./launch.sh
./launch.sh -m sticker -c minimal --random
./launch.sh -m ascii -c ascii --sequential
./launch.sh -n -c cyberpunk
FASTFETCH_DIR=/path/to/dir ./launch.sh
```

---

## Dependencies

| Tier | Tools | Notes |
| --- | --- | --- |
| Runtime | Bash 4.4+, FastFetch, coreutils, findutils | Required by `launch.sh` |
| Installer | curl or wget, tar, gzip, sha256sum | Required by `install.sh` |
| Optional | Nerd Font, Python 3 | Nerd Font renders icons; Python enables manifest JSON reads |
| Maintainer | Python 3 + Pillow, Kitty, Hyprland, grim, Node.js, Git | Used for asset processing, screenshots, manifests, and release builds |

---

## Terminal Compatibility

- **Sticker mode** uses the Kitty graphics protocol (Kitty, Ghostty, WezTerm).
- **ASCII mode** uses file-based text artwork and works in ANSI-capable terminals such as foot and Alacritty.

---

## Troubleshooting

- **FastFetch not found:** Install FastFetch using your distribution's package manager.
- **No sticker or ASCII assets:** Install the corresponding assets or omit explicit mode to use FastFetch's built-in logo.
- **Missing sticker image:** Your terminal may not support the Kitty graphics protocol; use `./launch.sh --mode ascii`.
- **Missing icons:** Install and select a Nerd Font.
- **Checksum mismatch:** Do not disable verification. Retry and verify the release checksum file.
- **Modified config skipped during update:** This is expected safety behavior; review the warning and merge changes manually if needed.

---

## Optional Web Gallery

Browse all 415 stickers, 93 ASCII/ANSI artworks, and 6 config screenshots at **[mohit-bhole.github.io/fastfetch-atelier](https://mohit-bhole.github.io/fastfetch-atelier/)**.

To run locally:

```sh
python3 -m http.server 8080
```

Open `http://localhost:8080`.

Collaborators can manage stickers in `images/` through GitHub Sync using a fine-grained PAT with `Contents: Read and write`. The token is stored in browser `localStorage`.

---

## Supported & Tested Environments

- **Arch Linux:** directly tested locally with Bash 5.3.20, coreutils 9.12, findutils 4.11.0, FastFetch 2.73.1, Kitty 0.51.1.
- **Ubuntu 24.04 / Debian 12 / Fedora 41:** covered by the configured CI matrix. See GitHub Actions for current results.
- **Windows / macOS:** not supported or tested.

## Known Limitations

- The `v1.0.0` GitHub Release ships only the core package (`LICENSE`, `launch.sh`, configs) and ASCII/ANSI artwork pack — **no sticker assets are included in `v1.0.0`**.
- The Git repository still holds approximately 970 MiB of original images under `images/`; optimized runtime PNGs (~73 MiB) are only produced when building with `--include-stickers`, and gallery thumbnails occupy ~21 MiB.
- `images/050.png` contains WebP data despite its extension; manifest metadata records its actual format.
- Browser batch ZIP downloads are built in memory; the gallery warns above 100 MiB.
- OS-age display uses GNU `stat -c %W /` and reports unavailable when the filesystem does not expose birth time.

---

## Repository Structure

```text
fastfetch-atelier/
├── .github/workflows/
│   ├── update-manifest.yml
│   └── validate.yml
├── assets/
│   ├── ascii/
│   ├── ascii-originals/
│   ├── screenshots/configs/
│   └── thumbnails/stickers/
├── configs/
├── images/
├── scripts/
│   ├── build_release.sh
│   ├── compress_images.py
│   ├── generate_config_screenshots.py
│   ├── generate_manifest.py
│   ├── generate_thumbnails.py
│   ├── test_configs.sh
│   └── test_launcher.sh
├── config.jsonc
├── startup.jsonc
├── LICENSE
├── install.sh
├── launch.sh
├── stickers.json
├── ascii.json
├── configs.json
├── index.html
├── styles.css
├── app.js
└── README.md
```

### Building a Release

```sh
./scripts/build_release.sh --version v1.0.0
```

By default, the script creates the core archive (including `LICENSE`), the ASCII/ANSI pack, and `SHA256SUMS.txt` under `dist/release/v1.0.0/` **without sticker assets**. Pass `--include-stickers` to additionally build the optimized runtime sticker archive and individual `sticker-*.png` files.

---

## Credits & Licenses

- **Code & Configuration (MIT):** Copyright (c) 2026 Mohit Bhole. See [`LICENSE`](LICENSE). The MIT License covers **only** the code and configuration files in this repository (`install.sh`, `launch.sh`, `app.js`, `index.html`, `styles.css`, `scripts/`, `.github/`, `config.jsonc`, `startup.jsonc`, `configs/`). **Stickers and third-party ASCII/ANSI artwork are not covered by the MIT License.**
- **Stickers (not included in `v1.0.0` release archives):** 415 total in the repository history/gallery, collected from multiple sources. Only 53 are sourced from `Maheswara660/fastfetch`, verified against upstream commit `2df4f8b`; the remaining 362 have no traceable upstream artist or license. Third-party artwork remains the property of its creators. For credit or removal requests, [open an issue](https://github.com/Mohit-Bhole/fastfetch-atelier/issues).
  - **53 stickers (`001.png`–`210.png`, sparse set):** [Maheswara660/fastfetch](https://github.com/Maheswara660/fastfetch/tree/main/images), commit `2df4f8b`.
  - **42 stickers (`211.png`–`252.png`):** maintainer's personal collection, added in commit `4f9eaea`.
  - **320 stickers (`253.png`–`572.png`):** added through historical [PR #1](https://github.com/Mohit-Bhole/fastfetch-stickers/pull/1) (commit `9c52a2d`).
- **ASCII/ANSI artwork (not covered by MIT):** See [`assets/ascii/CREDITS.md`](assets/ascii/CREDITS.md) for per-file attribution and licenses.
  - FastFetch logos: MIT.
  - NNBnh ANSI artwork: GPL-3.0.
  - Roy/SAC artwork: Free Art License 1.3. Original CP437 files are preserved under `assets/ascii-originals/roy/`.
