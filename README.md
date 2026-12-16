<h1 align="center">FastFetch Stickers</h1>

<p align="center">
  A curated collection of transparent PNG stickers for Fastfetch terminal logos,<br>
  with a searchable Material 3 gallery, terminal mockup preview, and collaborator upload support.
</p>

<p align="center">
  <a href="https://mohit-bhole.github.io/fastfetch-stickers/">
    <img src="https://img.shields.io/badge/EXPLORE%20GALLERY-6750A4?style=for-the-badge&logo=githubpages&logoColor=white" alt="Explore the gallery">
  </a>
</p>

<p align="center">
  <a href="#preview">Preview</a> ·
  <a href="#features">Features</a> ·
  <a href="#use-the-stickers">Use the stickers</a> ·
  <a href="#adding-stickers">Adding stickers</a> ·
  <a href="#run-the-gallery-locally">Run locally</a> ·
  <a href="#project-structure">Structure</a>
</p>

## Preview

<div align="center">
<table>
  <tr>
    <td width="20%" align="center"><img src="Images/001.png" alt="001" height="130"></td>
    <td width="20%" align="center"><img src="Images/002.png" alt="002" height="130"></td>
    <td width="20%" align="center"><img src="Images/009.png" alt="009" height="130"></td>
    <td width="20%" align="center"><img src="Images/012.png" alt="012" height="130"></td>
    <td width="20%" align="center"><img src="Images/014.png" alt="014" height="130"></td>
  </tr>
  <tr>
    <td width="20%" align="center"><img src="Images/015.png" alt="015" height="130"></td>
    <td width="20%" align="center"><img src="Images/016.png" alt="016" height="130"></td>
    <td width="20%" align="center"><img src="Images/020.png" alt="020" height="130"></td>
    <td width="20%" align="center"><img src="Images/022.png" alt="022" height="130"></td>
    <td width="20%" align="center"><img src="Images/Marin.png" alt="025" height="130"></td>
  </tr>
  <tr>
    <td width="20%" align="center"><img src="Images/026.png" alt="026" height="130"></td>
    <td width="20%" align="center"><img src="Images/027.png" alt="027" height="130"></td>
    <td width="20%" align="center"><img src="Images/028.png" alt="028" height="130"></td>
    <td width="20%" align="center"><img src="Images/029.png" alt="029" height="130"></td>
    <td width="20%" align="center"><img src="Images/030.png" alt="030" height="130"></td>
  </tr>
  <tr>
    <td width="20%" align="center"><img src="Images/031.png" alt="031" height="130"></td>
    <td width="20%" align="center"><img src="Images/032.png" alt="032" height="130"></td>
    <td width="20%" align="center"><img src="Images/033.png" alt="033" height="130"></td>
    <td width="20%" align="center"><img src="Images/034.png" alt="034" height="130"></td>
    <td width="20%" align="center"><img src="Images/036.png" alt="036" height="130"></td>
  </tr>
  <tr>
    <td width="20%" align="center"><img src="Images/037.png" alt="037" height="130"></td>
    <td width="20%" align="center"><img src="Images/038.png" alt="038" height="130"></td>
    <td width="20%" align="center"><img src="Images/039.png" alt="039" height="130"></td>
    <td width="20%" align="center"><img src="Images/040.png" alt="040" height="130"></td>
    <td width="20%" align="center"><img src="Images/041.png" alt="041" height="130"></td>
  </tr>
</table>
</div>

<p align="center">
  <b><a href="https://mohit-bhole.github.io/fastfetch-stickers/">Browse the full collection in the gallery →</a></b>
</p>

## Features

