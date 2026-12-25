#!/usr/bin/env bash
set -euo pipefail

# FastFetch Atelier selective installer (pure Bash — no Git, Python, Node, or Pillow required).
# Downloads version-pinned release assets, verifies SHA-256 checksums before
# extraction, rejects unsafe archive entries, and tracks installed files for
# safe updates and uninstalls.

REPO="Mohit-Bhole/fastfetch-atelier"
DEFAULT_VERSION="v1.0.0"
VERSION="$DEFAULT_VERSION"
BASE_URL="${FASTFETCH_RELEASE_BASE_URL:-}"
INSTALL_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fastfetch-atelier"
LEGACY_INSTALL_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/fastfetch-stickers"
DIR_EXPLICIT=false
MANIFEST_NAME=".installed-manifest"
DEFAULT_CFG_FILE=".default-config"

DO_UPDATE=false
DO_UNINSTALL=false
DRY_RUN=false
ALL_STICKERS=false
DEFAULT_PRESET=""
EXPLICIT_CONFIGS=()
STICKER_IDS=()
ASCII_CATEGORIES=()
ASCII_FILES=()

usage() {
  cat <<EOF
FastFetch Atelier — Make your terminal yours.

Usage: $(basename "$0") [OPTIONS]

Install FastFetch Atelier launcher, selected configs, stickers, and ASCII/ANSI
artwork from a version-pinned release without cloning the full repository.

Default install directory:
  \${XDG_DATA_HOME:-\$HOME/.local/share}/fastfetch-atelier

Options:
  --config <preset>             Install a preset and set it as default (e.g. minimal)
  --configs <p1,p2,...>         Install multiple presets (comma-separated)
  --stickers <id1,id2,...>      Install specific runtime stickers (e.g. 253,260,572)
  --all-stickers                Install all 415 optimized 768px runtime stickers
  --ascii-category <c1,c2,...>  Install ASCII/ANSI artwork categories (e.g. logos,retro)
  --ascii-file <rel/path>       Install a specific ASCII/ANSI file (repeatable or comma-separated)
  --update                      Update an existing installation (preserves user-modified files)
  --uninstall                   Remove only files installed by this installer
  --dir <path>                  Override installation directory
  --version <ver>               Pin a specific release version (default: $DEFAULT_VERSION)
  --base-url <url>              Override release download base URL (mirrors / local testing)
  -n, --dry-run                 Show planned actions without downloading or changing files
  -h, --help                    Show this help

Examples:
  ./install.sh                                      # Core only (launcher + all 6 configs)
  ./install.sh --config minimal                     # Minimal preset (uses built-in Fastfetch logo)
  ./install.sh --config minimal --stickers 253,260,572
  ./install.sh --config minimal --all-stickers
  ./install.sh --config ascii --ascii-category logos,retro
  ./install.sh --config ascii --ascii-file logos/arch.txt
  ./install.sh --configs minimal,detailed,cyberpunk
  ./install.sh --update
  ./install.sh --uninstall
EOF
}

