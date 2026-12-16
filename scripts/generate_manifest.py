#!/usr/bin/env python3
"""Generate stickers.json manifest dynamically from the sticker directory."""

import argparse
import json
import os
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUTPUT_FILE = ROOT / "stickers.json"
README_FILE = ROOT / "README.md"
ALLOWED_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".svg"}


def detect_images_dir(explicit: str | None) -> Path:
    if explicit:
        return ROOT / explicit
    for candidate in ("images", "Images", "stickers"):
        p = ROOT / candidate
        if p.is_dir():
            return p
    return ROOT / "images"


def detect_repo_and_branch() -> tuple[str, str]:
    env_repo = os.environ.get("GITHUB_REPOSITORY", "")
    env_branch = os.environ.get("GITHUB_REF_NAME", "")
    if env_repo:
        return env_repo, env_branch or "main"

    repo = ""
    branch = "main"
    try:
        for remote in ("public", "origin"):
            res = subprocess.run(
                ["git", "-C", str(ROOT), "remote", "get-url", remote],
                capture_output=True,
                text=True,
            )
            if res.returncode == 0 and res.stdout.strip():
                m = re.search(r"github\.com[:/]([^/]+/[^/.]+?)(?:\.git)?$", res.stdout.strip())
                if m:
                    repo = m.group(1)
                    break
        b_res = subprocess.run(
            ["git", "-C", str(ROOT), "rev-parse", "--abbrev-ref", "HEAD"],
            capture_output=True,
            text=True,
        )
        if b_res.returncode == 0 and b_res.stdout.strip():
            branch = b_res.stdout.strip()
    except OSError:
        pass
    return repo, branch


def build_readme_preview_table(stickers: list[dict], cols: int = 5, rows: int = 5) -> str:
    subset = stickers[: cols * rows]
    pct = 100 // cols
    lines = ['<div align="center">', "<table>"]
    for r in range(0, len(subset), cols):
        chunk = subset[r : r + cols]
        lines.append("  <tr>")
        for s in chunk:
            alt = Path(s["name"]).stem
            lines.append(
                f'    <td width="{pct}%" align="center"><img src="{s["path"]}" alt="{alt}" height="130"></td>'
            )
        lines.append("  </tr>")
    lines.extend(["</table>", "</div>"])
    return "\n".join(lines)


def update_readme_preview(stickers: list[dict]) -> None:
    if not README_FILE.is_file():
        return
    text = README_FILE.read_text(encoding="utf-8")
    table_html = build_readme_preview_table(stickers, cols=5, rows=5)
    updated = re.sub(
        r"(## Preview\s*\n\s*)<div align=\"center\">\s*<table>.*?</table>\s*</div>",
        rf"\1{table_html}",
        text,
        flags=re.DOTALL,
    )
    if updated != text:
        README_FILE.write_text(updated, encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dir", help="Sticker directory name relative to repo root")
    parser.add_argument("--update-readme", action="store_true", help="Sync 5x5 preview table in README.md")
    args = parser.parse_args()

    images_dir = detect_images_dir(args.dir)
    dir_name = images_dir.name
    repo, branch = detect_repo_and_branch()

    active_target = None
    active_path = images_dir / "active.png"
    if active_path.is_symlink():
        active_target = os.readlink(active_path)

    stickers = []
    if images_dir.is_dir():
        for entry in sorted(images_dir.iterdir(), key=lambda p: p.name.lower()):
            if not entry.is_file() or entry.is_symlink():
                continue
            if entry.suffix.lower() not in ALLOWED_EXTS:
                continue
            stickers.append(
                {
                    "name": entry.name,
                    "path": f"{dir_name}/{entry.name}",
                    "size": entry.stat().st_size,
                    "active": entry.name == active_target,
                }
            )

    manifest = {
        "repo": repo,
        "branch": branch,
        "directory": dir_name,
        "active": active_target,
        "count": len(stickers),
        "stickers": stickers,
    }
    OUTPUT_FILE.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    if args.update_readme:
        update_readme_preview(stickers)
    print(f"Generated {OUTPUT_FILE} with {len(stickers)} stickers (dir={dir_name}, repo={repo})")


if __name__ == "__main__":
    main()
