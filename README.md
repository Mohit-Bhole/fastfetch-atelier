# FastFetch Stickers

A Material 3 sticker gallery for previewing, downloading, and managing stickers in `Images/`.

## Features
- **Material 3 UI** with light/dark mode and 5 dynamic color themes
- **Instant search, sort & favorites** + Compact / Comfortable / Large grid density
- **Lightbox preview** with Checkerboard, Dark, Light, and **Fastfetch Terminal Mockup** backgrounds
- **Fastfetch config snippet** generator & one-click copy
- **Single & batch ZIP download** (zero-dependency client-side ZIP)
- **Add Sticker** directly to `Images/` via GitHub Sync (using a fine-grained PAT with `Contents: Read and write`), or preview locally

## How `Images/` Sync Works
- [stickers.json](stickers.json) lists all stickers in `Images/` and is automatically updated by [.github/workflows/update-manifest.yml](.github/workflows/update-manifest.yml) whenever `Images/` changes on `main`.
- You can also regenerate it locally anytime:
  ```bash
  python3 scripts/generate_manifest.py
  ```

## Hosting on GitHub Pages
1. Open **Settings → Pages** in `VedantBakre/FastFetch`.
2. Under **Build and deployment**, set **Source** to **Deploy from a branch**, branch **`main`**, folder **`/ (root)`**.
3. Save—GitHub Pages will serve `index.html` and `Images/`.