- **Material 3 Design System**: Dark/light mode and 5 dynamic color seed themes (Violet, Blue, Teal, Rose, Amber)
- **Live Search, Sort & Filters**: Search by filename, filter by Favorites or Active sticker, and sort by name or file size
- **Adjustable Grid Density**: Switch between Compact, Comfortable, and Large card layouts
- **Lightbox Preview & Terminal Mockup**: Inspect stickers over Checkerboard, Dark, Light, or a **Fastfetch Terminal Mockup** background with pixel dimensions and keyboard navigation (`←` `→` `Esc`)
- **Fastfetch Config Generator**: Copy a ready-to-paste `~/.config/fastfetch/config.jsonc` logo block for any sticker in one click
- **Single & Batch ZIP Downloads**: Download individual PNGs, copy images directly to your clipboard, or multi-select stickers to download as a `.zip` bundle
- **Collaborator Upload (`Images/`)**: Repository collaborators can connect a GitHub Personal Access Token in **GitHub Sync** to upload or delete stickers directly in `Images/` from the browser

## Use the stickers

The `Images/` directory holds all 54 original PNG stickers. Clone the repository and point Fastfetch to `Images/`:

```sh
git clone https://github.com/Mohit-Bhole/fastfetch-stickers.git ~/.config/fastfetch/stickers
```

Then reference any sticker in `~/.config/fastfetch/config.jsonc`:

```jsonc
{
  "logo": {
    "type": "kitty-direct",
    "source": "~/.config/fastfetch/stickers/Images/001.png",
    "width": 28,
    "height": 14
  }
}
```

## Adding stickers

> [!IMPORTANT]
> **Collaborator access is required** to add or remove stickers in `Images/`.

### Option 1: Directly from the Web Gallery (Collaborators)
1. Click **GitHub Sync** in the top bar.
2. Enter a fine-grained GitHub Personal Access Token with **Contents: Read and write** permission for `Mohit-Bhole/fastfetch-stickers` (stored only in your browser's `localStorage`).
3. Click the **Add Sticker** button, drop your image(s), optionally resize/convert to PNG (`max 1024px`), and upload directly to `Images/`.

### Option 2: Via Git (Collaborators)
1. Place your image in `Images/` (PNG, WebP, JPG, GIF, or SVG).
2. Commit and push to `main`.

A GitHub Actions workflow (`.github/workflows/update-manifest.yml`) automatically runs `scripts/generate_manifest.py` to rebuild `stickers.json` whenever `Images/` changes on `main`.

## Run the gallery locally

No build step or Node.js dependencies required—just serve the root directory with any static HTTP server:

```sh
git clone https://github.com/Mohit-Bhole/fastfetch-stickers.git
cd fastfetch-stickers
python3 -m http.server 8080
```

Then open `http://localhost:8080` in your browser. If you added files to `Images/` locally, regenerate the manifest with:

```sh
python3 scripts/generate_manifest.py
```

## Project structure

```text
fastfetch-stickers/
├── .github/workflows/
│   └── update-manifest.yml   auto-regenerates stickers.json on push
├── scripts/
│   └── generate_manifest.py  scans Images/ and builds stickers.json
├── Images/                   sticker PNGs + active.png symlink
├── index.html                Material 3 gallery markup & dialogs
├── styles.css                Material 3 tokens, themes & responsive grid
├── app.js                    gallery logic, ZIP builder & GitHub API sync
├── stickers.json             generated sticker manifest
└── README.md
```

## Tech stack

| Technology | Purpose |
| --- | --- |
| HTML5 / CSS3 | Material 3 tonal surfaces, dynamic color seeds & responsive grid |
| Vanilla JavaScript | Search, filters, lightbox, client-side ZIP builder & GitHub REST API sync |
| Python 3 | Manifest generator (`scripts/generate_manifest.py`) |
| GitHub Actions | Automated `stickers.json` updates on `Images/` changes |
| GitHub Pages | Static hosting |

## License and credits

All stickers in `Images/` are collected from various artists and sources for personal terminal customization. All artwork remains the property of its respective creators, and this repository does not claim ownership of any image. If you are a rights holder and want an image credited or removed, please [open an issue](https://github.com/Mohit-Bhole/fastfetch-stickers/issues).
