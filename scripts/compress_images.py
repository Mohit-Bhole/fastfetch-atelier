#!/usr/bin/env python3
"""Build runtime-optimized 768px PNG stickers into dist/ without modifying originals."""

from __future__ import annotations

import argparse
from concurrent.futures import ProcessPoolExecutor, as_completed
import io
import json
import math
import os
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

from PIL import Image, ImageChops, ImageStat

DEFAULT_ROOT = Path(__file__).resolve().parent.parent
ALLOWED_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".gif"}
DEFAULT_MAX_DIM = 768
DEFAULT_MIN_PSNR = 34.0
DEFAULT_OUT_DIR = "dist/stickers-runtime-768"


def compute_psnr(ref: Image.Image, cand: Image.Image) -> float:
    """Compute honest PSNR (dB) between two same-resolution images converted to RGBA."""
    ref_rgba = ref.convert("RGBA")
    cand_rgba = cand.convert("RGBA")
    if ref_rgba.size != cand_rgba.size:
        raise ValueError(f"Size mismatch for PSNR: {ref_rgba.size} vs {cand_rgba.size}")
    diff = ImageChops.difference(ref_rgba, cand_rgba)
    rms = ImageStat.Stat(diff).rms
    mean_rms = sum(rms) / len(rms)
    if mean_rms == 0:
        return float("inf")
    return 20.0 * math.log10(255.0 / mean_rms)


def prepare_reference(src: Path, max_dim: int) -> tuple[Image.Image, str, tuple[int, int], bool]:
    """Decode real format from bytes, preserve alpha, resize (never upscale) using Lanczos."""
    with Image.open(src) as im:
        real_fmt = (im.format or "UNKNOWN").upper()
        orig_dims = im.size
        has_alpha = im.mode in ("RGBA", "LA") or (
            im.mode == "P" and "transparency" in im.info
        )
        converted = im.convert("RGBA" if has_alpha else "RGB")
        w, h = converted.size
        if max(w, h) > max_dim:
            scale = max_dim / max(w, h)
            new_size = (max(1, round(w * scale)), max(1, round(h * scale)))
            converted = converted.resize(new_size, Image.Resampling.LANCZOS)
        return converted, real_fmt, orig_dims, has_alpha


def encode_lossless_png(img: Image.Image) -> bytes:
    buf = io.BytesIO()
    img.save(buf, format="PNG", optimize=True)
    return buf.getvalue()


def encode_quantized_png(img: Image.Image, use_pngquant: bool) -> bytes:
    if use_pngquant:
        lossless_bytes = encode_lossless_png(img)
        with tempfile.TemporaryDirectory() as tmp:
            p_in = Path(tmp) / "in.png"
            p_out = Path(tmp) / "out.png"
            p_in.write_bytes(lossless_bytes)
            res = subprocess.run(
                ["pngquant", "--quality=82-95", "--speed", "1", "--output", str(p_out), str(p_in)],
                capture_output=True,
            )
            if res.returncode == 0 and p_out.is_file():
                return p_out.read_bytes()
    # Pillow FASTOCTREE fallback (supports RGBA alpha natively)
    q = img.quantize(colors=256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.FLOYDSTEINBERG)
    buf = io.BytesIO()
    q.save(buf, format="PNG", optimize=True)
    return buf.getvalue()


def atomic_write_bytes(dest: Path, data: bytes) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{dest.name}.", suffix=".png", dir=str(dest.parent))
    tmp_path = Path(tmp_name)
    try:
        with os.fdopen(fd, "wb") as fh:
            fh.write(data)
        os.replace(tmp_path, dest)
    except Exception:
        tmp_path.unlink(missing_ok=True)
        raise


