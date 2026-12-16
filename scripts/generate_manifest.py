#!/usr/bin/env python3
"""Generate stickers.json manifest from the Images/ directory."""

import json
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
IMAGES_DIR = ROOT / "Images"
OUTPUT_FILE = ROOT / "stickers.json"
ALLOWED_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".svg"}


def main() -> None:
    active_target = None
    active_path = IMAGES_DIR / "active.png"
    if active_path.is_symlink():
        active_target = os.readlink(active_path)

    stickers = []
    if IMAGES_DIR.is_dir():
        for entry in sorted(IMAGES_DIR.iterdir(), key=lambda p: p.name.lower()):
            if not entry.is_file() or entry.is_symlink():
                continue
            if entry.suffix.lower() not in ALLOWED_EXTS:
                continue
            stickers.append(
                {
                    "name": entry.name,
                    "path": f"Images/{entry.name}",
                    "size": entry.stat().st_size,
                    "active": entry.name == active_target,
                }
            )

    manifest = {
        "directory": "Images",
        "active": active_target,
        "count": len(stickers),
        "stickers": stickers,
    }
    OUTPUT_FILE.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"Generated {OUTPUT_FILE} with {len(stickers)} stickers (active={active_target})")


if __name__ == "__main__":
    main()
