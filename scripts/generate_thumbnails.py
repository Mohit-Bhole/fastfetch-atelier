#!/usr/bin/env python3
"""Generate WebP thumbnails for FastFetch stickers without modifying originals."""

from __future__ import annotations

import argparse
from concurrent.futures import ProcessPoolExecutor, as_completed
import os
import tempfile
from pathlib import Path

from PIL import Image

DEFAULT_ROOT = Path(__file__).resolve().parent.parent
ALLOWED_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".gif"}
MAX_DIM = 512
WEBP_QUALITY = 88
WEBP_METHOD = 4


def needs_update(src: Path, dst: Path) -> bool:
    if not dst.is_file():
        return True
    return src.stat().st_mtime > dst.stat().st_mtime


def build_thumbnail_image(src: Path, max_dim: int) -> tuple[Image.Image, str, tuple[int, int]]:
    with Image.open(src) as im:
        real_fmt = im.format or "UNKNOWN"
        orig_size = im.size
        has_alpha = im.mode in ("RGBA", "LA") or (
            im.mode == "P" and "transparency" in im.info
        )
        converted = im.convert("RGBA" if has_alpha else "RGB")

        w, h = converted.size
        if max(w, h) > max_dim:
            scale = max_dim / max(w, h)
            new_size = (max(1, round(w * scale)), max(1, round(h * scale)))
            converted = converted.resize(new_size, Image.Resampling.LANCZOS)
        return converted, real_fmt, orig_size


def atomic_save_webp(img: Image.Image, dest: Path, quality: int, method: int) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{dest.name}.", suffix=".webp", dir=str(dest.parent))
    os.close(fd)
    tmp_path = Path(tmp_name)
    try:
        img.save(tmp_path, format="WEBP", quality=quality, method=method)
        os.replace(tmp_path, dest)
    except Exception:
        tmp_path.unlink(missing_ok=True)
        raise


def process_one(task: tuple[Path, Path, int, int, int]) -> tuple[str, str, tuple[int, int], tuple[int, int], int, int]:
    src, dst, max_dim, quality, method = task
    orig_bytes = src.stat().st_size
    thumb_img, real_fmt, orig_dims = build_thumbnail_image(src, max_dim)
    new_dims = thumb_img.size
    atomic_save_webp(thumb_img, dst, quality, method)
    thumb_bytes = dst.stat().st_size
    return src.name, real_fmt, orig_dims, new_dims, orig_bytes, thumb_bytes


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate WebP thumbnails for sticker images.")
    parser.add_argument("--root", type=Path, default=DEFAULT_ROOT, help="Repository root")
    parser.add_argument("--src-dir", default="images", help="Source stickers directory")
    parser.add_argument("--out-dir", default="assets/thumbnails/stickers", help="Output thumbnails directory")
    parser.add_argument("--max-dim", type=int, default=MAX_DIM, help="Max width or height in px (no upscaling)")
    parser.add_argument("--quality", type=int, default=WEBP_QUALITY, help="WebP quality (1-100)")
    parser.add_argument("--method", type=int, default=WEBP_METHOD, help="WebP compression effort (0-6)")
    parser.add_argument("--jobs", type=int, default=max(1, min(os.cpu_count() or 4, 8)), help="Parallel workers")
    parser.add_argument("--force", action="store_true", help="Regenerate even if up to date")
    parser.add_argument("--dry-run", action="store_true", help="Report actions without writing files")
    parser.add_argument("--quiet", action="store_true", help="Suppress per-file output")
    args = parser.parse_args()

    root = args.root.resolve()
    src_dir = root / args.src_dir
    out_dir = root / args.out_dir
    if not src_dir.is_dir():
        raise SystemExit(f"Error: Source directory not found: {src_dir}")

    sources = sorted(
        (p for p in src_dir.iterdir() if p.is_file() and not p.is_symlink() and p.suffix.lower() in ALLOWED_EXTS),
        key=lambda p: (p.name.lower(), p.name),
    )

    generated = 0
    skipped = 0
    total_orig = 0
    total_thumb = 0
    failures: list[tuple[str, str]] = []
    tasks: list[tuple[Path, Path, int, int, int]] = []

    for src in sources:
        dst = out_dir / f"{src.stem}.webp"
        orig_bytes = src.stat().st_size

        if not args.force and not needs_update(src, dst):
            total_orig += orig_bytes
            total_thumb += dst.stat().st_size
            skipped += 1
            continue

        if args.dry_run:
            if not args.quiet:
                print(f"  [dry-run] {src.name} -> {dst.relative_to(root).as_posix()}")
            generated += 1
            continue

        tasks.append((src, dst, args.max_dim, args.quality, args.method))

    if tasks:
        if args.jobs <= 1 or len(tasks) == 1:
            for t in tasks:
                try:
                    name, real_fmt, orig_dims, new_dims, orig_bytes, thumb_bytes = process_one(t)
                    total_orig += orig_bytes
                    total_thumb += thumb_bytes
                    generated += 1
                    if not args.quiet:
                        pct = (1 - thumb_bytes / orig_bytes) * 100 if orig_bytes else 0.0
                        print(
                            f"  {name} ({real_fmt} {orig_dims[0]}x{orig_dims[1]}, {orig_bytes/1024:.0f} KiB) -> "
                            f"{Path(name).stem}.webp ({new_dims[0]}x{new_dims[1]}, {thumb_bytes/1024:.1f} KiB, -{pct:.1f}%)"
                        )
                except Exception as exc:
                    failures.append((t[0].name, str(exc)))
        else:
            with ProcessPoolExecutor(max_workers=args.jobs) as pool:
                future_map = {pool.submit(process_one, t): t[0].name for t in tasks}
                for fut in as_completed(future_map):
                    fname = future_map[fut]
                    try:
                        name, real_fmt, orig_dims, new_dims, orig_bytes, thumb_bytes = fut.result()
                        total_orig += orig_bytes
                        total_thumb += thumb_bytes
                        generated += 1
                        if not args.quiet:
                            pct = (1 - thumb_bytes / orig_bytes) * 100 if orig_bytes else 0.0
                            print(
                                f"  {name} ({real_fmt} {orig_dims[0]}x{orig_dims[1]}, {orig_bytes/1024:.0f} KiB) -> "
                                f"{Path(name).stem}.webp ({new_dims[0]}x{new_dims[1]}, {thumb_bytes/1024:.1f} KiB, -{pct:.1f}%)"
                            )
                    except Exception as exc:
                        failures.append((fname, str(exc)))

    if failures:
        for name, err in failures:
            print(f"ERROR: {name}: {err}")
        raise SystemExit(f"Thumbnail generation failed for {len(failures)} file(s).")

    if args.dry_run:
        print(f"Dry run complete: {generated} would generate, {skipped} up to date ({len(sources)} total)")
    else:
        pct = (1 - total_thumb / total_orig) * 100 if total_orig else 0.0
        print(
            f"Done: {generated} generated, {skipped} skipped | "
            f"Originals: {total_orig / (1024 * 1024):.2f} MiB -> "
            f"Thumbnails: {total_thumb / (1024 * 1024):.2f} MiB (-{pct:.1f}%)"
        )


if __name__ == "__main__":
    main()