def process_one(task: tuple[Path, Path, int, float, bool]) -> dict:
    src, dst, max_dim, min_psnr, use_pngquant = task
    orig_bytes = src.stat().st_size
    ref_img, real_fmt, orig_dims, has_alpha = prepare_reference(src, max_dim)

    lossless_bytes = encode_lossless_png(ref_img)
    quant_bytes = encode_quantized_png(ref_img, use_pngquant)

    with Image.open(io.BytesIO(quant_bytes)) as q_im:
        q_psnr = compute_psnr(ref_img, q_im)

    if len(quant_bytes) < len(lossless_bytes) and q_psnr >= min_psnr:
        chosen_bytes = quant_bytes
        method = "quantized-pngquant" if use_pngquant else "quantized-fastoctree"
        chosen_psnr = round(q_psnr, 2) if math.isfinite(q_psnr) else None
    else:
        chosen_bytes = lossless_bytes
        method = "lossless-png"
        chosen_psnr = None  # exact match to same-resolution reference

    atomic_write_bytes(dst, chosen_bytes)
    out_w, out_h = ref_img.size
    return {
        "name": src.name,
        "path": f"images/{src.name}",
        "origSize": orig_bytes,
        "size": len(chosen_bytes),
        "origWidth": orig_dims[0],
        "origHeight": orig_dims[1],
        "width": out_w,
        "height": out_h,
        "origFormat": real_fmt,
        "actualFormat": "PNG",
        "hasAlpha": has_alpha,
        "method": method,
        "quantPsnr": round(q_psnr, 2) if math.isfinite(q_psnr) else None,
        "psnr": chosen_psnr,
        "active": False,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Build runtime 768px PNG sticker pack without modifying originals.")
    parser.add_argument("--root", type=Path, default=DEFAULT_ROOT, help="Repository root")
    parser.add_argument("--src-dir", default="images", help="Original stickers directory (read-only)")
    parser.add_argument("--out-dir", default=DEFAULT_OUT_DIR, help="Output package root directory")
    parser.add_argument("--max-dimension", "--max-dim", dest="max_dim", type=int, default=DEFAULT_MAX_DIM, help="Max width/height in px")
    parser.add_argument("--min-psnr", type=float, default=DEFAULT_MIN_PSNR, help="Minimum PSNR (dB) for quantized PNG")
    parser.add_argument("--jobs", type=int, default=max(1, min(os.cpu_count() or 4, 8)), help="Parallel workers")
    parser.add_argument("--force", action="store_true", help="Regenerate even if up to date")
    parser.add_argument("--dry-run", action="store_true", help="Report planned work without writing files")
    parser.add_argument("--quiet", action="store_true", help="Suppress per-file log lines")
    args = parser.parse_args()

    root = args.root.resolve()
    src_dir = root / args.src_dir
    out_root = Path(args.out_dir) if Path(args.out_dir).is_absolute() else (root / args.out_dir)
    out_img_dir = out_root / "images"

    if not src_dir.is_dir():
        raise SystemExit(f"Error: Source directory not found: {src_dir}")
    if out_img_dir.resolve() == src_dir.resolve():
        raise SystemExit("Error: Output directory must not match source images/ directory (originals are protected)")

    use_pngquant = shutil.which("pngquant") is not None
    sources = sorted(
        (p for p in src_dir.iterdir() if p.is_file() and not p.is_symlink() and p.suffix.lower() in ALLOWED_EXTS),
        key=lambda p: (p.name.lower(), p.name),
    )

    t0 = time.monotonic()
    tasks: list[tuple[Path, Path, int, float, bool]] = []
    skipped = 0

    for src in sources:
        dst = out_img_dir / src.name
        if not args.force and dst.is_file() and src.stat().st_mtime <= dst.stat().st_mtime:
            skipped += 1
            continue
        if args.dry_run:
            if not args.quiet:
                print(f"  [dry-run] {src.name} -> {dst}")
            continue
        tasks.append((src, dst, args.max_dim, args.min_psnr, use_pngquant))

    if args.dry_run:
        print(f"Dry run complete: {len(sources) - skipped} would process, {skipped} up to date ({len(sources)} total, pngquant={use_pngquant})")
        return

    results: list[dict] = []
    failures: list[tuple[str, str]] = []

    if tasks:
        if args.jobs <= 1 or len(tasks) == 1:
            for t in tasks:
                try:
                    res = process_one(t)
                    results.append(res)
                    if not args.quiet:
                        pct = (1 - res["size"] / res["origSize"]) * 100 if res["origSize"] else 0.0
                        print(f"  {res['name']}: {res['origSize']/1024:.0f}K -> {res['size']/1024:.1f}K (-{pct:.1f}%, {res['method']}, qPSNR={res['quantPsnr']})")
                except Exception as exc:
                    failures.append((t[0].name, str(exc)))
        else:
            with ProcessPoolExecutor(max_workers=args.jobs) as pool:
                futs = {pool.submit(process_one, t): t[0].name for t in tasks}
                for fut in as_completed(futs):
                    fname = futs[fut]
                    try:
                        res = fut.result()
                        results.append(res)
                        if not args.quiet:
                            pct = (1 - res["size"] / res["origSize"]) * 100 if res["origSize"] else 0.0
                            print(f"  {res['name']}: {res['origSize']/1024:.0f}K -> {res['size']/1024:.1f}K (-{pct:.1f}%, {res['method']}, qPSNR={res['quantPsnr']})")
                    except Exception as exc:
                        failures.append((fname, str(exc)))

    if failures:
        for name, err in failures:
            print(f"ERROR: {name}: {err}")
        raise SystemExit(f"Failed for {len(failures)} file(s).")

    # Merge any skipped existing entries from previous build report for deterministic manifest
    report_path = out_root / "build-report.json"
    prev_by_name: dict[str, dict] = {}
    if report_path.is_file():
        try:
            prev_by_name = {e["name"]: e for e in json.loads(report_path.read_text(encoding="utf-8")).get("files", [])}
        except Exception:
            prev_by_name = {}
    for res in results:
        prev_by_name[res["name"]] = res

    all_entries = sorted(
        (prev_by_name[src.name] for src in sources if src.name in prev_by_name),
        key=lambda e: (e["name"].lower(), e["name"]),
    )

    total_orig = sum(e["origSize"] for e in all_entries)
    total_out = sum(e["size"] for e in all_entries)
    quant_count = sum(1 for e in all_entries if e["method"].startswith("quantized"))
    lossless_count = sum(1 for e in all_entries if e["method"] == "lossless-png")
    psnrs = [e["psnr"] for e in all_entries if e["psnr"] is not None]
    elapsed = round(time.monotonic() - t0, 2)

    out_root.mkdir(parents=True, exist_ok=True)
    # Runtime stickers manifest (only files present in runtime package)
    runtime_manifest = {
        "directory": "images",
        "maxDimension": args.max_dim,
        "count": len(all_entries),
        "stickers": [
            {
                "name": e["name"],
                "path": e["path"],
                "size": e["size"],
                "width": e["width"],
                "height": e["height"],
                "actualFormat": "PNG",
                "active": False,
            }
            for e in all_entries
        ],
    }
    (out_root / "stickers.json").write_text(json.dumps(runtime_manifest, indent=2) + "\n", encoding="utf-8")

    summary = {
        "maxDimension": args.max_dim,
        "minPsnr": args.min_psnr,
        "pngquantUsed": use_pngquant,
        "count": len(all_entries),
        "quantizedCount": quant_count,
        "losslessFallbackCount": lossless_count,
        "totalOrigBytes": total_orig,
        "totalOutBytes": total_out,
        "elapsedSeconds": elapsed,
        "files": all_entries,
    }
    report_path.write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")

    pct = (1 - total_out / total_orig) * 100 if total_orig else 0.0
    psnr_info = f"{min(psnrs):.2f}..{max(psnrs):.2f} dB" if psnrs else "lossless only"
    print(
        f"Done in {elapsed:.1f}s: {len(results)} processed, {skipped} skipped | "
        f"{total_orig / (1024**2):.2f} MiB -> {total_out / (1024**2):.2f} MiB (-{pct:.1f}%) | "
        f"quantized={quant_count}, lossless={lossless_count} | quantized PSNR={psnr_info}"
    )


if __name__ == "__main__":
    main()
