#!/usr/bin/env python3
"""Capture actual sanitized FastFetch terminal screenshots inside Kitty on Hyprland."""

from __future__ import annotations

import argparse
import json
import os
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

from PIL import Image, ImageStat

SCRIPT_DIR = Path(__file__).resolve().parent
DEFAULT_ROOT = SCRIPT_DIR.parent
sys.path.insert(0, str(SCRIPT_DIR))
from generate_manifest import parse_jsonc  # noqa: E402

SHOT_W = 1280
SHOT_H = 720
OUT_DIR_REL = Path("assets/screenshots/configs")

KITTY_CONF = """
font_family JetBrainsMono Nerd Font Mono
bold_font auto
italic_font auto
bold_italic_font auto
font_size 15.0
window_padding_width 40
remember_window_size no
confirm_os_window_close 0
cursor_blink_interval 0
enable_audio_bell no
hide_window_decorations yes
background_opacity 1.0

foreground #e2e8f0
background #11131a
selection_foreground #11131a
selection_background #cfbcff
cursor #11131a

color0  #1e222a
color8  #5c6370
color1  #f7768e
color9  #ff7b86
color2  #9ece6a
color10 #b5e890
color3  #e0af68
color11 #ffd68a
color4  #7aa2f7
color12 #8cb4ff
color5  #bb9af7
color13 #d6b8ff
color6  #7dcfff
color14 #8be9fd
color7  #c0caf5
color15 #ffffff
""".strip() + "\n"

# Consistent demo substitutions (never modifies original .jsonc files)
DEMO_REPLACEMENTS = {
    "host": "Demo Workstation (demo)",
    "localip": "192.0.2.42/24 (demo)",
    "terminal": "kitty 0.51.1",
    "disk": "48.2 GiB / 256.0 GiB (demo)",
    "command": "42 days (demo)",
}


def sanitize_config(data: dict) -> dict:
    out = dict(data)
    new_modules = []
    for mod in data.get("modules", []):
        if isinstance(mod, str):
            if mod in DEMO_REPLACEMENTS:
                new_modules.append({"type": "custom", "format": DEMO_REPLACEMENTS[mod]})
            else:
                new_modules.append(mod)
            continue

        if not isinstance(mod, dict):
            new_modules.append(mod)
            continue

        mtype = mod.get("type")
        if mtype == "title":
            fmt = mod.get("format", "{6}{7}{8}")
            demo_fmt = (
                fmt.replace("{6}{7}{8}", "demo@fastfetch")
                .replace("{user-name}", "demo")
                .replace("{host-name}", "fastfetch")
            )
            if "demo@fastfetch" not in demo_fmt:
                demo_fmt = "demo@fastfetch"
            new_modules.append({"type": "custom", "format": f"\x1b[1;36m{demo_fmt}\x1b[0m"})
        elif mtype in DEMO_REPLACEMENTS:
            entry: dict = {"type": "custom", "format": DEMO_REPLACEMENTS[mtype]}
            if "key" in mod:
                entry["key"] = mod["key"]
            if "keyColor" in mod:
                entry["keyColor"] = mod["keyColor"]
            new_modules.append(entry)
        else:
            new_modules.append(mod)

    out["modules"] = new_modules
    return out


def choose_logo_args(root: Path, cfg_name: str) -> list[str]:
    ascii_logo = root / "assets/ascii/logos/arch.txt"
    sticker_logo = root / "images/001.png"
    if cfg_name == "ascii" and ascii_logo.is_file():
        return ["--logo-type", "file", "--logo", str(ascii_logo)]
    if cfg_name in ("startup", "cyberpunk", "detailed", "minimal") and sticker_logo.is_file():
        height = "15" if cfg_name == "detailed" else ("12" if cfg_name == "minimal" else "17")
        width = "28" if cfg_name == "detailed" else ("22" if cfg_name == "minimal" else "32")
        return [
            "--logo-type", "kitty-direct",
            "--logo", str(sticker_logo),
            "--logo-height", height,
            "--logo-width", width,
            "--logo-preserve-aspect-ratio",
            "--logo-padding-left", "1",
            "--logo-padding-right", "3",
            "--key-padding-left", "2",
        ]
    return []