require_arg() {
  if [[ $# -lt 2 || -z "${2:-}" ]]; then
    echo "Error: Option '$1' requires an argument" >&2
    exit 1
  fi
}

split_csv_into() {
  local raw="$1"
  local -n _out_arr="$2"
  local item
  local -a parts=()
  IFS=',' read -r -a parts <<< "$raw"
  for item in "${parts[@]}"; do
    item="${item#"${item%%[![:space:]]*}"}"
    item="${item%"${item##*[![:space:]]}"}"
    [[ -n "$item" ]] && _out_arr+=("$item")
  done
}

add_unique() {
  local val="$1"
  local -n _arr="$2"
  local existing
  for existing in "${_arr[@]+"${_arr[@]}"}"; do
    [[ "$existing" == "$val" ]] && return 0
  done
  _arr+=("$val")
}

is_safe_relpath() {
  local p="$1"
  [[ -n "$p" ]] || return 1
  [[ "$p" != /* ]] || return 1
  [[ "$p" != *$'\n'* && "$p" != *$'\r'* ]] || return 1
  [[ "$p" != ".." && "$p" != ../* && "$p" != */../* && "$p" != */.. ]] || return 1
  return 0
}

is_valid_name() {
  [[ "$1" =~ ^[A-Za-z0-9._-]+$ ]]
}

normalize_sticker_id() {
  local raw="$1"
  raw="${raw#sticker-}"
  raw="${raw%.png}"
  if [[ ! "$raw" =~ ^[0-9]+$ ]]; then
    echo "Error: Invalid sticker ID '$1' (expected numeric ID such as 001 or 253)" >&2
    exit 1
  fi
  # Strip leading zeros safely (avoid octal parsing) then zero-pad to at least 3 digits
  local stripped="$raw"
  while [[ "$stripped" == 0* && "${#stripped}" -gt 1 ]]; do
    stripped="${stripped#0}"
  done
  if ((${#stripped} < 3)); then
    printf '%03d\n' "$stripped"
  else
    printf '%s\n' "$stripped"
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --config)
      require_arg "$@"
      is_valid_name "$2" || { echo "Error: Invalid preset name '$2'" >&2; exit 1; }
      DEFAULT_PRESET="$2"
      add_unique "$2" EXPLICIT_CONFIGS
      shift 2
      ;;
    --configs)
      require_arg "$@"
      tmp_cfgs=()
      split_csv_into "$2" tmp_cfgs
      for c in "${tmp_cfgs[@]}"; do
        is_valid_name "$c" || { echo "Error: Invalid preset name '$c'" >&2; exit 1; }
        add_unique "$c" EXPLICIT_CONFIGS
      done
      shift 2
      ;;
    --stickers)
      require_arg "$@"
      tmp_stks=()
      split_csv_into "$2" tmp_stks
      for s in "${tmp_stks[@]}"; do
        nid="$(normalize_sticker_id "$s")"
        add_unique "$nid" STICKER_IDS
      done
      shift 2
      ;;
    --all-stickers) ALL_STICKERS=true; shift ;;
    --ascii-category)
      require_arg "$@"
      tmp_cats=()
      split_csv_into "$2" tmp_cats
      for c in "${tmp_cats[@]}"; do
        is_valid_name "$c" || { echo "Error: Invalid ASCII category '$c'" >&2; exit 1; }
        add_unique "$c" ASCII_CATEGORIES
      done
      shift 2
      ;;
    --ascii-file)
      require_arg "$@"
      tmp_files=()
      split_csv_into "$2" tmp_files
      for f in "${tmp_files[@]}"; do
        is_safe_relpath "$f" || { echo "Error: Invalid ASCII file path '$f'" >&2; exit 1; }
        add_unique "$f" ASCII_FILES
      done
      shift 2
      ;;
    --update) DO_UPDATE=true; shift ;;
    --uninstall) DO_UNINSTALL=true; shift ;;
    --dir) require_arg "$@"; INSTALL_DIR="$2"; DIR_EXPLICIT=true; shift 2 ;;
    --version) require_arg "$@"; VERSION="$2"; shift 2 ;;
    --base-url) require_arg "$@"; BASE_URL="$2"; shift 2 ;;
    -n|--dry-run) DRY_RUN=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
done

if $DO_UPDATE && $DO_UNINSTALL; then
  echo "Error: Cannot combine --update and --uninstall" >&2
  exit 1
fi

if [[ ! "$VERSION" =~ ^[A-Za-z0-9._-]+$ ]]; then
  echo "Error: Invalid version string '$VERSION'" >&2
  exit 1
fi

if [[ -z "$BASE_URL" ]]; then
  BASE_URL="https://github.com/${REPO}/releases/download/${VERSION}"
fi
BASE_URL="${BASE_URL%/}"

