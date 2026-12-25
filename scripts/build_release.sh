#!/usr/bin/env bash
set -euo pipefail

# Build reproducible FastFetch Atelier release packages and validate exclusions,
# archive safety, license completeness, and SHA-256 checksums.

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd -P)"

VERSION="v1.0.0"
OUT_DIR=""
RUNTIME_STICKERS_DIR="$REPO_ROOT/dist/stickers-runtime-768"
INCLUDE_STICKERS=false
VALIDATE_ONLY=false
REPRO_MTIME="UTC 2026-01-01"

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Build reproducible release artifacts for FastFetch Atelier.

Options:
  --version <ver>                Release version tag (default: $VERSION)
  --out-dir <dir>                Output directory (default: dist/release/<ver>)
  --runtime-stickers-dir <dir>   Source runtime sticker dir (default: dist/stickers-runtime-768)
  --include-stickers             Also build sticker archive and individual PNGs (excluded by default)
  --validate-only                Validate an existing output directory without rebuilding
  -h, --help                     Show this help

Artifacts generated:
  fastfetch-atelier-core-<ver>.tar.gz                 Launcher, configs, LICENSE, and minimal runtime metadata
  fastfetch-atelier-ascii-pack-<ver>.tar.gz           ASCII/ANSI artworks, metadata, credits, licenses
  SHA256SUMS.txt                                      SHA-256 checksums for every release artifact

Optional (only with --include-stickers):
  fastfetch-atelier-stickers-runtime-768-<ver>.tar.gz Optimized 768px PNG stickers + runtime manifest
  sticker-<NNN>.png                                   Individual sticker PNGs matching the archive
  SHA256SUMS.txt                                      SHA-256 checksums for every release artifact
EOF
}

require_arg() {
  if [[ $# -lt 2 || -z "${2:-}" ]]; then
    echo "Error: Option '$1' requires an argument" >&2
    exit 1
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --version) require_arg "$@"; VERSION="$2"; shift 2 ;;
    --out-dir) require_arg "$@"; OUT_DIR="$2"; shift 2 ;;
    --runtime-stickers-dir) require_arg "$@"; RUNTIME_STICKERS_DIR="$2"; shift 2 ;;
    --include-stickers) INCLUDE_STICKERS=true; shift ;;
    --validate-only) VALIDATE_ONLY=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
done

if [[ ! "$VERSION" =~ ^[A-Za-z0-9._-]+$ ]]; then
  echo "Error: Invalid version string '$VERSION'" >&2
  exit 1
fi

if [[ -z "$OUT_DIR" ]]; then
  OUT_DIR="$REPO_ROOT/dist/release/$VERSION"
fi

# Verify required inputs exist before doing work
check_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "Error: Required tool '$1' not found" >&2
    exit 1
  }
}
check_cmd tar
check_cmd gzip
check_cmd sha256sum
check_cmd find
check_cmd sort
check_cmd python3

read_manifest_count() {
  local manifest_path="$1" key="$2"
  local count
  if ! count="$(python3 - "$manifest_path" "$key" <<'PY'
import json, sys

path, key = sys.argv[1], sys.argv[2]
try:
    with open(path, encoding="utf-8") as fh:
        data = json.load(fh)
except (OSError, json.JSONDecodeError) as exc:
    print(f"Error: Failed to read manifest '{path}': {exc}", file=sys.stderr)
    sys.exit(1)

items = data.get(key) if isinstance(data, dict) else None
if not isinstance(items, list):
    print(f"Error: Manifest '{path}' missing list field '{key}'", file=sys.stderr)
    sys.exit(1)
if len(items) == 0:
    print(f"Error: Manifest '{path}' field '{key}' count must be > 0", file=sys.stderr)
    sys.exit(1)
print(len(items))
PY
  )"; then
    exit 1
  fi
  printf '%s\n' "$count"
}

EXPECTED_ASCII="$(read_manifest_count "$REPO_ROOT/ascii.json" "ascii")"
EXPECTED_STICKERS=0
if $INCLUDE_STICKERS; then
  EXPECTED_STICKERS="$(read_manifest_count "$REPO_ROOT/stickers.json" "stickers")"