def validate_png(path: Path) -> tuple[bool, str]:
    if not path.is_file() or path.stat().st_size == 0:
        return False, "missing or empty"
    try:
        with Image.open(path) as im:
            im.verify()
        with Image.open(path) as im:
            w, h = im.size
            if w < 200 or h < 100:
                return False, f"unexpectedly small ({w}x{h})"
            stddev = ImageStat.Stat(im.convert("RGB")).stddev
            if max(stddev) < 2.0:
                return False, f"image appears blank (stddev={stddev})"
            return True, f"{w}x{h} {im.mode} ({path.stat().st_size / 1024:.1f} KiB)"
    except Exception as exc:
        return False, str(exc)


def find_hypr_window(app_class: str, timeout: float = 8.0) -> dict | None:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        res = subprocess.run(["hyprctl", "clients", "-j"], capture_output=True, text=True)
        if res.returncode == 0 and res.stdout.strip():
            try:
                clients = json.loads(res.stdout)
                for c in clients:
                    if c.get("class") == app_class:
                        return c
            except json.JSONDecodeError:
                pass
        time.sleep(0.15)
    return None


def frame_to_16_9(png_path: Path, bg_rgb: tuple[int, int, int] = (17, 19, 26)) -> None:
    """Tightly frame real captured Kitty output on a consistent 1280x720 (16:9) terminal canvas."""
    from PIL import ImageChops

    with Image.open(png_path).convert("RGB") as im:
        bg = Image.new("RGB", im.size, bg_rgb)
        diff = ImageChops.difference(im, bg)
        # Ignore faint antialiasing noise <= 4
        bbox = diff.point(lambda x: 255 if x > 4 else 0).getbbox()
        if not bbox:
            return
        pad = 48
        x0 = max(0, bbox[0] - pad)
        y0 = max(0, bbox[1] - pad)
        x1 = min(im.width, bbox[2] + pad)
        y1 = min(im.height, bbox[3] + pad)
        cropped = im.crop((x0, y0, x1, y1))

        # Scale down only if content exceeds 1280x720 (preserve aspect ratio)
        cw, ch = cropped.size
        max_w, max_h = SHOT_W - 64, SHOT_H - 48
        if cw > max_w or ch > max_h:
            scale = min(max_w / cw, max_h / ch)
            cropped = cropped.resize(
                (max(1, round(cw * scale)), max(1, round(ch * scale))),
                Image.Resampling.LANCZOS,
            )
            cw, ch = cropped.size

        canvas = Image.new("RGB", (SHOT_W, SHOT_H), bg_rgb)
        canvas.paste(cropped, ((SHOT_W - cw) // 2, (SHOT_H - ch) // 2))
        canvas.save(png_path, format="PNG", optimize=True)


def capture_one(root: Path, cfg_entry: dict, out_path: Path, tmp_dir: Path) -> None:
    name = cfg_entry["name"]
    cfg_path = root / cfg_entry["path"]
    parsed = parse_jsonc(cfg_path.read_text(encoding="utf-8"), cfg_entry["path"])
    sanitized = sanitize_config(parsed)

    tmp_cfg = tmp_dir / f"{name}.json"
    tmp_cfg.write_text(json.dumps(sanitized, indent=2) + "\n", encoding="utf-8")

    kitty_conf_path = tmp_dir / "kitty.conf"
    if not kitty_conf_path.is_file():
        kitty_conf_path.write_text(KITTY_CONF, encoding="utf-8")

    app_class = f"ff-shot-{name}"
    logo_args = choose_logo_args(root, name)
    ff_cmd = ["fastfetch", "--config", str(tmp_cfg), *logo_args]
    runner = tmp_dir / f"run_{name}.sh"
    runner.write_text(
        "#!/usr/bin/env bash\n"
        "printf '\\033[?25l\\033[2J\\033[H'\n"
        f"{shlex.join(ff_cmd)}\n"
        "sleep 12\n",
        encoding="utf-8",
    )
    runner.chmod(0o755)

    proc = subprocess.Popen(
        [
            "kitty",
            "--start-as=fullscreen",
            "--class", app_class,
            "--title", f"FastFetch - {name}",
            "--config", str(kitty_conf_path),
            str(runner),
        ],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )

    try:
        win = find_hypr_window(app_class, timeout=8.0)
        if not win:
            raise RuntimeError(f"Kitty window '{app_class}' did not appear in Hyprland")

        time.sleep(1.5)
        win = find_hypr_window(app_class, timeout=2.0) or win
        at = win.get("at", [0, 0])
        size = win.get("size", [SHOT_W, SHOT_H])
        geom = f"{at[0]},{at[1]} {size[0]}x{size[1]}"

        out_path.parent.mkdir(parents=True, exist_ok=True)
        tmp_png = tmp_dir / f"{name}.png"
        grim_res = subprocess.run(["grim", "-g", geom, str(tmp_png)], capture_output=True, text=True)
        if grim_res.returncode != 0:
            raise RuntimeError(f"grim failed ({geom}): {grim_res.stderr.strip()}")

        frame_to_16_9(tmp_png)
        ok, msg = validate_png(tmp_png)
        if not ok:
            raise RuntimeError(f"Invalid capture for {name}: {msg}")

        shutil.move(str(tmp_png), str(out_path))
        print(f"  Captured {out_path.relative_to(root).as_posix()} ({msg}, raw_geom={geom})")
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=3)
        except subprocess.TimeoutExpired:
            proc.kill()
        time.sleep(0.25)


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate actual Kitty screenshots for FastFetch configs.")
    parser.add_argument("--root", type=Path, default=DEFAULT_ROOT, help="Repository root")
    parser.add_argument("--only", help="Capture only the named config (e.g. minimal)")
    parser.add_argument("--force", action="store_true", help="Regenerate even if valid screenshot exists")
    parser.add_argument("--dry-run", action="store_true", help="Show planned captures without launching Kitty")
    args = parser.parse_args()

    root = args.root.resolve()
    manifest_path = root / "configs.json"
    if not manifest_path.is_file():
        raise SystemExit(f"Error: Missing {manifest_path} (run scripts/generate_manifest.py first)")

    configs = json.loads(manifest_path.read_text(encoding="utf-8")).get("configs", [])
    if args.only:
        configs = [c for c in configs if c.get("name") == args.only]
        if not configs:
            raise SystemExit(f"Error: Config '{args.only}' not found in configs.json")

    if not args.dry_run:
        for tool in ("fastfetch", "kitty", "hyprctl", "grim"):
            if shutil.which(tool) is None:
                raise SystemExit(f"Error: Required tool '{tool}' not found in PATH")
        if not os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
            raise SystemExit("Error: HYPRLAND_INSTANCE_SIGNATURE not set (Hyprland session required)")

    out_dir = root / OUT_DIR_REL
    with tempfile.TemporaryDirectory(prefix="ff-shots-") as tmp:
        tmp_dir = Path(tmp)
        for cfg in configs:
            name = cfg["name"]
            out_path = out_dir / f"{name}.png"
            if not args.force and out_path.is_file():
                ok, msg = validate_png(out_path)
                if ok:
                    print(f"  Skip {name} (already valid: {msg})")
                    continue
            if args.dry_run:
                print(f"  [dry-run] {cfg['path']} -> {out_path.relative_to(root).as_posix()}")
                continue
            capture_one(root, cfg, out_path, tmp_dir)


if __name__ == "__main__":
    main()