if [[ ! "$BASE_URL" =~ ^https?:// ]]; then
  echo "Error: Unsupported base URL scheme (expected https:// or http://): $BASE_URL" >&2
  exit 1
fi

# Never overwrite ~/.config/fastfetch or any subdirectory inside it
if ! command -v realpath >/dev/null 2>&1; then
  echo "Error: Required tool 'realpath' not found (cannot safely verify install directory)." >&2
  exit 1
fi
abs_install="$(realpath -m -- "$INSTALL_DIR")"
abs_user_ff="$(realpath -m -- "${XDG_CONFIG_HOME:-$HOME/.config}/fastfetch")"
if [[ "$abs_install" == "$abs_user_ff" || "$abs_install" == "$abs_user_ff"/* ]]; then
  echo "Error: Refusing to install into existing FastFetch config directory: $abs_user_ff" >&2
  echo "Choose a dedicated directory (default: \${XDG_DATA_HOME:-\$HOME/.local/share}/fastfetch-atelier)." >&2
  exit 1
fi
INSTALL_DIR="$abs_install"

# Check minimal required tools
for tool in tar gzip sha256sum awk grep mktemp find sort install realpath mv rm rmdir mkdir dirname basename cut; do
  command -v "$tool" >/dev/null 2>&1 || {
    echo "Error: Required tool '$tool' not found" >&2
    exit 1
  }
done

DOWNLOADER=""
if command -v curl >/dev/null 2>&1; then
  DOWNLOADER="curl"
elif command -v wget >/dev/null 2>&1; then
  DOWNLOADER="wget"
elif ! $DO_UNINSTALL && ! $DRY_RUN; then
  echo "Error: Either 'curl' or 'wget' is required to download release assets." >&2
  exit 1
fi

download_file() {
  local url="$1" dest="$2"
  if [[ "$DOWNLOADER" == "curl" ]]; then
    curl -fsSL --proto '=https,http' --connect-timeout 15 --max-time 300 -o "$dest" "$url"
  else
    wget -q --timeout=30 --tries=2 -O "$dest" "$url"
  fi
}

file_sha256() {
  sha256sum -- "$1" | awk '{print $1}'
}

lookup_expected_sha() {
  local sums_file="$1" target_name="$2"
  awk -v t="$target_name" '{ sub(/\r$/, ""); if ($2 == t) { print $1; exit } }' "$sums_file"
}

verify_sha256() {
  local sums_file="$1" file_path="$2" asset_name="$3"
  local expected actual
  expected="$(lookup_expected_sha "$sums_file" "$asset_name")"
  if [[ -z "$expected" ]]; then
    echo "Error: No checksum entry found for '$asset_name' in SHA256SUMS.txt" >&2
    exit 1
  fi
  actual="$(file_sha256 "$file_path")"
  if [[ "$actual" != "$expected" ]]; then
    echo "Error: SHA-256 verification FAILED for '$asset_name'" >&2
    echo "  Expected: $expected" >&2
    echo "  Actual:   $actual" >&2
    exit 1
  fi
}

# Validate archive entries BEFORE extraction:
#   - reject absolute paths
#   - reject ".." traversal segments
#   - reject symlinks, hardlinks, FIFOs, and device nodes (only regular files and dirs)
validate_archive_safe() {
  local archive="$1"
  local listing line mode path

  if ! listing="$(tar -tvzf "$archive" 2>&1)"; then
    echo "Error: Corrupt or unreadable archive: $(basename "$archive")" >&2
    exit 1
  fi
  if [[ -z "$listing" ]]; then
    echo "Error: Empty archive: $(basename "$archive")" >&2
    exit 1
  fi

  while IFS= read -r path; do
    [[ -n "$path" ]] || continue
    if [[ "$path" == *'\n'* || "$path" == *'\r'* ]]; then
      echo "Error: Unsafe path '$path' in archive $(basename "$archive")" >&2
      exit 1
    fi
    is_safe_relpath "$path" || {
      echo "Error: Unsafe path '$path' in archive $(basename "$archive")" >&2
      exit 1
    }
  done < <(tar --quoting-style=escape -tzf "$archive")

  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    mode="${line:0:1}"
    if [[ "$mode" != "-" && "$mode" != "d" ]]; then
      echo "Error: Rejected non-regular entry (type '$mode') in archive $(basename "$archive"): $line" >&2
      exit 1
    fi
  done <<< "$listing"
}

# Read existing manifest metadata (version, saved options, and tracked files)
declare -A OLD_FILE_HASHES=()
OLD_DEFAULT_PRESET=""
OLD_CONFIGS_CSV=""
OLD_STICKERS_CSV=""
OLD_ALL_STICKERS=false
OLD_ASCII_CATS_CSV=""
OLD_ASCII_FILES_CSV=""

load_installed_manifest() {
  local mf="$INSTALL_DIR/$MANIFEST_NAME"
  [[ -f "$mf" ]] || return 1
  local line rest hash rel
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%$'\r'}"
    case "$line" in
      version=*) ;;
      default_preset=*) OLD_DEFAULT_PRESET="${line#default_preset=}" ;;
      configs=*) OLD_CONFIGS_CSV="${line#configs=}" ;;
      stickers=*) OLD_STICKERS_CSV="${line#stickers=}" ;;
      all_stickers=true) OLD_ALL_STICKERS=true ;;
      all_stickers=false) OLD_ALL_STICKERS=false ;;
      ascii_categories=*) OLD_ASCII_CATS_CSV="${line#ascii_categories=}" ;;
      ascii_files=*) OLD_ASCII_FILES_CSV="${line#ascii_files=}" ;;
      file\|*)
        rest="${line#file|}"
        if [[ "$rest" != *"|"* ]]; then
          echo "Error: Malformed entry in $MANIFEST_NAME: $line" >&2
          exit 1
        fi
        hash="${rest%%|*}"
        rel="${rest#*|}"
        if [[ ! "$hash" =~ ^[0-9a-fA-F]{64}$ ]]; then
          echo "Error: Malformed checksum in $MANIFEST_NAME: $line" >&2
          exit 1
        fi
        if [[ -n "$rel" ]] && is_safe_relpath "$rel"; then
          OLD_FILE_HASHES["$rel"]="$hash"
        else
          echo "Error: Unsafe path in $MANIFEST_NAME: $rel" >&2
          exit 1
        fi
        ;;
    esac
  done < "$mf"
  return 0
}

# --- Uninstall mode ---
if $DO_UNINSTALL; then
  if ! command -v realpath >/dev/null 2>&1; then
    echo "Error: Required tool 'realpath' not found (refusing to uninstall without path verification)." >&2
    exit 1
  fi
  if [[ ! -f "$INSTALL_DIR/$MANIFEST_NAME" ]]; then
    echo "Error: No $MANIFEST_NAME found in '$INSTALL_DIR'. Nothing removed." >&2
    if ! $DIR_EXPLICIT && [[ -f "$LEGACY_INSTALL_DIR/$MANIFEST_NAME" ]]; then
      echo "Found a legacy installation at '$LEGACY_INSTALL_DIR'." >&2
      echo "To uninstall that legacy installation without modifying anything else, run:" >&2
      echo "  ./install.sh --uninstall --dir \"$LEGACY_INSTALL_DIR\"" >&2
    fi
    exit 1
  fi
  load_installed_manifest
  real_install="$(cd -- "$INSTALL_DIR" && pwd -P)"

  removed=0
  skipped=0
  dirs_to_try=()

  # Remove only tracked files verified to remain inside INSTALL_DIR
  while IFS= read -r rel; do
    [[ -n "$rel" ]] || continue
    target="$INSTALL_DIR/$rel"
    if [[ ! -e "$target" && ! -L "$target" ]]; then
      continue
    fi
    if [[ -L "$target" ]]; then
      echo "Warning: Skipping symlink (not deleting): $rel" >&2
      skipped=$((skipped + 1))
      continue
    fi
    real_target="$(realpath -e -- "$target" 2>/dev/null || true)"
    if [[ -z "$real_target" || "$real_target" != "$real_install"/* ]]; then
      echo "Warning: Skipping out-of-scope path: $rel" >&2
      skipped=$((skipped + 1))
      continue
    fi
    if [[ -f "$target" && -n "${OLD_FILE_HASHES[$rel]+x}" ]]; then
      cur_hash="$(file_sha256 "$target")"
      if [[ "$cur_hash" != "${OLD_FILE_HASHES[$rel]}" ]]; then
        echo "Warning: Removing locally modified file: $rel" >&2
      fi
    fi
    if $DRY_RUN; then
      echo "[dry-run] remove: $target"
    else
      rm -f -- "$target"
    fi
    removed=$((removed + 1))
    d="$(dirname -- "$target")"
    while [[ "$d" != "$real_install" && "$d" == "$real_install"/* ]]; do
      dirs_to_try+=("$d")
      d="$(dirname -- "$d")"
    done
  done < <(
    if ((${#OLD_FILE_HASHES[@]} > 0)); then
      printf '%s\n' "${!OLD_FILE_HASHES[@]}" | LC_ALL=C sort
    fi
  )

  if $DRY_RUN; then
    echo "[dry-run] remove: $INSTALL_DIR/$MANIFEST_NAME"
    echo "[dry-run] Would remove $removed tracked file(s) ($skipped skipped); unowned files preserved."
    exit 0
  fi

  rm -f -- "$INSTALL_DIR/$MANIFEST_NAME"

  # Remove empty subdirectories deepest-first
  if ((${#dirs_to_try[@]} > 0)); then
    while IFS= read -r d; do
      if [[ -d "$d" ]]; then rmdir -- "$d" 2>/dev/null || true; fi
    done < <(printf '%s\n' "${dirs_to_try[@]}" | awk '{ print length($0) " " $0 }' | LC_ALL=C sort -rn | cut -d' ' -f2- | awk '!seen[$0]++')
  fi
  # Remove install root only if completely empty
  rmdir -- "$real_install" 2>/dev/null || true

  echo "Uninstalled $removed tracked file(s) from '$INSTALL_DIR' ($skipped skipped). Unowned files were preserved."
  exit 0
fi

# --- Update mode ---
if $DO_UPDATE; then
  if ! load_installed_manifest; then
    echo "Error: No existing installation found at '$INSTALL_DIR' (missing $MANIFEST_NAME)." >&2
    if ! $DIR_EXPLICIT && [[ -f "$LEGACY_INSTALL_DIR/$MANIFEST_NAME" ]]; then
      echo "Found a legacy installation at '$LEGACY_INSTALL_DIR'." >&2
      echo "It was left untouched (no automatic migration). To update it in place, run:" >&2
      echo "  ./install.sh --update --dir \"$LEGACY_INSTALL_DIR\"" >&2
    fi
    exit 1
  fi
  # Reuse saved selections unless overridden on CLI
  if ((${#EXPLICIT_CONFIGS[@]} == 0)) && [[ -n "$OLD_CONFIGS_CSV" ]]; then
    split_csv_into "$OLD_CONFIGS_CSV" EXPLICIT_CONFIGS
  fi
  if [[ -z "$DEFAULT_PRESET" && -n "$OLD_DEFAULT_PRESET" ]]; then
    DEFAULT_PRESET="$OLD_DEFAULT_PRESET"
  fi
  if ! $ALL_STICKERS; then
    if ((${#STICKER_IDS[@]} == 0)) && $OLD_ALL_STICKERS; then
      ALL_STICKERS=true
    elif [[ -n "$OLD_STICKERS_CSV" ]]; then
      old_stks=()
      split_csv_into "$OLD_STICKERS_CSV" old_stks
      for s in "${old_stks[@]}"; do
        add_unique "$s" STICKER_IDS
      done
    fi
  fi
  if ((${#ASCII_CATEGORIES[@]} == 0)) && [[ -n "$OLD_ASCII_CATS_CSV" ]]; then
    split_csv_into "$OLD_ASCII_CATS_CSV" ASCII_CATEGORIES
  fi
  if ((${#ASCII_FILES[@]} == 0)) && [[ -n "$OLD_ASCII_FILES_CSV" ]]; then
    split_csv_into "$OLD_ASCII_FILES_CSV" ASCII_FILES
  fi
elif [[ -f "$INSTALL_DIR/$MANIFEST_NAME" ]]; then
  load_installed_manifest || true
fi

# Determine whether user asked for a subset of configs or all core configs
INSTALL_ALL_CONFIGS=false
if ((${#EXPLICIT_CONFIGS[@]} == 0)); then
  INSTALL_ALL_CONFIGS=true
fi
if [[ -z "$DEFAULT_PRESET" ]] && ! $INSTALL_ALL_CONFIGS && ((${#EXPLICIT_CONFIGS[@]} > 0)); then
  DEFAULT_PRESET="${EXPLICIT_CONFIGS[0]}"
fi

CORE_TAR="fastfetch-atelier-core-${VERSION}.tar.gz"
STICKERS_TAR="fastfetch-atelier-stickers-runtime-768-${VERSION}.tar.gz"
ASCII_TAR="fastfetch-atelier-ascii-pack-${VERSION}.tar.gz"
SUMS_FILE="SHA256SUMS.txt"

NEED_ASCII=false
if ((${#ASCII_CATEGORIES[@]} > 0 || ${#ASCII_FILES[@]} > 0)); then
  NEED_ASCII=true
fi

if $DRY_RUN; then
  echo "=== Dry Run (no downloads or filesystem changes) ==="
  echo "  Version:     $VERSION"
  echo "  Base URL:    $BASE_URL"
  echo "  Install dir: $INSTALL_DIR"
  echo "  Core pack:   $CORE_TAR"
  if $INSTALL_ALL_CONFIGS; then
    echo "  Configs:     all (config, startup, minimal, detailed, ascii, cyberpunk)"
  else
    echo "  Configs:     ${EXPLICIT_CONFIGS[*]} (default: $DEFAULT_PRESET)"
  fi
  if $ALL_STICKERS; then
    echo "  Stickers:    all ($STICKERS_TAR)"
  elif ((${#STICKER_IDS[@]} > 0)); then
    echo "  Stickers:    individual (${STICKER_IDS[*]})"
  else
    echo "  Stickers:    none"
  fi
  if $NEED_ASCII; then
    echo "  ASCII pack:  $ASCII_TAR"
    ((${#ASCII_CATEGORIES[@]} > 0)) && echo "    Categories: ${ASCII_CATEGORIES[*]}"
    ((${#ASCII_FILES[@]} > 0)) && echo "    Files:      ${ASCII_FILES[*]}"
  else
    echo "  ASCII:       none"
  fi
  exit 0
fi

# --- Staging workspace ---
STAGE="$(mktemp -d -t ff-install-XXXXXX)"
PENDING_TMP_DEST=""
PENDING_MF_TMP=""
cleanup_stage() {
  if [[ -n "$PENDING_TMP_DEST" ]]; then rm -f -- "$PENDING_TMP_DEST"; fi
  if [[ -n "$PENDING_MF_TMP" ]]; then rm -f -- "$PENDING_MF_TMP"; fi
  rm -rf "$STAGE"
}
trap cleanup_stage EXIT
mkdir -p "$STAGE/dl" "$STAGE/out"

echo "Downloading checksums ($SUMS_FILE) from $BASE_URL..."
if ! download_file "$BASE_URL/$SUMS_FILE" "$STAGE/dl/$SUMS_FILE"; then
  echo "Error: Failed to download $BASE_URL/$SUMS_FILE" >&2
  exit 1
fi

# Reject sticker requests immediately if this release does not ship sticker assets
if $ALL_STICKERS && [[ -z "$(lookup_expected_sha "$STAGE/dl/$SUMS_FILE" "$STICKERS_TAR")" ]]; then
  echo "Error: Sticker assets are not included in this release ($VERSION)." >&2
  exit 1
fi
if ((${#STICKER_IDS[@]} > 0)); then
  has_any_sticker="$(awk '{ sub(/\r$/, ""); if ($2 ~ /^sticker-.*\.png$/) { print "yes"; exit } }' "$STAGE/dl/$SUMS_FILE")"
  if [[ "$has_any_sticker" != "yes" ]]; then
    echo "Error: Sticker assets are not included in this release ($VERSION)." >&2
    exit 1
  fi
fi

# 1. Core package
echo "Downloading $CORE_TAR..."
if ! download_file "$BASE_URL/$CORE_TAR" "$STAGE/dl/$CORE_TAR"; then
  echo "Error: Failed to download $CORE_TAR" >&2
  exit 1
fi
verify_sha256 "$STAGE/dl/$SUMS_FILE" "$STAGE/dl/$CORE_TAR" "$CORE_TAR"
validate_archive_safe "$STAGE/dl/$CORE_TAR"
mkdir -p "$STAGE/extract-core"
tar -xzf "$STAGE/dl/$CORE_TAR" -C "$STAGE/extract-core"

[[ -f "$STAGE/extract-core/launch.sh" ]] || {
  echo "Error: Core archive missing launch.sh" >&2
  exit 1
}

# Stage core files into $STAGE/out
install -m 0755 "$STAGE/extract-core/launch.sh" "$STAGE/out/launch.sh"
if [[ -f "$STAGE/extract-core/LICENSE" ]]; then
  install -m 0644 "$STAGE/extract-core/LICENSE" "$STAGE/out/LICENSE"
fi

find_preset_in_core() {
  local name="$1"
  if [[ -f "$STAGE/extract-core/$name.jsonc" ]]; then
    echo "$name.jsonc"
  elif [[ -f "$STAGE/extract-core/configs/$name.jsonc" ]]; then
    echo "configs/$name.jsonc"
  else
    return 1
  fi
}

if $INSTALL_ALL_CONFIGS; then
  mkdir -p "$STAGE/out/configs"
  install -m 0644 "$STAGE/extract-core/config.jsonc" "$STAGE/out/config.jsonc"
  install -m 0644 "$STAGE/extract-core/startup.jsonc" "$STAGE/out/startup.jsonc"
  [[ -f "$STAGE/extract-core/configs.json" ]] && install -m 0644 "$STAGE/extract-core/configs.json" "$STAGE/out/configs.json"
  for cfg in "$STAGE/extract-core/configs/"*.jsonc; do
    [[ -f "$cfg" ]] || continue
    install -m 0644 "$cfg" "$STAGE/out/configs/$(basename "$cfg")"
  done
else
  for p in "${EXPLICIT_CONFIGS[@]}"; do
    if ! rel_cfg="$(find_preset_in_core "$p")"; then
      echo "Error: Unknown preset '$p' (not found in $CORE_TAR)" >&2
      exit 1
    fi
    dest="$STAGE/out/$rel_cfg"
    mkdir -p -- "$(dirname -- "$dest")"
    install -m 0644 "$STAGE/extract-core/$rel_cfg" "$dest"
  done
  if [[ -n "$DEFAULT_PRESET" ]]; then
    if ! find_preset_in_core "$DEFAULT_PRESET" >/dev/null; then
      echo "Error: Default preset '$DEFAULT_PRESET' not found in $CORE_TAR" >&2
      exit 1
    fi
    printf '%s\n' "$DEFAULT_PRESET" > "$STAGE/out/$DEFAULT_CFG_FILE"
  fi
fi

# 2. Stickers
if $ALL_STICKERS; then
  echo "Downloading $STICKERS_TAR..."
  if ! download_file "$BASE_URL/$STICKERS_TAR" "$STAGE/dl/$STICKERS_TAR"; then
    echo "Error: Failed to download $STICKERS_TAR" >&2
    exit 1
  fi
  verify_sha256 "$STAGE/dl/$SUMS_FILE" "$STAGE/dl/$STICKERS_TAR" "$STICKERS_TAR"
  validate_archive_safe "$STAGE/dl/$STICKERS_TAR"
  mkdir -p "$STAGE/extract-stickers"
  tar -xzf "$STAGE/dl/$STICKERS_TAR" -C "$STAGE/extract-stickers"
  mkdir -p "$STAGE/out/images"
  for img in "$STAGE/extract-stickers/images/"*.png; do
    [[ -f "$img" ]] || continue
    install -m 0644 "$img" "$STAGE/out/images/$(basename "$img")"
  done
  [[ -f "$STAGE/extract-stickers/stickers.json" ]] && install -m 0644 "$STAGE/extract-stickers/stickers.json" "$STAGE/out/stickers.json"
elif ((${#STICKER_IDS[@]} > 0)); then
  # Pre-validate all requested sticker IDs exist in SHA256SUMS.txt before downloading
  for sid in "${STICKER_IDS[@]}"; do
    asset_name="sticker-${sid}.png"
    if [[ -z "$(lookup_expected_sha "$STAGE/dl/$SUMS_FILE" "$asset_name")" ]]; then
      echo "Error: Sticker '$sid' ($asset_name) not found in release $VERSION" >&2
      exit 1
    fi
  done
  mkdir -p "$STAGE/out/images"
  for sid in "${STICKER_IDS[@]}"; do
    asset_name="sticker-${sid}.png"
    echo "Downloading $asset_name..."
    if ! download_file "$BASE_URL/$asset_name" "$STAGE/dl/$asset_name"; then
      echo "Error: Failed to download $asset_name" >&2
      exit 1
    fi
    verify_sha256 "$STAGE/dl/$SUMS_FILE" "$STAGE/dl/$asset_name" "$asset_name"
    install -m 0644 "$STAGE/dl/$asset_name" "$STAGE/out/images/${sid}.png"
  done
fi

# 3. ASCII/ANSI artwork
if $NEED_ASCII; then
  echo "Downloading $ASCII_TAR..."
  if ! download_file "$BASE_URL/$ASCII_TAR" "$STAGE/dl/$ASCII_TAR"; then
    echo "Error: Failed to download $ASCII_TAR" >&2
    exit 1
  fi
  verify_sha256 "$STAGE/dl/$SUMS_FILE" "$STAGE/dl/$ASCII_TAR" "$ASCII_TAR"
  validate_archive_safe "$STAGE/dl/$ASCII_TAR"
  mkdir -p "$STAGE/extract-ascii"
  tar -xzf "$STAGE/dl/$ASCII_TAR" -C "$STAGE/extract-ascii"

  # Always preserve attribution and license texts with any installed ASCII artwork
  mkdir -p "$STAGE/out/assets/ascii/licenses"
  for meta in CREDITS.md metadata.json; do
    [[ -f "$STAGE/extract-ascii/assets/ascii/$meta" ]] && \
      install -m 0644 "$STAGE/extract-ascii/assets/ascii/$meta" "$STAGE/out/assets/ascii/$meta"
  done
  for lic in "$STAGE/extract-ascii/assets/ascii/licenses/"*; do
    [[ -f "$lic" ]] || continue
    install -m 0644 "$lic" "$STAGE/out/assets/ascii/licenses/$(basename "$lic")"
  done

  for cat in "${ASCII_CATEGORIES[@]+"${ASCII_CATEGORIES[@]}"}"; do
    src_cat="$STAGE/extract-ascii/assets/ascii/$cat"
    if [[ ! -d "$src_cat" || "$cat" == "licenses" ]]; then
      echo "Error: Unknown ASCII category '$cat' in $ASCII_TAR" >&2
      exit 1
    fi
    mkdir -p "$STAGE/out/assets/ascii/$cat"
    for art in "$src_cat/"*; do
      [[ -f "$art" ]] || continue
      install -m 0644 "$art" "$STAGE/out/assets/ascii/$cat/$(basename "$art")"
    done
  done

  for rel_art in "${ASCII_FILES[@]+"${ASCII_FILES[@]}"}"; do
    src_art="$STAGE/extract-ascii/assets/ascii/$rel_art"
    if [[ ! -f "$src_art" ]]; then
      echo "Error: ASCII file '$rel_art' not found in $ASCII_TAR" >&2
      exit 1
    fi
    dest_art="$STAGE/out/assets/ascii/$rel_art"
    mkdir -p -- "$(dirname -- "$dest_art")"
    install -m 0644 "$src_art" "$dest_art"
  done
fi

# --- Commit staged files into INSTALL_DIR ---
mkdir -p -- "$INSTALL_DIR"
real_install="$(cd -- "$INSTALL_DIR" && pwd -P)"

# Pre-flight: reject any staged destination whose parent path traverses a symlink
# or resolves outside real_install before modifying anything.
ensure_dest_in_install_dir() {
  local rel="$1" root="$2"
  local cur="$root"
  local IFS='/'
  local -a parts=()
  read -r -a parts <<< "$rel"
  local i last_idx=$(( ${#parts[@]} - 1 )) part real_dest
  for i in "${!parts[@]}"; do
    part="${parts[$i]}"
    [[ -n "$part" ]] || continue
    cur="$cur/$part"
    if ((i < last_idx)) && [[ -L "$cur" ]]; then
      echo "Error: Refusing to write through symlinked directory: $rel" >&2
      exit 1
    fi
  done
  if command -v realpath >/dev/null 2>&1; then
    real_dest="$(realpath -m -- "$root/$rel")"
    if [[ "$real_dest" != "$root"/* ]]; then
      echo "Error: Refusing to write outside install directory: $rel" >&2
      exit 1
    fi
  fi
}

while IFS= read -r -d '' staged_file; do
  rel="${staged_file#"$STAGE/out/"}"
  ensure_dest_in_install_dir "$rel" "$real_install"
done < <(find "$STAGE/out" -type f -print0 | LC_ALL=C sort -z)

declare -A NEW_FILE_HASHES=()
# Keep existing tracked hashes (for previously installed files not part of this run)
if ((${#OLD_FILE_HASHES[@]} > 0)); then
  for k in "${!OLD_FILE_HASHES[@]}"; do
    NEW_FILE_HASHES["$k"]="${OLD_FILE_HASHES[$k]}"
  done
fi

installed_count=0
conflicts=0

while IFS= read -r -d '' staged_file; do
  rel="${staged_file#"$STAGE/out/"}"
  dest="$INSTALL_DIR/$rel"
  new_hash="$(file_sha256 "$staged_file")"

  if [[ -f "$dest" ]]; then
    cur_hash="$(file_sha256 "$dest")"
    if [[ "$cur_hash" == "$new_hash" ]]; then
      NEW_FILE_HASHES["$rel"]="$new_hash"
      continue
    fi
    # If previously owned by us and locally modified by user, preserve user's edit!
    if [[ -n "${OLD_FILE_HASHES[$rel]+x}" && "$cur_hash" != "${OLD_FILE_HASHES[$rel]}" ]]; then
      echo "Warning: Preserving locally modified file: $rel" >&2
      conflicts=$((conflicts + 1))
      continue
    fi
    # If unowned existing file differs from staged file, preserve it!
    if [[ -z "${OLD_FILE_HASHES[$rel]+x}" ]]; then
      echo "Warning: Preserving pre-existing unowned file: $rel" >&2
      conflicts=$((conflicts + 1))
      continue
    fi
  fi

  mkdir -p -- "$(dirname -- "$dest")"
  mode="0644"
  [[ -x "$staged_file" ]] && mode="0755"
  tmp_dest="${dest}.fftmp.$$"
  PENDING_TMP_DEST="$tmp_dest"
  install -m "$mode" "$staged_file" "$tmp_dest"
  mv -f -- "$tmp_dest" "$dest"
  PENDING_TMP_DEST=""
  NEW_FILE_HASHES["$rel"]="$new_hash"
  installed_count=$((installed_count + 1))
done < <(find "$STAGE/out" -type f -print0 | LC_ALL=C sort -z)

# Build CSV strings for saved selections
join_csv() {
  local IFS=','
  echo "$*"
}

mf_tmp="$INSTALL_DIR/${MANIFEST_NAME}.tmp.$$"
PENDING_MF_TMP="$mf_tmp"
{
  echo "version=$VERSION"
  [[ -n "$DEFAULT_PRESET" ]] && echo "default_preset=$DEFAULT_PRESET"
  ((${#EXPLICIT_CONFIGS[@]} > 0)) && echo "configs=$(join_csv "${EXPLICIT_CONFIGS[@]}")"
  echo "all_stickers=$ALL_STICKERS"
  ((${#STICKER_IDS[@]} > 0)) && echo "stickers=$(join_csv "${STICKER_IDS[@]}")"
  ((${#ASCII_CATEGORIES[@]} > 0)) && echo "ascii_categories=$(join_csv "${ASCII_CATEGORIES[@]}")"
  ((${#ASCII_FILES[@]} > 0)) && echo "ascii_files=$(join_csv "${ASCII_FILES[@]}")"
  if ((${#NEW_FILE_HASHES[@]} > 0)); then
    for rel in "${!NEW_FILE_HASHES[@]}"; do
      printf 'file|%s|%s\n' "${NEW_FILE_HASHES[$rel]}" "$rel"
    done | LC_ALL=C sort -t'|' -k3
  fi
} > "$mf_tmp"
mv -f -- "$mf_tmp" "$INSTALL_DIR/$MANIFEST_NAME"
PENDING_MF_TMP=""

echo ""
echo "Installed FastFetch Atelier $VERSION into: $INSTALL_DIR"
echo "  Files written: $installed_count | Conflicts preserved: $conflicts"
echo "  Run:           \"$INSTALL_DIR/launch.sh\""
if ! $DIR_EXPLICIT && [[ -f "$LEGACY_INSTALL_DIR/$MANIFEST_NAME" ]]; then
  echo "  Note: Legacy installation detected at '$LEGACY_INSTALL_DIR' (left untouched)."
fi
if ! command -v fastfetch >/dev/null 2>&1; then
  echo "  Note: 'fastfetch' is not currently installed in PATH."
fi