fi

# Produce a deterministic .tar.gz from a staging directory (no leading "./")
make_repro_tar() {
  local stage_dir="$1" archive_path="$2"
  local -a entries=()
  local entry
  while IFS= read -r -d '' entry; do
    entries+=("${entry#./}")
  done < <(cd -- "$stage_dir" && find . -mindepth 1 -maxdepth 1 -print0 | LC_ALL=C sort -z)

  if ((${#entries[@]} == 0)); then
    echo "Error: Refusing to build empty archive $archive_path" >&2
    exit 1
  fi

  local tmp_archive="${archive_path}.tmp.$$"
  (
    cd -- "$stage_dir"
    LC_ALL=C tar \
      --sort=name \
      --mtime="$REPRO_MTIME" \
      --owner=0 \
      --group=0 \
      --numeric-owner \
      --format=gnu \
      -cf - "${entries[@]}"
  ) | gzip -n -9 > "$tmp_archive"
  mv -f -- "$tmp_archive" "$archive_path"
}

check_archive_paths_safe() {
  local archive="$1"
  local listing line mode entry

  if ! listing="$(tar -tvzf "$archive" 2>&1)"; then
    echo "Validation FAILED: unreadable archive $(basename "$archive")" >&2
    exit 1
  fi
  while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    mode="${line:0:1}"
    if [[ "$mode" != "-" && "$mode" != "d" ]]; then
      echo "Validation FAILED: non-regular entry (type '$mode') in $(basename "$archive"): $line" >&2
      exit 1
    fi
  done <<< "$listing"

  while IFS= read -r entry; do
    if [[ -z "$entry" ]]; then
      continue
    fi
    if [[ "$entry" == /* ]]; then
      echo "Validation FAILED: absolute path '$entry' in $(basename "$archive")" >&2
      exit 1
    fi
    if [[ "$entry" == ".." || "$entry" == ../* || "$entry" == */../* || "$entry" == */.. ]]; then
      echo "Validation FAILED: traversal path '$entry' in $(basename "$archive")" >&2
      exit 1
    fi
    case "$entry" in
      index.html|styles.css|app.js|README.md|assets/screenshots/*|assets/thumbnails/*|assets/ascii-originals/*|scripts/*|.github/*|build-report.json|configs/live/*|*.webp)
        echo "Validation FAILED: forbidden entry '$entry' in $(basename "$archive")" >&2
        exit 1
        ;;
    esac
  done < <(tar --quoting-style=escape -tzf "$archive")
}

CORE_TAR="fastfetch-atelier-core-${VERSION}.tar.gz"
STICKERS_TAR="fastfetch-atelier-stickers-runtime-768-${VERSION}.tar.gz"
ASCII_TAR="fastfetch-atelier-ascii-pack-${VERSION}.tar.gz"
SUMS_FILE="SHA256SUMS.txt"

if ! $VALIDATE_ONLY; then
  # Verify required source files
  for req in \
    "$REPO_ROOT/LICENSE" \
    "$REPO_ROOT/launch.sh" \
    "$REPO_ROOT/config.jsonc" \
    "$REPO_ROOT/startup.jsonc" \
    "$REPO_ROOT/configs.json" \
    "$REPO_ROOT/ascii.json" \
    "$REPO_ROOT/assets/ascii/metadata.json" \
    "$REPO_ROOT/assets/ascii/CREDITS.md" \
    "$REPO_ROOT/assets/ascii/licenses/MIT-fastfetch.txt" \
    "$REPO_ROOT/assets/ascii/licenses/GPL-3.0-NNBnh.txt" \
    "$REPO_ROOT/assets/ascii/licenses/FAL-1.3.txt"
  do
    [[ -f "$req" ]] || { echo "Error: Missing required input: $req" >&2; exit 1; }
  done
  if $INCLUDE_STICKERS; then
    [[ -f "$RUNTIME_STICKERS_DIR/stickers.json" ]] || {
      echo "Error: Missing required input: $RUNTIME_STICKERS_DIR/stickers.json" >&2
      exit 1
    }
    [[ -d "$RUNTIME_STICKERS_DIR/images" ]] || {
      echo "Error: Missing runtime sticker dir: $RUNTIME_STICKERS_DIR/images" >&2
      exit 1
    }
  fi

  # Clean target output dir safely inside a staging workspace first
  STAGE="$(mktemp -d -t ff-release-XXXXXX)"
  trap 'rm -rf "$STAGE"' EXIT

  # Build directly into OUT_DIR after cleaning previous matching artifacts
  mkdir -p -- "$OUT_DIR"

  # 1. Core package
  echo "Building $CORE_TAR..."
  CORE_STAGE="$STAGE/core"
  mkdir -p "$CORE_STAGE/configs"
  install -m 0644 "$REPO_ROOT/LICENSE" "$CORE_STAGE/LICENSE"
  install -m 0755 "$REPO_ROOT/launch.sh" "$CORE_STAGE/launch.sh"
  install -m 0644 "$REPO_ROOT/config.jsonc" "$CORE_STAGE/config.jsonc"
  install -m 0644 "$REPO_ROOT/startup.jsonc" "$CORE_STAGE/startup.jsonc"
  install -m 0644 "$REPO_ROOT/configs.json" "$CORE_STAGE/configs.json"
  for cfg in "$REPO_ROOT/configs/"*.jsonc; do
    [[ -f "$cfg" ]] || continue
    install -m 0644 "$cfg" "$CORE_STAGE/configs/$(basename "$cfg")"
  done
  make_repro_tar "$CORE_STAGE" "$OUT_DIR/$CORE_TAR"

  # 2. Optional runtime sticker package + individual sticker assets
  rm -f -- "$OUT_DIR/$STICKERS_TAR" "$OUT_DIR"/sticker-*.png
  if $INCLUDE_STICKERS; then
    echo "Building $STICKERS_TAR and individual sticker-*.png assets..."
    STICKERS_STAGE="$STAGE/stickers"
    mkdir -p "$STICKERS_STAGE/images"
    install -m 0644 "$RUNTIME_STICKERS_DIR/stickers.json" "$STICKERS_STAGE/stickers.json"
    sticker_count=0
    for img in "$RUNTIME_STICKERS_DIR/images/"*.png; do
      [[ -f "$img" ]] || continue
      base="$(basename "$img")"
      install -m 0644 "$img" "$STICKERS_STAGE/images/$base"
      install -m 0644 "$img" "$OUT_DIR/sticker-$base"
      sticker_count=$((sticker_count + 1))
    done
    if ((sticker_count != EXPECTED_STICKERS)); then
      echo "Error: Expected $EXPECTED_STICKERS runtime stickers, found $sticker_count" >&2
      exit 1
    fi
    make_repro_tar "$STICKERS_STAGE" "$OUT_DIR/$STICKERS_TAR"
  fi

  # 3. ASCII/ANSI artwork package
  echo "Building $ASCII_TAR..."
  ASCII_STAGE="$STAGE/ascii"
  mkdir -p "$ASCII_STAGE/assets/ascii/licenses"
  install -m 0644 "$REPO_ROOT/ascii.json" "$ASCII_STAGE/ascii.json"
  install -m 0644 "$REPO_ROOT/assets/ascii/metadata.json" "$ASCII_STAGE/assets/ascii/metadata.json"
  install -m 0644 "$REPO_ROOT/assets/ascii/CREDITS.md" "$ASCII_STAGE/assets/ascii/CREDITS.md"
  for lic in "$REPO_ROOT/assets/ascii/licenses/"*; do
    [[ -f "$lic" ]] || continue
    install -m 0644 "$lic" "$ASCII_STAGE/assets/ascii/licenses/$(basename "$lic")"
  done
  ascii_count=0
  while IFS= read -r -d '' art; do
    rel="${art#"$REPO_ROOT/assets/ascii/"}"
    dest="$ASCII_STAGE/assets/ascii/$rel"
    mkdir -p -- "$(dirname -- "$dest")"
    install -m 0644 "$art" "$dest"
    ascii_count=$((ascii_count + 1))
  done < <(
    find "$REPO_ROOT/assets/ascii" \
      -mindepth 2 -type f \
      ! -path "$REPO_ROOT/assets/ascii/licenses/*" \
      \( -iname '*.txt' -o -iname '*.ans' -o -iname '*.ansi' -o -iname '*.asc' \) \
      -print0 | LC_ALL=C sort -z
  )
  if ((ascii_count != EXPECTED_ASCII)); then
    echo "Error: Expected $EXPECTED_ASCII ASCII/ANSI artworks, found $ascii_count" >&2
    exit 1
  fi
  make_repro_tar "$ASCII_STAGE" "$OUT_DIR/$ASCII_TAR"

  # 4. SHA256SUMS.txt covering every built release artifact
  echo "Generating $SUMS_FILE..."
  (
    cd -- "$OUT_DIR"
    if $INCLUDE_STICKERS; then
      LC_ALL=C sha256sum "$CORE_TAR" "$STICKERS_TAR" "$ASCII_TAR" sticker-*.png | LC_ALL=C sort -k2
    else
      LC_ALL=C sha256sum "$CORE_TAR" "$ASCII_TAR" | LC_ALL=C sort -k2
    fi
  ) > "$OUT_DIR/$SUMS_FILE"
fi

# --- Validation ---
echo "Validating release artifacts in $OUT_DIR..."
required_artifacts=("$CORE_TAR" "$ASCII_TAR" "$SUMS_FILE")
if $INCLUDE_STICKERS; then
  required_artifacts+=("$STICKERS_TAR")
fi
for req in "${required_artifacts[@]}"; do
  [[ -f "$OUT_DIR/$req" ]] || { echo "Validation FAILED: missing $OUT_DIR/$req" >&2; exit 1; }
done

check_archive_paths_safe "$OUT_DIR/$CORE_TAR"
check_archive_paths_safe "$OUT_DIR/$ASCII_TAR"
if $INCLUDE_STICKERS; then
  check_archive_paths_safe "$OUT_DIR/$STICKERS_TAR"
else
  if [[ -e "$OUT_DIR/$STICKERS_TAR" ]]; then
    echo "Validation FAILED: unexpected sticker archive $OUT_DIR/$STICKERS_TAR (use --include-stickers)" >&2
    exit 1
  fi
  stray_stickers="$(find "$OUT_DIR" -maxdepth 1 -type f -name 'sticker-*.png' | wc -l)"
  if ((stray_stickers > 0)); then
    echo "Validation FAILED: found $stray_stickers unexpected sticker-*.png file(s) (use --include-stickers)" >&2
    exit 1
  fi
fi

# Verify checksums
(cd -- "$OUT_DIR" && sha256sum -c --quiet "$SUMS_FILE")
echo "  PASS: SHA256SUMS.txt verified"

# Safe extraction & structural checks
VSTAGE="$(mktemp -d -t ff-validate-XXXXXX)"
trap 'rm -rf "${STAGE:-}" "$VSTAGE"' EXIT

mkdir -p "$VSTAGE/core" "$VSTAGE/ascii"
tar -xzf "$OUT_DIR/$CORE_TAR" -C "$VSTAGE/core"
tar -xzf "$OUT_DIR/$ASCII_TAR" -C "$VSTAGE/ascii"
if $INCLUDE_STICKERS; then
  mkdir -p "$VSTAGE/stickers"
  tar -xzf "$OUT_DIR/$STICKERS_TAR" -C "$VSTAGE/stickers"
fi

# Core checks
for f in LICENSE launch.sh config.jsonc startup.jsonc configs.json configs/minimal.jsonc configs/detailed.jsonc configs/ascii.jsonc configs/cyberpunk.jsonc; do
  [[ -f "$VSTAGE/core/$f" ]] || { echo "Validation FAILED: core missing $f" >&2; exit 1; }
done
[[ -x "$VSTAGE/core/launch.sh" ]] || { echo "Validation FAILED: launch.sh not executable in core" >&2; exit 1; }
core_files="$(find "$VSTAGE/core" -type f | wc -l)"
((core_files == 9)) || { echo "Validation FAILED: expected 9 core files, got $core_files" >&2; exit 1; }
echo "  PASS: core archive ($core_files files, incl. LICENSE; no website/images/scripts)"

indiv_count=0
if $INCLUDE_STICKERS; then
  # Stickers checks + byte-identical comparison with individual sticker-*.png
  stk_count="$(find "$VSTAGE/stickers/images" -maxdepth 1 -type f -name '*.png' | wc -l)"
  ((stk_count == EXPECTED_STICKERS)) || { echo "Validation FAILED: expected $EXPECTED_STICKERS stickers in archive, got $stk_count" >&2; exit 1; }
  [[ -f "$VSTAGE/stickers/stickers.json" ]] || { echo "Validation FAILED: stickers.json missing" >&2; exit 1; }
  indiv_count="$(find "$OUT_DIR" -maxdepth 1 -type f -name 'sticker-*.png' | wc -l)"
  ((indiv_count == EXPECTED_STICKERS)) || { echo "Validation FAILED: expected $EXPECTED_STICKERS individual PNGs, got $indiv_count" >&2; exit 1; }

  # Compare SHA-256 of every archived PNG against individual sticker-<NNN>.png
  arch_hashes="$(cd -- "$VSTAGE/stickers/images" && LC_ALL=C sha256sum -- *.png | awk '{print $1 "  sticker-" $2}' | LC_ALL=C sort -k2)"
  indiv_hashes="$(cd -- "$OUT_DIR" && LC_ALL=C sha256sum sticker-*.png | LC_ALL=C sort -k2)"
  if [[ "$arch_hashes" != "$indiv_hashes" ]]; then
    echo "Validation FAILED: individual sticker-*.png files differ from archive contents" >&2
    exit 1
  fi
  echo "  PASS: stickers archive ($stk_count PNGs) matches all $indiv_count individual sticker-*.png byte-for-byte"
else
  echo "  PASS: sticker assets excluded (default)"
fi

# ASCII checks
asc_art_count="$(find "$VSTAGE/ascii/assets/ascii" -mindepth 2 -type f ! -path '*/licenses/*' | wc -l)"
((asc_art_count == EXPECTED_ASCII)) || { echo "Validation FAILED: expected $EXPECTED_ASCII ASCII artworks, got $asc_art_count" >&2; exit 1; }
for f in ascii.json assets/ascii/metadata.json assets/ascii/CREDITS.md assets/ascii/licenses/MIT-fastfetch.txt assets/ascii/licenses/GPL-3.0-NNBnh.txt assets/ascii/licenses/FAL-1.3.txt; do
  [[ -f "$VSTAGE/ascii/$f" ]] || { echo "Validation FAILED: ascii pack missing $f" >&2; exit 1; }
done
echo "  PASS: ascii archive ($asc_art_count artworks + metadata, CREDITS.md, 3 licenses)"

# Report exact measured sizes
core_bytes="$(stat -c %s "$OUT_DIR/$CORE_TAR")"
asc_bytes="$(stat -c %s "$OUT_DIR/$ASCII_TAR")"
sums_bytes="$(stat -c %s "$OUT_DIR/$SUMS_FILE")"

echo ""
echo "=== Release Artifact Sizes ($VERSION) ==="
printf '  %-38s %12s bytes  (%s)\n' "$CORE_TAR" "$core_bytes" "$(numfmt --to=iec-i --suffix=B "$core_bytes")"
if $INCLUDE_STICKERS; then
  stk_bytes="$(stat -c %s "$OUT_DIR/$STICKERS_TAR")"
  printf '  %-38s %12s bytes  (%s)\n' "$STICKERS_TAR" "$stk_bytes" "$(numfmt --to=iec-i --suffix=B "$stk_bytes")"
fi
printf '  %-38s %12s bytes  (%s)\n' "$ASCII_TAR" "$asc_bytes" "$(numfmt --to=iec-i --suffix=B "$asc_bytes")"
printf '  %-38s %12s bytes  (%s)\n' "$SUMS_FILE" "$sums_bytes" "$(numfmt --to=iec-i --suffix=B "$sums_bytes")"
echo "  Individual sticker-*.png count: $indiv_count"
