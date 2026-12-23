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
  <a href="https://mohit-bhole.github.io/fastfetch-stickers/">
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
  <b><a href="https://mohit-bhole.github.io/fastfetch-stickers/">Browse all 415 stickers in the optional web gallery →</a></b>
</p>

---

## ASCII & ANSI Preview

93 curated artworks organized across 7 categories (`logos`: 35, `retro`: 29, `minimal`: 12, `abstract`: 11, `gaming`: 3, `anime`: 2, `animals`: 1). Below are verbatim plain-text excerpts:

**[`assets/ascii/minimal/cat.txt`](assets/ascii/minimal/cat.txt)** (Starter asset · 18×3):
```text
   |\__/,|   (`\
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

> **ANSI-colored artwork:** Plain GitHub Markdown does not interpret terminal escape sequences. View colored works like [`assets/ascii/abstract/chess.ansi`](assets/ascii/abstract/chess.ansi) and [`assets/ascii/gaming/gamebtw.ansi`](assets/ascii/gaming/gamebtw.ansi) (both **GPL-3.0** by NNBnh) in your terminal via `./launch.sh --mode ascii` or in the [optional web gallery](https://mohit-bhole.github.io/fastfetch-stickers/). Full attribution is recorded in [`assets/ascii/CREDITS.md`](assets/ascii/CREDITS.md).

---

## Quick Install (Recommended)

**Download only what you need.** `install.sh` is pure Bash (`curl` or `wget`, `tar`, `sha256sum`) — **no Git, Python, Node, or Pillow required**. It installs into `${XDG_DATA_HOME:-$HOME/.local/share}/fastfetch-atelier` by default and refuses to overwrite `~/.config/fastfetch`. If an older `fastfetch-stickers` installation exists, it is left untouched (no automatic migration).

> [!NOTE]
> **Release &amp; repository status:** The `v1.0.0` release packages below have been built and verified locally with `scripts/build_release.sh`, **not yet published** as a GitHub Release. Remote `./install.sh` commands require publishing the matching tagged release first (or passing `--base-url <url>` to point at a mirror or local HTTP server). The GitHub repository slug currently remains `Mohit-Bhole/fastfetch-stickers`.

### Measured release package sizes (`v1.0.0`)

| Artifact | Exact Size | Contents |
| --- | ---: | --- |
| `fastfetch-atelier-core-v1.0.0.tar.gz` | **5.25 KiB** (5,376 B) | `launch.sh`, all 6 `.jsonc` configs, `configs.json` |
| `fastfetch-atelier-ascii-pack-v1.0.0.tar.gz` | **41.33 KiB** (42,324 B) | 93 normalized artworks, `metadata.json`, `ascii.json`, `CREDITS.md`, 3 license files |
| `fastfetch-atelier-stickers-runtime-768-v1.0.0.tar.gz` | **73.01 MiB** (76,558,474 B) | All 415 optimized `768px` runtime PNGs + runtime `stickers.json` |
| `sticker-<NNN>.png` (individual) | **17.3–789.5 KiB** (median 89.3 KiB) | Single `768px` PNG matching the archive byte-for-byte |
| `SHA256SUMS.txt` | **33.56 KiB** (34,361 B) | SHA-256 checksums for every archive and individual sticker |

### Selective install examples

```sh
# Core only (5.25 KiB — launcher + all 6 configs; uses Fastfetch's built-in logo)
./install.sh

# Single preset (minimal)
./install.sh --config minimal

# Minimal preset + just 3 individual stickers (avoids the 73.01 MiB full pack)
./install.sh --config minimal --stickers 253,260,572

# Minimal preset + all 415 optimized runtime stickers
./install.sh --config minimal --all-stickers

# ASCII mode + selected categories (always includes CREDITS.md & license files)
./install.sh --config ascii --ascii-category logos,retro

# ASCII mode + a single artwork file
./install.sh --config ascii --ascii-file logos/arch.txt

# Multiple presets at once
./install.sh --configs minimal,detailed,cyberpunk
```

Add an alias to `~/.bashrc` or `~/.zshrc` to run it anywhere:

```sh
alias ff="$HOME/.local/share/fastfetch-atelier/launch.sh"
```

### Updating & Uninstalling

`install.sh` records ownership and SHA-256 hashes in `.installed-manifest` inside your install directory.

```sh
# Update saved components to the pinned (or --version) release
# Preserves locally modified owned files and unowned user files with a warning
./install.sh --update
./install.sh --update --version v1.0.1

# Safely remove only files installed by this installer (preserves user files)
./install.sh --uninstall
```

### Developer / Maintainer Clone (Full Repository)

> [!WARNING]
> **Large clone:** The full Git repository includes the original high-resolution sticker collection in `images/` (**~970 MiB**), WebP thumbnails (**~21 MiB**), and screenshots (**~1.1 MiB**). Use `--depth 1` to skip commit history; tracked files are still downloaded.

```sh
git clone --depth 1 https://github.com/Mohit-Bhole/fastfetch-stickers.git ~/fastfetch-atelier
cd ~/fastfetch-atelier
./launch.sh
```

---

## CLI Reference

### `install.sh`

| Flag | Description |
| --- | --- |
| `--config <preset>` | Install a single preset and save it as `.default-config` |
| `--configs <p1,p2,...>` | Install multiple presets (comma-separated) |
| `--stickers <id1,id2,...>` | Download individual `768px` runtime PNGs (e.g. `253,260,572`) |
| `--all-stickers` | Download the full 415-sticker runtime archive (`73.01 MiB`) |
| `--ascii-category <c1,c2,...>` | Install ASCII/ANSI categories (`logos`, `retro`, `minimal`, `abstract`, `gaming`, `anime`, `animals`) |
| `--ascii-file <rel/path>` | Install specific ASCII/ANSI artwork path(s) (repeatable or comma-separated) |
| `--update` | Update saved components; warns & preserves locally modified files |
| `--uninstall` | Remove only tracked in-scope files and empty directories |
| `--dir <path>` | Custom install path (refuses `$HOME/.config/fastfetch`) |
| `--version <ver>` | Pin a specific release tag (default: `v1.0.0`) |
| `--base-url <url>` | Override download base URL (mirrors or local HTTP server) |
| `-n, --dry-run` | Print planned actions without downloading or changing files |
| `-h, --help` | Show help and examples |

### `launch.sh`

Resolves configs and artwork relative to its own directory (overridable via `FASTFETCH_DIR`), working from any current directory without touching `~/.config/fastfetch`.

| Flag | Description |
| --- | --- |
| `-m, --mode <sticker\|ascii>` | Asset mode (default: `sticker`). If no assets are installed and `-m` is omitted, uses Fastfetch's built-in logo. Explicit `-m` with no matching assets exits with an install hint (never silently switches modes). |
| `-c, --config <name\|path>` | Preset name (overrides `.default-config`) or explicit `.jsonc` file path |
| `-r, --random` | Select a random asset |
| `-s, --sequential` | Cycle sequentially (default; state stored in `${XDG_STATE_HOME:-$HOME/.local/state}/fastfetch/`) |
| `-n, --dry-run` | Print the resolved `fastfetch` command without running it or updating state |
| `-h, --help` | Show help and list installed presets |

```sh
./launch.sh                                    # Default preset (or .default-config)
./launch.sh -m sticker -c minimal --random     # Minimal preset + random sticker
./launch.sh -m ascii -c ascii --sequential     # ASCII preset + sequential artwork
./launch.sh -n -c cyberpunk                    # Dry-run cyberpunk preset
./launch.sh --config detailed --dry-run        # Dry-run detailed preset
FASTFETCH_DIR=/path/to/dir ./launch.sh         # Use a custom resource directory
```

---

## Dependencies

| Tier | Tools | Notes |
| --- | --- | --- |
| **End-user required (runtime)** | `bash` (4.4+), [`fastfetch`](https://github.com/fastfetch-cli/fastfetch), coreutils, findutils | Needed to run `launch.sh` |
| **End-user required (installer)** | `curl` *or* `wget`, `tar`, `gzip`, `sha256sum` | Needed only for `install.sh` (no Git, Python, Node, or Pillow) |
| **End-user optional** | Nerd Font, Python 3 | Nerd Font renders icons in configs; Python 3 enables manifest JSON reads (`launch.sh` falls back to filesystem scanning without it) |
| **Maintainer-only** | Python 3 + Pillow, Kitty, Hyprland (`hyprctl`), `grim`, Node.js, Git | Used for thumbnails, runtime PNG optimization, screenshots, manifests, and release builds |

---

## Terminal Compatibility

- **Sticker mode (`--mode sticker`)** passes `--logo-type kitty`, requiring **Kitty graphics protocol** support (e.g. **Kitty**, **Ghostty**, **WezTerm**).
- **ASCII mode (`--mode ascii`)** passes `--logo-type file` and works in any ANSI-capable Linux terminal (including **foot**, **Alacritty**, or TTY sessions):
  ```sh
  ./launch.sh --mode ascii
  ```

---

## Troubleshooting

- **`Error: 'fastfetch' executable not found in PATH`** — Install Fastfetch using your package manager (e.g. `sudo pacman -S fastfetch`, `sudo apt install fastfetch`, `sudo dnf install fastfetch`).
- **`Error: No sticker assets found` / `No ascii assets found`** — You passed `--mode sticker` or `--mode ascii` explicitly on an install without that artwork type. Omit `--mode` to use Fastfetch's built-in logo, or install artwork with `./install.sh --stickers 001` / `./install.sh --ascii-category logos`.
- **Garbled or missing sticker image** — Your terminal may not implement the Kitty graphics protocol. Run `./launch.sh --mode ascii`.
- **Missing icons / boxes in output** — Install and select a Nerd Font (screenshots use `JetBrainsMono Nerd Font Mono`).
- **Checksum mismatch in `install.sh`** — Do not disable verification. Retry once; if it persists, verify the release `SHA256SUMS.txt` matches the uploaded assets.
- **Locally modified config skipped during `--update`** — Expected safety behavior. Inspect the warning, merge changes manually if desired, or back up and remove the file before re-running `--update`.

---

## Optional Web Gallery

Browse all 415 stickers (masonry layout + lazy-loaded WebP thumbnails), 93 ASCII/ANSI artworks (safe native ANSI & `$1`–`$9` renderer), and 6 config screenshots at **[mohit-bhole.github.io/fastfetch-stickers](https://mohit-bhole.github.io/fastfetch-stickers/)**.

To run locally (must be served over HTTP because it uses `fetch()`):

```sh
python3 -m http.server 8080
# Open http://localhost:8080
```

Collaborators can upload/delete stickers in `images/` via **GitHub Sync** using a fine-grained PAT (`Contents: Read and write`, stored only in browser `localStorage`).

---

## Supported & Tested Environments

- **Arch Linux** (directly tested locally): `GNU bash 5.3.20`, `GNU coreutils 9.12`, `GNU findutils 4.11.0`, `fastfetch 2.73.1`, `kitty 0.51.1`.
- **Ubuntu 24.04 / Debian 12 (bookworm) / Fedora 41**: Container test matrix configured in [`.github/workflows/validate.yml`](.github/workflows/validate.yml); **not yet executed remotely** (uncommitted).
- **Windows / macOS**: Not supported or tested.

## Known Limitations

- The `v1.0.0` GitHub Release archives are built and tested locally via `scripts/build_release.sh` and a local HTTP mock server, **not yet published** on GitHub Releases.
- The original `images/` directory in Git is `~970 MiB` (optimized runtime PNGs in the release pack are `73.01 MiB`, WebP gallery thumbnails are `~21 MiB`).
- `images/050.png` contains WebP bytes under a `.png` extension; manifests detect `actualFormat: "WEBP"`, and both `scripts/generate_thumbnails.py` and `scripts/compress_images.py` convert it cleanly (real PNG in the runtime pack).
- Browser batch ZIP downloads build archives in memory; the gallery warns above `100 MiB`.
- `config.jsonc` / `startup.jsonc` OS-age command uses GNU `stat -c %W /` and prints `unavailable` on filesystems that do not expose birth time.

---

## Repository Structure

```text
fastfetch-atelier/
├── .github/workflows/
│   ├── update-manifest.yml            auto-updates manifests on push
│   └── validate.yml                   cross-distro CI matrix (configured)
├── assets/
│   ├── ascii/                         93 ASCII/ANSI artworks, metadata.json, CREDITS.md, licenses/
│   ├── ascii-originals/               preserved CP437 Roy/SAC .ASC originals
│   ├── screenshots/configs/           6 sanitized 1280×720 Kitty screenshots
│   └── thumbnails/stickers/           415 WebP thumbnails (≤512px) for the web gallery
├── configs/                           minimal, detailed, ascii, cyberpunk presets
├── images/                            415 original stickers (001.png–572.png)
├── scripts/
│   ├── build_release.sh               reproducible release packager + validator
│   ├── compress_images.py             768px runtime PNG optimizer (PSNR ≥ 34 dB)
│   ├── generate_config_screenshots.py Kitty + Hyprland + grim screenshot capture
│   ├── generate_manifest.py           unified JSONC manifest generator
│   ├── generate_thumbnails.py         parallel WebP thumbnail generator
│   ├── test_configs.sh                manifest, launcher & frontend checks
│   └── test_launcher.sh               portable mock-fastfetch & security suite
├── config.jsonc / startup.jsonc       root Fastfetch configs
├── install.sh                         selective pure-Bash installer
├── launch.sh                          sticker, ASCII & core-only launcher
├── stickers.json / ascii.json / configs.json
├── index.html / styles.css / app.js   optional Material 3 web gallery
└── README.md
```

### Building a Release (Maintainers)

```sh
./scripts/build_release.sh --version v1.0.0
```

Produces reproducible archives (`fastfetch-atelier-core-v1.0.0.tar.gz`, `fastfetch-atelier-stickers-runtime-768-v1.0.0.tar.gz`, `fastfetch-atelier-ascii-pack-v1.0.0.tar.gz`), all 415 individual `sticker-*.png` files, and `SHA256SUMS.txt` in `dist/release/v1.0.0/`, validating exclusions, archive entry safety, license files, byte-identity, and checksums.

---

## Credits & Licenses

- **Stickers (`images/` — 415 total)**: The sticker collection comes from multiple distinct sources; only **53 of 415** stickers originate from `Maheswara660/fastfetch` (verified byte-for-byte via Git LFS SHA-256 OIDs against upstream commit `2df4f8b`). All third-party artwork remains the property of its respective creators, and no single upstream license applies across unrelated sets. If you are a rights holder requesting credit or removal, please [open an issue](https://github.com/Mohit-Bhole/fastfetch-stickers/issues).
  - **53 stickers (`001.png`–`210.png` sparse set)** — sourced from [Maheswara660/fastfetch](https://github.com/Maheswara660/fastfetch/tree/main/images) (commit `2df4f8b`).
  - **42 stickers (`211.png`–`252.png`)** — maintainer's personal collection from `~/.config/fastfetch/images` (added in commit `4f9eaea`; **not** sourced from `Maheswara660/fastfetch`).
  - **320 stickers (`253.png`–`572.png`)** — added via [PR #1](https://github.com/Mohit-Bhole/fastfetch-stickers/pull/1) on `Mohit-Bhole/fastfetch-stickers` (commit `9c52a2d`; **not** sourced from `Maheswara660/fastfetch`).

  <details>
  <summary>Exact list of the 53 stickers sourced from <code>Maheswara660/fastfetch</code></summary>

  ```text
  001.png, 002.png, 009.png, 012.png, 014.png, 015.png, 016.png, 020.png,
  022.png, 026.png, 027.png, 028.png, 029.png, 030.png, 031.png, 032.png,
  033.png, 034.png, 036.png, 037.png, 038.png, 039.png, 040.png, 041.png,
  043.png, 044.png, 049.png, 050.png, 051.png, 058.png, 059.png, 061.png,
  071.png, 077.png, 082.png, 093.png, 101.png, 105.png, 108.png, 109.png,
  112.png, 116.png, 120.png, 135.png, 140.png, 150.png, 155.png, 156.png,
  192.png, 198.png, 205.png, 206.png, 210.png
  ```

  </details>
- **ASCII & ANSI Artwork (`assets/ascii/`)**: See [`assets/ascii/CREDITS.md`](assets/ascii/CREDITS.md) for per-file attribution and license texts:
  - `fastfetch-cli/fastfetch` logos — **MIT** ([`assets/ascii/licenses/MIT-fastfetch.txt`](assets/ascii/licenses/MIT-fastfetch.txt))
  - `NNBnh/ansi` originals (`gamebtw.ansi`, `chess.ansi`) — **GPL-3.0** ([`assets/ascii/licenses/GPL-3.0-NNBnh.txt`](assets/ascii/licenses/GPL-3.0-NNBnh.txt))
  - Carsten Cumbrowski (**Roy/SAC**) personal ASCII works — **Free Art License 1.3** ([`assets/ascii/licenses/FAL-1.3.txt`](assets/ascii/licenses/FAL-1.3.txt)), reflecting both the original July 6, 2006 public-domain statement and the August 24, 2008 clarification requiring copies and derivatives to be released under FAL 1.3. Original CP437 `.ASC` files are preserved byte-identical in `assets/ascii-originals/roy/`.
