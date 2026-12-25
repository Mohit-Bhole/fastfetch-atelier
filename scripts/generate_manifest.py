#!/usr/bin/env python3
"""Generate deterministic stickers.json, ascii.json, and configs.json manifests."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import tempfile
from pathlib import Path

DEFAULT_ROOT = Path(__file__).resolve().parent.parent
ALLOWED_IMG_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".svg"}
ALLOWED_ASCII_EXTS = {".txt", ".ans", ".ansi", ".asc"}
ANSI_ESCAPE_RE = re.compile(r"\x1b(?:\[[0-9;?]*[ -/]*[@-~]|\][^\x07\x1b]*(?:\x07|\x1b\\)|[@-Z\\-_])")


def strip_jsonc_comments_and_trailing_commas(text: str, source_name: str = "<jsonc>") -> str:
    """Lex JSONC to strict JSON while preserving line numbers for accurate error reporting."""
    out: list[str] = []
    n = len(text)
    i = 0
    line = 1
    col = 1
    in_string = False
    escaped = False

    def advance(ch: str) -> None:
        nonlocal line, col
        if ch == "\n":
            line += 1
            col = 1
        else:
            col += 1

    while i < n:
        ch = text[i]
        if in_string:
            out.append(ch)
            if escaped:
                escaped = False
            elif ch == "\\":
                escaped = True
            elif ch == '"':
                in_string = False
            advance(ch)
            i += 1
            continue

        if ch == '"':
            in_string = True
            out.append(ch)
            advance(ch)
            i += 1
            continue

        # Single-line comment
        if ch == "/" and i + 1 < n and text[i + 1] == "/":
            i += 2
            col += 2
            while i < n and text[i] != "\n":
                advance(text[i])
                i += 1
            continue

        # Block comment
        if ch == "/" and i + 1 < n and text[i + 1] == "*":
            start_line, start_col = line, col
            i += 2
            col += 2
            closed = False
            while i < n:
                if text[i] == "*" and i + 1 < n and text[i + 1] == "/":
                    i += 2
                    col += 2
                    closed = True
                    break
                if text[i] == "\n":
                    out.append("\n")
                else:
                    out.append(" ")
                advance(text[i])
                i += 1
            if not closed:
                raise ValueError(f"{source_name}:{start_line}:{start_col}: Unterminated block comment")
            continue

        # Trailing comma before } or ] (skipping whitespace & comments)
        if ch == ",":
            j = i + 1
            is_trailing = False
            while j < n:
                nxt = text[j]
                if nxt in " \t\r\n":
                    j += 1
                elif nxt == "/" and j + 1 < n and text[j + 1] == "/":
                    j += 2
                    while j < n and text[j] != "\n":
                        j += 1
                elif nxt == "/" and j + 1 < n and text[j + 1] == "*":
                    j += 2
                    while j + 1 < n and not (text[j] == "*" and text[j + 1] == "/"):
                        j += 1
                    j += 2
                elif nxt in "}]":
                    is_trailing = True
                    break
                else:
                    break
            if is_trailing:
                advance(ch)
                i += 1
                continue

        out.append(ch)
        advance(ch)
        i += 1

    return "".join(out)


def parse_jsonc(text: str, source_name: str) -> dict:
    cleaned = strip_jsonc_comments_and_trailing_commas(text, source_name)
    try:
        data = json.loads(cleaned)
    except json.JSONDecodeError as exc:
        raise ValueError(f"{source_name}:{exc.lineno}:{exc.colno}: Invalid JSONC ({exc.msg})") from exc
    if not isinstance(data, dict):
        raise ValueError(f"{source_name}:1:1: Root JSONC value must be an object")
    return data


def detect_images_dir(root: Path, explicit: str | None) -> Path:
    if explicit:
        return root / explicit
    for candidate in ("images", "Images", "stickers"):
        p = root / candidate
        if p.is_dir():
            return p
    return root / "images"


def detect_repo_and_branch(root: Path) -> tuple[str, str]:
    env_repo = os.environ.get("GITHUB_REPOSITORY", "")
    env_branch = os.environ.get("GITHUB_REF_NAME", "")
    env_base_ref = os.environ.get("GITHUB_BASE_REF", "")
    if env_repo:
        if env_base_ref:
            branch = env_base_ref
        elif env_branch and not env_branch.endswith("/merge"):
            branch = env_branch
        else:
            branch = "main"
        return env_repo, branch

    repo = ""
    branch = "main"
    try:
        for remote in ("public", "origin"):
            res = subprocess.run(
                ["git", "-C", str(root), "remote", "get-url", remote],
                capture_output=True,
                text=True,
            )
            if res.returncode == 0 and res.stdout.strip():
                m = re.search(r"github\.com[:/]([^/]+/[^/.]+?)(?:\.git)?$", res.stdout.strip())
                if m:
                    repo = m.group(1)
                    break
        default_branch = ""
        for remote in ("public", "origin"):
            sym = subprocess.run(
                ["git", "-C", str(root), "symbolic-ref", "--short", f"refs/remotes/{remote}/HEAD"],
                capture_output=True,
                text=True,
            )
            if sym.returncode == 0 and sym.stdout.strip():
                ref = sym.stdout.strip()
                default_branch = ref.split("/", 1)[1] if "/" in ref else ref
                break
        if default_branch:
            branch = default_branch
        else:
            b_res = subprocess.run(
                ["git", "-C", str(root), "rev-parse", "--abbrev-ref", "HEAD"],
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


def update_readme_preview(root: Path, stickers: list[dict]) -> None:
    readme_file = root / "README.md"
    if not readme_file.is_file():
        return
    text = readme_file.read_text(encoding="utf-8")
    table_html = build_readme_preview_table(stickers, cols=5, rows=5)
    updated = re.sub(
        r"(## Preview\s*\n\s*)<div align=\"center\">\s*<table>.*?</table>\s*</div>",
        rf"\1{table_html}",
        text,
        flags=re.DOTALL,
    )
    if updated != text:
        atomic_write_text(readme_file, updated)


def probe_image_info(path: Path) -> tuple[int, int, str] | None:
    """Detect real image dimensions and format from file bytes (Pillow optional)."""
    try:
        from PIL import Image

        with Image.open(path) as im:
            return im.width, im.height, (im.format or "UNKNOWN").upper()
    except ImportError:
        pass
    except Exception:
        return None

    import struct

    try:
        with path.open("rb") as fh:
            hdr = fh.read(32)
        if hdr.startswith(b"\x89PNG\r\n\x1a\n") and len(hdr) >= 24 and hdr[12:16] == b"IHDR":
            w, h = struct.unpack(">II", hdr[16:24])
            return w, h, "PNG"
        if hdr.startswith(b"RIFF") and hdr[8:12] == b"WEBP":
            chunk = hdr[12:16]
            if chunk == b"VP8X" and len(hdr) >= 30:
                w = 1 + int.from_bytes(hdr[24:27], "little")
                h = 1 + int.from_bytes(hdr[27:30], "little")
                return w, h, "WEBP"
            if chunk == b"VP8 " and len(hdr) >= 30:
                w = int.from_bytes(hdr[26:28], "little") & 0x3FFF
                h = int.from_bytes(hdr[28:30], "little") & 0x3FFF
                return w, h, "WEBP"
            if chunk == b"VP8L" and len(hdr) >= 25:
                bits = int.from_bytes(hdr[21:25], "little")
                w = (bits & 0x3FFF) + 1
                h = ((bits >> 14) & 0x3FFF) + 1
                return w, h, "WEBP"
    except OSError:
        pass
    return None


def scan_stickers(root: Path, images_dir: Path) -> tuple[list[dict], str | None]:
    dir_name = images_dir.name
    thumb_dir = root / "assets" / "thumbnails" / "stickers"
    active_target = None
    active_path = images_dir / "active.png"
    if active_path.is_symlink():
        active_target = os.readlink(active_path)

    stickers: list[dict] = []
    if images_dir.is_dir():
        for entry in sorted(images_dir.iterdir(), key=lambda p: (p.name.lower(), p.name)):
            if not entry.is_file() or entry.is_symlink():
                continue
            if entry.suffix.lower() not in ALLOWED_IMG_EXTS:
                continue
            item: dict = {
                "name": entry.name,
                "path": f"{dir_name}/{entry.name}",
            }
            thumb_candidate = thumb_dir / f"{entry.stem}.webp"
            if thumb_candidate.is_file():
                item["thumbnail"] = thumb_candidate.relative_to(root).as_posix()
            item["size"] = entry.stat().st_size
            info = probe_image_info(entry)
            if info:
                w, h, real_fmt = info
                item["width"] = w
                item["height"] = h
                item["actualFormat"] = real_fmt
            item["active"] = entry.name == active_target
            stickers.append(item)
    return stickers, active_target


def compute_size_tier(width: int, height: int) -> str:
    if width <= 35 and height <= 18:
        return "small"
    if width <= 55 and height <= 28:
        return "medium"
    return "wide"


def scan_ascii(root: Path) -> list[dict]:
    ascii_dir = root / "assets" / "ascii"
    if not ascii_dir.is_dir():
        return []

    curated_meta: dict[str, dict] = {}
    meta_file = ascii_dir / "metadata.json"
    if meta_file.is_file():
        loaded_meta = json.loads(meta_file.read_text(encoding="utf-8"))
        if isinstance(loaded_meta, dict):
            curated_meta = loaded_meta

    items: list[dict] = []
    seen_paths: set[str] = set()
    seen_hashes: dict[str, str] = {}

    for p in sorted(ascii_dir.rglob("*"), key=lambda x: (x.as_posix().lower(), x.as_posix())):
        if not p.is_file() or p.is_symlink():
            continue
        ext = p.suffix.lower()
        if ext not in ALLOWED_ASCII_EXTS:
            continue
        if p.parent.name == "licenses":
            continue

        rel = p.relative_to(root).as_posix()
        if rel in seen_paths:
            raise ValueError(f"Duplicate ASCII path detected: {rel}")
        seen_paths.add(rel)

        try:
            raw = p.read_bytes().decode("utf-8")
        except UnicodeDecodeError as exc:
            raise ValueError(f"{rel}: Invalid UTF-8 encoding ({exc})") from exc

        norm_for_hash = raw.replace("\r\n", "\n").replace("\r", "\n")
        content_hash = hashlib.sha256(norm_for_hash.encode("utf-8")).hexdigest()
        if content_hash in seen_hashes:
            raise ValueError(f"Duplicate ASCII content: {rel} matches {seen_hashes[content_hash]}")
        seen_hashes[content_hash] = rel

        has_ansi = bool(ANSI_ESCAPE_RE.search(raw))
        lines = raw.splitlines()
        visible_lines = [ANSI_ESCAPE_RE.sub("", line) for line in lines]
        height = len(visible_lines)
        width = max((len(line) for line in visible_lines), default=0)

        rel_sub = p.relative_to(ascii_dir)
        category = rel_sub.parts[0] if len(rel_sub.parts) > 1 else "general"

        entry: dict = {
            "name": p.name,
            "category": category,
            "format": ext.lstrip("."),
            "path": rel,
            "size": p.stat().st_size,
            "width": width,
            "height": height,
            "cols": width,
            "lines": height,
            "sizeTier": compute_size_tier(width, height),
            "ansi": has_ansi,
        }

        extra = curated_meta.get(rel)
        if isinstance(extra, dict):
            for key in (
                "artist",
                "source",
                "license",
                "licenseFile",
                "encoding",
                "originalEncoding",
                "originalPath",
                "sauce",
            ):
                if key in extra and extra[key] is not None:
                    entry[key] = extra[key]

        items.append(entry)
    return items


def format_display_name(stem: str) -> str:
    if stem == "config":
        return "Default"
    if stem == "ascii":
        return "ASCII"
    return stem.replace("-", " ").replace("_", " ").title()


def scan_configs(root: Path) -> list[dict]:
    candidates: list[Path] = []
    for root_cfg in ("config.jsonc", "startup.jsonc"):
        p = root / root_cfg
        if p.is_file():
            candidates.append(p)
    configs_dir = root / "configs"
    if configs_dir.is_dir():
        candidates.extend(configs_dir.glob("*.jsonc"))

    items: list[dict] = []
    seen_paths: set[str] = set()
    screenshots_dir = root / "assets" / "screenshots" / "configs"

    for p in sorted(candidates, key=lambda x: (x.relative_to(root).as_posix().lower(), x.as_posix())):
        rel = p.relative_to(root).as_posix()
        if rel in seen_paths:
            continue
        seen_paths.add(rel)

        parsed = parse_jsonc(p.read_text(encoding="utf-8"), rel)
        modules = parsed.get("modules")
        if not isinstance(modules, list):
            raise ValueError(f"{rel}: Missing or non-array 'modules' field")

        stem = p.stem
        screenshot_rel: str | None = None
        screenshot_candidate = screenshots_dir / f"{stem}.png"
        if screenshot_candidate.is_file():
            screenshot_rel = screenshot_candidate.relative_to(root).as_posix()

        entry: dict = {
            "name": stem,
            "displayName": format_display_name(stem),
            "filename": p.name,
            "path": rel,
            "size": p.stat().st_size,
            "modules": len(modules),
            "screenshot": screenshot_rel,
        }
        if isinstance(parsed.get("description"), str) and parsed["description"].strip():
            entry["description"] = parsed["description"].strip()
        items.append(entry)
    return items


def build_manifests(root: Path, dir_override: str | None) -> dict[str, dict]:
    images_dir = detect_images_dir(root, dir_override)
    repo, branch = detect_repo_and_branch(root)
    stickers, active_target = scan_stickers(root, images_dir)
    ascii_items = scan_ascii(root)
    config_items = scan_configs(root)

    return {
        "stickers.json": {
            "repo": repo,
            "branch": branch,
            "directory": images_dir.name,
            "active": active_target,
            "count": len(stickers),
            "stickers": stickers,
        },
        "ascii.json": {
            "count": len(ascii_items),
            "ascii": ascii_items,
        },
        "configs.json": {
            "count": len(config_items),
            "configs": config_items,
        },
    }


def atomic_write_text(dest: Path, content: str) -> bool:
    if dest.is_file() and dest.read_text(encoding="utf-8") == content:
        return False
    dest.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{dest.name}.", dir=str(dest.parent))
    tmp_path = Path(tmp_name)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write(content)
        os.replace(tmp_path, dest)
    except Exception:
        tmp_path.unlink(missing_ok=True)
        raise
    return True


def check_manifests(root: Path, expected: dict[str, dict]) -> None:
    for fname, exp_data in expected.items():
        path = root / fname
        if not path.is_file():
            raise SystemExit(f"Manifest check failed: missing {fname}")
        try:
            actual_text = path.read_text(encoding="utf-8")
            actual_data = json.loads(actual_text)
        except (OSError, json.JSONDecodeError) as exc:
            raise SystemExit(f"Manifest check failed: unreadable {fname} ({exc})") from exc

        exp_text = json.dumps(exp_data, indent=2) + "\n"
        if actual_text != exp_text:
            raise SystemExit(f"Manifest check failed: {fname} is stale (run scripts/generate_manifest.py)")

        key = fname.split(".")[0]
        for entry in actual_data.get(key, []):
            rel = entry.get("path", "")
            if not rel or Path(rel).is_absolute() or not (root / rel).is_file():
                raise SystemExit(f"Manifest check failed: broken path '{rel}' in {fname}")
            shot = entry.get("screenshot")
            if shot and (Path(shot).is_absolute() or not (root / shot).is_file()):
                raise SystemExit(f"Manifest check failed: broken screenshot '{shot}' in {fname}")
            thumb = entry.get("thumbnail")
            if thumb and (Path(thumb).is_absolute() or not (root / thumb).is_file()):
                raise SystemExit(f"Manifest check failed: broken thumbnail '{thumb}' in {fname}")
        print(f"  OK: {fname} ({len(actual_data.get(key, []))} entries)")


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate or validate FastFetch manifests.")
    parser.add_argument("--root", type=Path, default=DEFAULT_ROOT, help="Repository root directory")
    parser.add_argument("--dir", help="Sticker directory name relative to repo root")
    parser.add_argument("--update-readme", action="store_true", help="Sync 5x5 preview table in README.md")
    parser.add_argument("--check", action="store_true", help="Validate existing manifests without writing")
    args = parser.parse_args()

    root = args.root.resolve()
    try:
        expected = build_manifests(root, args.dir)
    except ValueError as exc:
        raise SystemExit(f"Error: {exc}") from exc

    if args.check:
        check_manifests(root, expected)
        return

    written = []
    for fname, data in expected.items():
        text = json.dumps(data, indent=2) + "\n"
        if atomic_write_text(root / fname, text):
            written.append(fname)

    if args.update_readme:
        update_readme_preview(root, expected["stickers.json"]["stickers"])

    print(
        f"Manifests ready ({', '.join(written) if written else 'no changes'}): "
        f"{expected['stickers.json']['count']} stickers, "
        f"{expected['ascii.json']['count']} ascii, "
        f"{expected['configs.json']['count']} configs"
    )


if __name__ == "__main__":
    main()
