#!/usr/bin/env bash
set -euo pipefail

# Resolve script directory using Bash built-ins (no external dirname dependency)
resolve_script_dir() {
  local src="${BASH_SOURCE[0]}"
  local dir
  if [[ "$src" == */* ]]; then
    dir="${src%/*}"
  else
    dir="."
  fi
  (cd -- "$dir" && pwd -P)
}

SCRIPT_DIR="$(resolve_script_dir)"
BASE_DIR="${FASTFETCH_DIR:-$SCRIPT_DIR}"
IMG_DIR="$BASE_DIR/images"
ASCII_DIR="$BASE_DIR/assets/ascii"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/fastfetch"

MODE="sticker"
MODE_EXPLICIT=false
PRESET=""
RANDOM_PICK=false
DRY_RUN=false

list_presets_from_fs() {
  local found=()
  local f stem
  for f in "$BASE_DIR/config.jsonc" "$BASE_DIR/startup.jsonc" "$BASE_DIR/configs/"*.jsonc; do
    [[ -f "$f" ]] || continue
    stem="${f##*/}"
    stem="${stem%.jsonc}"
    found+=("$stem")
  done
  if ((${#found[@]} > 0)); then
    local IFS=", "
    echo "${found[*]}"
  else
    echo "none found"
  fi
}

list_presets() {
  local cfg_manifest="$BASE_DIR/configs.json"
  if [[ -f "$cfg_manifest" ]] && command -v python3 >/dev/null 2>&1; then
    local out
    if out="$(python3 -c '
import json, pathlib, sys
try:
    with open(sys.argv[1], encoding="utf-8") as fh:
        d = json.load(fh)
except (OSError, json.JSONDecodeError) as exc:
    print(f"Warning: Ignoring invalid {pathlib.Path(sys.argv[1]).name}: {exc}", file=sys.stderr)
    sys.exit(1)
names = [c["name"] for c in d.get("configs", []) if isinstance(c.get("name"), str) and c["name"]]
print(", ".join(names) if names else "none found")
' "$cfg_manifest" 2>/dev/null)"; then
      echo "$out"
      return 0
    fi
  fi
  list_presets_from_fs
}

usage() {
  local presets
  presets="$(list_presets)"
  cat <<EOF
FastFetch Atelier — Make your terminal yours.

Usage: $(basename "$0") [OPTIONS]

Options:
  -m, --mode <sticker|ascii>   Asset mode (default: sticker)
  -c, --config <name|path>     Config preset ($presets) or explicit .jsonc path
  -r, --random                 Pick a random asset
  -s, --sequential             Cycle through assets sequentially (default)
  -n, --dry-run                Print the fastfetch command without executing or updating state
  -h, --help                   Show this help

Notes:
  Sticker mode uses --logo-type kitty and requires Kitty graphics protocol support
  (e.g. Kitty, Ghostty, WezTerm). On terminals without it, run:
    ./launch.sh --mode ascii
EOF
}

require_arg() {
  if [[ $# -lt 2 || -z "${2:-}" ]]; then
    echo "Error: Option '$1' requires an argument" >&2
    exit 1
  fi
}

is_safe_subpath() {
  local candidate="$1" root="$2"
  local real_root real_cand
  real_root="$(cd -- "$root" 2>/dev/null && pwd -P)" || return 1
  real_cand="$(realpath -e -- "$candidate" 2>/dev/null)" || return 1
  [[ "$real_cand" == "$real_root"/* ]]
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -m|--mode) require_arg "$@"; MODE="$2"; MODE_EXPLICIT=true; shift 2 ;;
    -c|--config) require_arg "$@"; PRESET="$2"; shift 2 ;;
    -r|--random) RANDOM_PICK=true; shift ;;
    -s|--sequential) RANDOM_PICK=false; shift ;;
    -n|--dry-run) DRY_RUN=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
done

case "$MODE" in
  sticker|ascii) ;;
  *) echo "Error: Invalid mode '$MODE' (expected 'sticker' or 'ascii')" >&2; exit 1 ;;
esac

if ! $DRY_RUN && ! command -v fastfetch >/dev/null 2>&1; then
  echo "Error: 'fastfetch' executable not found in PATH." >&2
  echo "Install fastfetch (e.g. 'sudo pacman -S fastfetch' on Arch Linux) and try again." >&2
  exit 1
fi

read_default_config_pref() {
  local pref_file="$BASE_DIR/.default-config"
  [[ -f "$pref_file" ]] || return 1
  is_safe_subpath "$pref_file" "$BASE_DIR" || return 1
  local val=""
  IFS= read -r val < "$pref_file" || true
  val="${val%$'\r'}"
  # Strip leading/trailing spaces/tabs using Bash built-ins
  val="${val#"${val%%[![:space:]]*}"}"
  val="${val%"${val##*[![:space:]]}"}"
  [[ -n "$val" ]] || return 1
  # Reject absolute paths or traversal segments in .default-config
  if [[ "$val" == /* || "$val" == *".."* || "$val" == *"/"* ]]; then
    echo "Error: Invalid preset name '$val' in .default-config" >&2
    return 2
  fi
  echo "$val"
}

resolve_preset_by_name() {
  local target="$1"
  local cfg_manifest="$BASE_DIR/configs.json"
  if [[ -f "$cfg_manifest" ]] && command -v python3 >/dev/null 2>&1; then
    local py_out rc=0
    py_out="$(python3 -c '
import json, pathlib, sys
base = pathlib.Path(sys.argv[3]).resolve(strict=True)
target = sys.argv[2]
try:
    with open(sys.argv[1], encoding="utf-8") as fh:
        d = json.load(fh)
except (OSError, json.JSONDecodeError) as exc:
    print(f"Warning: Ignoring invalid {pathlib.Path(sys.argv[1]).name}: {exc}", file=sys.stderr)
    sys.exit(1)
for c in d.get("configs", []):
    if c.get("name") == target or c.get("filename") == target:
        rel = c.get("path", "")
        if not isinstance(rel, str) or not rel:
            print(f"Error: Empty path for preset \x27{target}\x27 in configs.json", file=sys.stderr)
            sys.exit(2)
        p_rel = pathlib.Path(rel)
        if p_rel.is_absolute():
            print(f"Error: Rejected absolute manifest path for preset \x27{target}\x27: {rel}", file=sys.stderr)
            sys.exit(2)
        try:
            resolved = (base / p_rel).resolve(strict=True)
        except OSError:
            print(f"Error: Config file missing for preset \x27{target}\x27: {rel}", file=sys.stderr)
            sys.exit(2)
        if not resolved.is_relative_to(base):
            print(f"Error: Rejected out-of-scope manifest path for preset \x27{target}\x27: {rel}", file=sys.stderr)
            sys.exit(2)
        if not resolved.is_file():
            print(f"Error: Config path is not a file for preset \x27{target}\x27: {rel}", file=sys.stderr)
            sys.exit(2)
        print(resolved)
        sys.exit(0)
sys.exit(1)
' "$cfg_manifest" "$target" "$BASE_DIR")" || rc=$?
    if ((rc == 0)) && [[ -n "$py_out" ]]; then
      echo "$py_out"
      return 0
    elif ((rc == 2)); then
      exit 1
    fi
  fi

  local cand
  for cand in "$BASE_DIR/configs/$target.jsonc" "$BASE_DIR/configs/$target" "$BASE_DIR/$target.jsonc"; do
    if [[ -f "$cand" ]]; then
      if is_safe_subpath "$cand" "$BASE_DIR"; then
        realpath -e -- "$cand"
        return 0
      else
        echo "Error: Rejected out-of-scope config path '$target'" >&2
        exit 1
      fi
    fi
  done

  echo "Error: Config preset '$target' not found" >&2
  exit 1
}

resolve_config() {
  if [[ -n "$PRESET" ]]; then
    # Explicitly supplied user file path (CLI override, trusted from caller)
    if [[ -f "$PRESET" ]]; then
      echo "$PRESET"
      return 0
    fi
    resolve_preset_by_name "$PRESET"
    return 0
  fi

  local pref="" pref_rc=0
  if $MODE_EXPLICIT && [[ "$MODE" == "ascii" ]]; then
    if [[ -f "$BASE_DIR/configs/ascii.jsonc" ]] && is_safe_subpath "$BASE_DIR/configs/ascii.jsonc" "$BASE_DIR"; then
      realpath -e -- "$BASE_DIR/configs/ascii.jsonc"
      return 0
    fi
    pref="$(read_default_config_pref)" || pref_rc=$?
    if ((pref_rc == 0)) && [[ -n "$pref" ]]; then
      resolve_preset_by_name "$pref"
      return 0
    elif ((pref_rc == 2)); then
      exit 1
    fi
    if [[ -f "$BASE_DIR/startup.jsonc" ]] && is_safe_subpath "$BASE_DIR/startup.jsonc" "$BASE_DIR"; then
      realpath -e -- "$BASE_DIR/startup.jsonc"
      return 0
    fi
    echo "Error: Default ASCII config '$BASE_DIR/configs/ascii.jsonc' not found" >&2
    exit 1
  fi

  pref="$(read_default_config_pref)" || pref_rc=$?
  if ((pref_rc == 0)) && [[ -n "$pref" ]]; then
    resolve_preset_by_name "$pref"
    return 0
  elif ((pref_rc == 2)); then
    exit 1
  fi
  if [[ "$MODE" == "ascii" ]] && [[ -f "$BASE_DIR/configs/ascii.jsonc" ]] && is_safe_subpath "$BASE_DIR/configs/ascii.jsonc" "$BASE_DIR"; then
    realpath -e -- "$BASE_DIR/configs/ascii.jsonc"
    return 0
  fi
  if [[ -f "$BASE_DIR/startup.jsonc" ]] && is_safe_subpath "$BASE_DIR/startup.jsonc" "$BASE_DIR"; then
    realpath -e -- "$BASE_DIR/startup.jsonc"
    return 0
  fi
  echo "Error: Default startup config '$BASE_DIR/startup.jsonc' not found" >&2
  exit 1
}

load_assets_from_manifest() {
  local manifest_file="$1" key="$2" allowed_dir="$3"
  [[ -f "$manifest_file" ]] && command -v python3 >/dev/null 2>&1 || return 1
  python3 -c '
import json, pathlib, sys
manifest_path, key, base_arg, allowed_arg = sys.argv[1:5]
base = pathlib.Path(base_arg).resolve(strict=True)
allowed = pathlib.Path(allowed_arg).resolve(strict=True)
if not allowed.is_relative_to(base):
    print(f"Error: Asset directory outside repository root: {allowed_arg}", file=sys.stderr)
    sys.exit(2)
try:
    with open(manifest_path, encoding="utf-8") as fh:
        d = json.load(fh)
except (OSError, json.JSONDecodeError) as exc:
    print(f"Warning: Ignoring invalid {pathlib.Path(manifest_path).name}: {exc}", file=sys.stderr)
    sys.exit(3)
for item in d.get(key, []):
    rel = item.get("path", "")
    if not isinstance(rel, str) or not rel:
        continue
    p_rel = pathlib.Path(rel)
    if p_rel.is_absolute():
        print(f"Error: Rejected absolute path in {pathlib.Path(manifest_path).name}: {rel}", file=sys.stderr)
        sys.exit(2)
    try:
        resolved = (base / p_rel).resolve(strict=True)
    except OSError:
        continue
    if not resolved.is_relative_to(allowed):
        print(f"Error: Rejected out-of-scope path in {pathlib.Path(manifest_path).name}: {rel}", file=sys.stderr)
        sys.exit(2)
    if resolved.is_file():
        sys.stdout.buffer.write(str(resolved).encode("utf-8") + b"\0")
' "$manifest_file" "$key" "$BASE_DIR" "$allowed_dir"
}

load_assets_from_fs() {
  local asset_dir="$1" maxdepth="$2"
  shift 2
  [[ -d "$asset_dir" ]] || return 0
  local real_dir item
  real_dir="$(cd -- "$asset_dir" && pwd -P)"
  while IFS= read -r -d '' item; do
    if is_safe_subpath "$item" "$real_dir"; then
      printf '%s\0' "$(realpath -e -- "$item")"
    fi
  done < <(find "$asset_dir" -maxdepth "$maxdepth" -type f "$@" -print0 | sort -z)
}

read_manifest_assets() {
  local manifest_file="$1" key="$2" allowed_dir="$3"
  local tmp_list rc=0
  tmp_list="$(mktemp)"
  load_assets_from_manifest "$manifest_file" "$key" "$allowed_dir" >"$tmp_list" || rc=$?
  if ((rc == 3)); then
    rm -f "$tmp_list"
    assets=()
    return 0
  elif ((rc != 0)); then
    rm -f "$tmp_list"
    exit 1
  fi
  mapfile -d '' assets <"$tmp_list"
  rm -f "$tmp_list"
}

load_mode_assets() {
  local target_mode="$1"
  assets=()
  if [[ "$target_mode" == "ascii" ]]; then
    ASSET_DIR="$ASCII_DIR"
    STATE_FILE="$STATE_DIR/ascii_index"
    if [[ -f "$BASE_DIR/ascii.json" ]] && command -v python3 >/dev/null 2>&1; then
      read_manifest_assets "$BASE_DIR/ascii.json" "ascii" "$ASSET_DIR"
    fi
    if ((${#assets[@]} == 0)); then
      mapfile -d '' assets < <(load_assets_from_fs "$ASSET_DIR" 2 ! -path "$ASSET_DIR/licenses/*" \( -iname '*.txt' -o -iname '*.ans' -o -iname '*.ansi' -o -iname '*.asc' \))
    fi
  else
    ASSET_DIR="$IMG_DIR"
    STATE_FILE="$STATE_DIR/image_index"
    if [[ -f "$BASE_DIR/stickers.json" ]] && command -v python3 >/dev/null 2>&1; then
      read_manifest_assets "$BASE_DIR/stickers.json" "stickers" "$ASSET_DIR"
    fi
    if ((${#assets[@]} == 0)); then
      mapfile -d '' assets < <(load_assets_from_fs "$ASSET_DIR" 1 \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.gif' \))
    fi
  fi
}

assets=()
load_mode_assets "$MODE"
if ((${#assets[@]} == 0)) && ! $MODE_EXPLICIT && [[ "$MODE" == "sticker" ]]; then
  load_mode_assets "ascii"
  if ((${#assets[@]} > 0)); then
    MODE="ascii"
  else
    ASSET_DIR="$IMG_DIR"
    STATE_FILE="$STATE_DIR/image_index"
  fi
fi

CONFIG="$(resolve_config)"

if ((${#assets[@]} == 0)); then
  if ! $MODE_EXPLICIT; then
    # Core-only install: omit custom logo flags so FastFetch uses its built-in logo.
    cmd=(fastfetch --config "$CONFIG")
    if $DRY_RUN; then
      printf '%q ' "${cmd[@]}"
      echo
      exit 0
    fi
    exec "${cmd[@]}"
  fi
  echo "Error: No $MODE assets found in $ASSET_DIR" >&2
  if [[ "$MODE" == "ascii" ]]; then
    echo "Install ASCII artwork first, e.g.: ./install.sh --ascii-category logos" >&2
  else
    echo "Install stickers first, e.g.: ./install.sh --stickers 001  (or --all-stickers)" >&2
  fi
  exit 1
fi

if $RANDOM_PICK; then
  index=$((RANDOM % ${#assets[@]}))
else
  index=0
  if [[ -f "$STATE_FILE" ]]; then
    read -r index < "$STATE_FILE" || index=0
  fi
  if ! [[ "$index" =~ ^[0-9]+$ ]] || ((index >= ${#assets[@]})); then
    index=0
  fi
  if ! $DRY_RUN; then
    mkdir -p "$STATE_DIR"
    next_index=$(((index + 1) % ${#assets[@]}))
    printf '%s\n' "$next_index" > "$STATE_FILE"
  fi
fi

selected="${assets[$index]}"

is_kitty_graphics_term() {
  [[ -n "${KITTY_WINDOW_ID:-}" || -n "${GHOSTTY_RESOURCES_DIR:-}" || -n "${WEZTERM_EXECUTABLE:-}" ]] && return 0
  case "${TERM_PROGRAM:-}" in
    kitty|ghostty|WezTerm|iTerm.app|konsole) return 0 ;;
  esac
  case "${TERM:-}" in
    *kitty*|*ghostty*|wezterm*) return 0 ;;
  esac
  return 1
}

if [[ "$MODE" == "ascii" ]]; then
  cmd=(fastfetch --config "$CONFIG" --logo-type file --logo "$selected")
else
  if ! $DRY_RUN && ! is_kitty_graphics_term; then
    echo "Note: Terminal '${TERM:-unknown}' may not support Kitty graphics; if no sticker appears, try: $(basename "$0") --mode ascii" >&2
  fi
  cmd=(
    fastfetch
    --config "$CONFIG"
    --logo-type kitty
    --logo "$selected"
    --logo-height 17
    --logo-width 32
    --logo-preserve-aspect-ratio
    --logo-padding-left 1
    --logo-padding-right 2
    --key-padding-left 5
  )
fi

if $DRY_RUN; then
  printf '%q ' "${cmd[@]}"
  echo
  exit 0
fi

exec "${cmd[@]}"
