#!/usr/bin/env bash
set -euo pipefail

# End-to-end test for install.sh against artifacts built by scripts/build_release.sh
# and served over a local HTTP server (loopback, ephemeral port).
#
# Covers:
#   1. Building & validating release artifacts via scripts/build_release.sh
#   2. Fresh install (core + preset + individual stickers + ASCII category)
#   3. Fresh install with --all-stickers (full sticker tarball + runtime manifest)
#   4. Update with a locally edited tracked file (must be preserved) and unowned files
#   5. Checksum mismatch on core tarball and individual sticker (must fail cleanly)
#   6. Uninstall (tracked files removed, unowned user files survive)

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd -P)"
INSTALLER="$REPO_ROOT/install.sh"
BUILDER="$REPO_ROOT/scripts/build_release.sh"
TEST_VERSION="v1.0.0-e2e"

PASS=0
FAIL=0

ok() {
  PASS=$((PASS + 1))
  echo "  PASS: $1"
}

bad() {
  FAIL=$((FAIL + 1))
  echo "  FAIL: $1" >&2
}

for tool in bash python3 tar sha256sum find sort; do
  command -v "$tool" >/dev/null 2>&1 || {
    echo "Error: Required tool '$tool' not found" >&2
    exit 1
  }
done
if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
  echo "Error: Either 'curl' or 'wget' is required" >&2
  exit 1
fi

TMP="$(mktemp -d -t ff-e2e-XXXXXX)"
SERVER_PID=""
BAD_SERVER_PID=""

cleanup() {
  if [[ -n "$SERVER_PID" ]]; then
    kill "$SERVER_PID" 2>/dev/null || true
    wait "$SERVER_PID" 2>/dev/null || true
  fi
  if [[ -n "$BAD_SERVER_PID" ]]; then
    kill "$BAD_SERVER_PID" 2>/dev/null || true
    wait "$BAD_SERVER_PID" 2>/dev/null || true
  fi
  rm -rf "$TMP"
}
trap cleanup EXIT

start_http_server() {
  local serve_dir="$1" port_file="$2" pid_var="$3"
  python3 - "$serve_dir" "$port_file" <<'PY' &
import functools
import http.server
import socketserver
import sys

serve_dir, port_file = sys.argv[1], sys.argv[2]

class QuietHandler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, format, *args):
        pass

handler = functools.partial(QuietHandler, directory=serve_dir)
with socketserver.TCPServer(("127.0.0.1", 0), handler) as httpd:
    port = httpd.server_address[1]
    with open(port_file, "w", encoding="utf-8") as fh:
        fh.write(str(port))
    httpd.serve_forever()
PY
  local pid=$!
  printf -v "$pid_var" '%s' "$pid"

  for _ in $(seq 1 50); do
    if [[ -s "$port_file" ]]; then
      return 0
    fi
    if ! kill -0 "$pid" 2>/dev/null; then
      echo "Error: Local HTTP server exited prematurely for $serve_dir" >&2
      exit 1
    fi
    sleep 0.1
  done
  echo "Error: Timed out waiting for local HTTP server for $serve_dir" >&2
  exit 1
}

echo "=== 1. Build Release Artifacts ==="
EXPECTED_STICKERS="$(python3 -c 'import json, sys; print(len(json.load(open(sys.argv[1], encoding="utf-8"))["stickers"]))' "$REPO_ROOT/stickers.json")"
RELEASE_DIR="$TMP/release/$TEST_VERSION"
RUNTIME_DIR="$REPO_ROOT/dist/stickers-runtime-768"
if [[ -f "$RUNTIME_DIR/stickers.json" && -d "$RUNTIME_DIR/images" ]]; then
  echo "  Using existing runtime stickers dir: $RUNTIME_DIR"
else
  RUNTIME_DIR="$TMP/runtime-stickers-fixture"
  echo "  dist/stickers-runtime-768 absent; generating $EXPECTED_STICKERS deterministic 1x1 PNG fixtures"
  python3 - "$REPO_ROOT" "$RUNTIME_DIR" <<'PY'
import json
import pathlib
import struct
import sys
import zlib

root = pathlib.Path(sys.argv[1])
out_dir = pathlib.Path(sys.argv[2])
manifest = json.loads((root / "stickers.json").read_text(encoding="utf-8"))
img_dir = out_dir / "images"
img_dir.mkdir(parents=True, exist_ok=True)

def chunk(ctype: bytes, data: bytes) -> bytes:
    return (
        struct.pack(">I", len(data))
        + ctype
        + data
        + struct.pack(">I", zlib.crc32(ctype + data) & 0xFFFFFFFF)
    )

runtime_entries = []
for idx, entry in enumerate(manifest["stickers"]):
    name = entry["name"]
    r, g, b = idx & 0xFF, (idx >> 8) & 0xFF, (idx * 37) & 0xFF
    raw = b"\x00" + bytes((r, g, b))
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw))
        + chunk(b"IEND", b"")
    )
    (img_dir / name).write_bytes(png)
    runtime_entries.append(
        {
            "name": name,
            "path": f"images/{name}",
            "size": len(png),
            "width": 1,
            "height": 1,
            "actualFormat": "PNG",
            "active": False,
        }
    )

out_manifest = {
    "directory": "images",
    "maxDimension": 768,
    "count": len(runtime_entries),
    "stickers": runtime_entries,
}
(out_dir / "stickers.json").write_text(json.dumps(out_manifest, indent=2) + "\n", encoding="utf-8")
PY
fi

bash "$BUILDER" \
  --version "$TEST_VERSION" \
  --out-dir "$RELEASE_DIR" \
  --include-stickers \
  --runtime-stickers-dir "$RUNTIME_DIR" >/dev/null
ok "scripts/build_release.sh --include-stickers built and validated $TEST_VERSION"

PORT_FILE="$TMP/good.port"
start_http_server "$RELEASE_DIR" "$PORT_FILE" SERVER_PID
PORT="$(<"$PORT_FILE")"
BASE_URL="http://127.0.0.1:${PORT}"

# Isolated HOME and XDG dirs so host user config/state is never touched
TEST_HOME="$TMP/home"
TEST_CONFIG="$TMP/xdg-config"
TEST_STATE="$TMP/xdg-state"
mkdir -p "$TEST_HOME" "$TEST_CONFIG" "$TEST_STATE"
RUN_ENV=(env "HOME=$TEST_HOME" "XDG_CONFIG_HOME=$TEST_CONFIG" "XDG_STATE_HOME=$TEST_STATE")

echo "=== 2. Fresh Install (selective) ==="
INSTALL_DIR="$TMP/install-selective"
"${RUN_ENV[@]}" bash "$INSTALLER" \
  --version "$TEST_VERSION" \
  --base-url "$BASE_URL" \
  --dir "$INSTALL_DIR" \
  --config minimal \
  --stickers 253,260 \
  --ascii-category logos >/dev/null

if [[ -x "$INSTALL_DIR/launch.sh" \
  && -f "$INSTALL_DIR/LICENSE" \
  && -f "$INSTALL_DIR/.installed-manifest" \
  && -f "$INSTALL_DIR/.default-config" \
  && -f "$INSTALL_DIR/configs/minimal.jsonc" \
  && -f "$INSTALL_DIR/images/253.png" \
  && -f "$INSTALL_DIR/images/260.png" \
  && -f "$INSTALL_DIR/assets/ascii/CREDITS.md" \
  && -f "$INSTALL_DIR/assets/ascii/licenses/MIT-fastfetch.txt" \
  && -f "$INSTALL_DIR/assets/ascii/licenses/GPL-3.0-NNBnh.txt" \
  && -f "$INSTALL_DIR/assets/ascii/licenses/FAL-1.3.txt" ]]; then
  ok "fresh selective install created expected files and licenses"
else
  bad "fresh selective install missing expected files"
fi

if [[ "$(<"$INSTALL_DIR/.default-config")" == "minimal" ]]; then
  ok ".default-config set to minimal"
else
  bad ".default-config unexpected value: $(cat "$INSTALL_DIR/.default-config" 2>/dev/null || true)"
fi

if cmp -s "$RELEASE_DIR/sticker-253.png" "$INSTALL_DIR/images/253.png" \
  && cmp -s "$RELEASE_DIR/sticker-260.png" "$INSTALL_DIR/images/260.png"; then
  ok "installed individual stickers match release PNGs byte-for-byte"
else
  bad "installed individual stickers differ from release PNGs"
fi

if dry_out="$("${RUN_ENV[@]}" "$INSTALL_DIR/launch.sh" --dry-run)"; then
  if [[ "$dry_out" == *"minimal.jsonc"* && "$dry_out" == *"images/253.png"* ]]; then
    ok "installed launch.sh --dry-run selects saved preset and sticker"
  else
    bad "installed launch.sh --dry-run unexpected output: $dry_out"
  fi
else
  bad "installed launch.sh --dry-run exited non-zero"
fi

echo "=== 3. Fresh Install (--all-stickers) ==="
ALL_DIR="$TMP/install-all"
"${RUN_ENV[@]}" bash "$INSTALLER" \
  --version "$TEST_VERSION" \
  --base-url "$BASE_URL" \
  --dir "$ALL_DIR" \
  --config minimal \
  --all-stickers >/dev/null

installed_png_count="$(find "$ALL_DIR/images" -maxdepth 1 -type f -name '*.png' | wc -l)"
if ((installed_png_count == EXPECTED_STICKERS)) && [[ -f "$ALL_DIR/stickers.json" ]]; then
  ok "--all-stickers installed $EXPECTED_STICKERS PNGs and runtime stickers.json"
else
  bad "--all-stickers installed $installed_png_count PNGs (expected $EXPECTED_STICKERS)"
fi

echo "=== 4. Update with Locally Edited File & Unowned Files ==="
EDITED_MARKER="// user-local-edit-must-survive"
printf '\n%s\n' "$EDITED_MARKER" >> "$INSTALL_DIR/configs/minimal.jsonc"
EDITED_SHA="$(sha256sum "$INSTALL_DIR/configs/minimal.jsonc" | awk '{print $1}')"

UNOWNED_ROOT="$INSTALL_DIR/user-notes.txt"
UNOWNED_CFG="$INSTALL_DIR/configs/my-custom.jsonc"
printf 'keep-root-file\n' > "$UNOWNED_ROOT"
printf '{"modules":["os"]}\n' > "$UNOWNED_CFG"

# Also add sticker 572 during update so update both writes a new file and preserves the edit
update_err="$TMP/update.err"
"${RUN_ENV[@]}" bash "$INSTALLER" \
  --update \
  --version "$TEST_VERSION" \
  --base-url "$BASE_URL" \
  --dir "$INSTALL_DIR" \
  --stickers 253,260,572 \
  >/dev/null 2>"$update_err"

post_sha="$(sha256sum "$INSTALL_DIR/configs/minimal.jsonc" | awk '{print $1}')"
if [[ "$post_sha" == "$EDITED_SHA" ]] && grep -q "Preserving locally modified file: configs/minimal.jsonc" "$update_err"; then
  ok "--update preserved locally edited configs/minimal.jsonc with warning"
else
  bad "--update did not preserve locally edited file (stderr: $(cat "$update_err"))"
fi

if [[ -f "$INSTALL_DIR/images/572.png" ]]; then
  ok "--update installed newly requested sticker 572.png"
else
  bad "--update failed to install sticker 572.png"
fi

if [[ -f "$UNOWNED_ROOT" && "$(<"$UNOWNED_ROOT")" == "keep-root-file" \
  && -f "$UNOWNED_CFG" && "$(<"$UNOWNED_CFG")" == '{"modules":["os"]}' ]]; then
  ok "--update left unowned user files untouched"
else
  bad "--update modified or removed unowned user files"
fi

echo "=== 5. Checksum Mismatch (must fail) ==="
BAD_RELEASE="$TMP/bad-release"
cp -R "$RELEASE_DIR" "$BAD_RELEASE"
# Corrupt core tarball and individual sticker 253 without updating SHA256SUMS.txt
printf 'corrupt' >> "$BAD_RELEASE/fastfetch-atelier-core-${TEST_VERSION}.tar.gz"
printf 'corrupt' >> "$BAD_RELEASE/sticker-253.png"

BAD_PORT_FILE="$TMP/bad.port"
start_http_server "$BAD_RELEASE" "$BAD_PORT_FILE" BAD_SERVER_PID
BAD_PORT="$(<"$BAD_PORT_FILE")"
BAD_URL="http://127.0.0.1:${BAD_PORT}"

BAD_CORE_DIR="$TMP/install-bad-core"
if "${RUN_ENV[@]}" bash "$INSTALLER" \
  --version "$TEST_VERSION" \
  --base-url "$BAD_URL" \
  --dir "$BAD_CORE_DIR" \
  >/dev/null 2>"$TMP/bad-core.err"; then
  bad "corrupt core archive should have failed SHA-256 check"
else
  if grep -q "SHA-256 verification FAILED" "$TMP/bad-core.err" && [[ ! -e "$BAD_CORE_DIR" ]]; then
    ok "corrupt core archive rejected before extraction"
  else
    bad "unexpected core mismatch behavior: $(cat "$TMP/bad-core.err")"
  fi
fi

# Restore valid core tarball so we isolate the individual sticker checksum failure
cp "$RELEASE_DIR/fastfetch-atelier-core-${TEST_VERSION}.tar.gz" "$BAD_RELEASE/fastfetch-atelier-core-${TEST_VERSION}.tar.gz"
BAD_STK_DIR="$TMP/install-bad-sticker"
if "${RUN_ENV[@]}" bash "$INSTALLER" \
  --version "$TEST_VERSION" \
  --base-url "$BAD_URL" \
  --dir "$BAD_STK_DIR" \
  --config minimal \
  --stickers 253 \
  >/dev/null 2>"$TMP/bad-stk.err"; then
  bad "corrupt sticker should have failed SHA-256 check"
else
  if grep -q "SHA-256 verification FAILED for 'sticker-253.png'" "$TMP/bad-stk.err" && [[ ! -e "$BAD_STK_DIR" ]]; then
    ok "corrupt individual sticker rejected before install"
  else
    bad "unexpected sticker mismatch behavior: $(cat "$TMP/bad-stk.err")"
  fi
fi

echo "=== 6. Uninstall (unowned files survive) ==="
uninstall_err="$TMP/uninstall.err"
"${RUN_ENV[@]}" bash "$INSTALLER" --uninstall --dir "$INSTALL_DIR" >/dev/null 2>"$uninstall_err"

if grep -q "Warning: Removing locally modified file: configs/minimal.jsonc" "$uninstall_err"; then
  ok "--uninstall warns when removing locally modified tracked file"
else
  bad "--uninstall silently removed locally modified file (stderr: $(cat "$uninstall_err"))"
fi

if [[ ! -e "$INSTALL_DIR/launch.sh" \
  && ! -e "$INSTALL_DIR/.installed-manifest" \
  && ! -e "$INSTALL_DIR/images/253.png" \
  && ! -e "$INSTALL_DIR/images/572.png" \
  && ! -e "$INSTALL_DIR/assets/ascii/CREDITS.md" \
  && ! -e "$INSTALL_DIR/configs/minimal.jsonc" ]]; then
  ok "--uninstall removed tracked files and manifest"
else
  bad "--uninstall left tracked files behind"
fi

if [[ -f "$UNOWNED_ROOT" && "$(<"$UNOWNED_ROOT")" == "keep-root-file" \
  && -f "$UNOWNED_CFG" && "$(<"$UNOWNED_CFG")" == '{"modules":["os"]}' ]]; then
  ok "--uninstall preserved unowned user files"
else
  bad "--uninstall removed or damaged unowned user files"
fi

echo "=== 7. Regression Tests ==="
SYM_INST="$TMP/sym-install"
OUT_TARGET="$TMP/outside-target"
mkdir -p "$OUT_TARGET"
"${RUN_ENV[@]}" bash "$INSTALLER" \
  --version "$TEST_VERSION" \
  --base-url "$BASE_URL" \
  --dir "$SYM_INST" \
  --config minimal >/dev/null
rm -rf "$SYM_INST/configs"
ln -s "$OUT_TARGET" "$SYM_INST/configs"
if "${RUN_ENV[@]}" bash "$INSTALLER" \
  --version "$TEST_VERSION" \
  --base-url "$BASE_URL" \
  --dir "$SYM_INST" \
  --config detailed \
  >/dev/null 2>"$TMP/sym.err"; then
  bad "symlinked subdirectory should have been rejected"
else
  if [[ ! -e "$OUT_TARGET/detailed.jsonc" ]] && grep -q "symlinked directory" "$TMP/sym.err"; then
    ok "blocked symlinked subdirectory write outside --dir"
  else
    bad "unexpected symlinked subdirectory failure: $(cat "$TMP/sym.err")"
  fi
fi

# Regression 2: missing realpath must abort --uninstall without deleting manifest
NOREAL_BIN="$TMP/noreal-bin"
mkdir -p "$NOREAL_BIN"
for tool in bash tar gzip sha256sum awk grep mktemp find sort curl dirname basename mv rm install rmdir cut mkdir; do
  tp="$(command -v "$tool" || true)"
  if [[ -n "$tp" ]]; then ln -s "$tp" "$NOREAL_BIN/$tool"; fi
done
NOREAL_DIR="$TMP/noreal-uninstall"
cp -R "$ALL_DIR" "$NOREAL_DIR"
if env -i "PATH=$NOREAL_BIN" "HOME=$TEST_HOME" "XDG_CONFIG_HOME=$TEST_CONFIG" "XDG_STATE_HOME=$TEST_STATE" \
  bash "$INSTALLER" --uninstall --dir "$NOREAL_DIR" \
  >/dev/null 2>"$TMP/noreal-uninst.err"; then
  bad "--uninstall without realpath should have failed"
elif [[ -f "$NOREAL_DIR/.installed-manifest" && -f "$NOREAL_DIR/launch.sh" ]]; then
  ok "--uninstall without realpath aborts and keeps manifest and files"
else
  bad "--uninstall without realpath damaged install (manifest/launch.sh missing)"
fi

# Regression 3: missing realpath must not bypass ~/.config/fastfetch guard, and subdirectories are blocked
mkdir -p "$TEST_CONFIG/fastfetch"
if env -i "PATH=$NOREAL_BIN" "HOME=$TEST_HOME" "XDG_CONFIG_HOME=$TEST_CONFIG" "XDG_STATE_HOME=$TEST_STATE" \
  bash "$INSTALLER" --dry-run --dir "$TEST_CONFIG/fastfetch/" \
  >/dev/null 2>"$TMP/noreal-guard.err"; then
  bad "missing realpath should not bypass ~/.config/fastfetch guard"
else
  ok "missing realpath blocked before ~/.config/fastfetch guard"
fi

if "${RUN_ENV[@]}" bash "$INSTALLER" --dry-run --dir "$TEST_CONFIG/fastfetch/sub" \
  >/dev/null 2>"$TMP/subdir-guard.err"; then
  bad "subdirectory of ~/.config/fastfetch should be blocked"
elif grep -q "Refusing to install" "$TMP/subdir-guard.err"; then
  ok "blocked install into subdirectory of ~/.config/fastfetch"
else
  bad "unexpected ~/.config/fastfetch subdir error: $(cat "$TMP/subdir-guard.err")"
fi

# Regression 7: required tools (e.g. install, gzip) must be checked up front
NOINST_BIN="$TMP/noinst-bin"
mkdir -p "$NOINST_BIN"
for tool in bash tar gzip sha256sum awk grep mktemp find sort curl dirname basename mv rm realpath rmdir cut mkdir; do
  tp="$(command -v "$tool" || true)"
  if [[ -n "$tp" ]]; then ln -s "$tp" "$NOINST_BIN/$tool"; fi
done
if env -i "PATH=$NOINST_BIN" "HOME=$TEST_HOME" "XDG_CONFIG_HOME=$TEST_CONFIG" "XDG_STATE_HOME=$TEST_STATE" \
  bash "$INSTALLER" --version "$TEST_VERSION" --base-url "$BASE_URL" --dir "$TMP/noinst-dir" \
  >/dev/null 2>"$TMP/noinst.err"; then
  bad "missing install command should fail"
elif grep -q "Required tool 'install' not found" "$TMP/noinst.err"; then
  ok "missing install command rejected up front"
else
  bad "missing install command failed late: $(cat "$TMP/noinst.err")"
fi

# Regression 6: archive entry containing newline must be rejected by validate_archive_safe
NL_RELEASE="$TMP/nl-release"
cp -R "$RELEASE_DIR" "$NL_RELEASE"
python3 - "$NL_RELEASE/fastfetch-atelier-core-${TEST_VERSION}.tar.gz" <<'PY'
import io, sys, tarfile
with tarfile.open(sys.argv[1], "w:gz") as tf:
    info = tarfile.TarInfo(name="safe\nevil.txt")
    info.size = 4
    tf.addfile(info, io.BytesIO(b"evil"))
PY
(cd -- "$NL_RELEASE" && sha256sum -- "fastfetch-atelier-core-${TEST_VERSION}.tar.gz" "fastfetch-atelier-stickers-runtime-768-${TEST_VERSION}.tar.gz" "fastfetch-atelier-ascii-pack-${TEST_VERSION}.tar.gz" sticker-*.png | LC_ALL=C sort -k2) > "$NL_RELEASE/SHA256SUMS.txt"
NL_PORT_FILE="$TMP/nl.port"
NL_PID=""
start_http_server "$NL_RELEASE" "$NL_PORT_FILE" NL_PID
NL_URL="http://127.0.0.1:$(<"$NL_PORT_FILE")"
if "${RUN_ENV[@]}" bash "$INSTALLER" --version "$TEST_VERSION" --base-url "$NL_URL" --dir "$TMP/nl-install" \
  >/dev/null 2>"$TMP/nl.err"; then
  bad "archive entry with newline should have been rejected"
elif grep -q "Unsafe path" "$TMP/nl.err"; then
  ok "rejected archive entry containing newline"
else
  bad "unexpected newline archive error: $(cat "$TMP/nl.err")"
fi
kill "$NL_PID" 2>/dev/null || true
wait "$NL_PID" 2>/dev/null || true

# Regression 11: --update --stickers <new> preserves previously saved sticker IDs
UPD_MERGE_DIR="$TMP/upd-merge-stk"
"${RUN_ENV[@]}" bash "$INSTALLER" \
  --version "$TEST_VERSION" --base-url "$BASE_URL" --dir "$UPD_MERGE_DIR" \
  --config minimal --stickers 253 >/dev/null
"${RUN_ENV[@]}" bash "$INSTALLER" \
  --update --version "$TEST_VERSION" --base-url "$BASE_URL" --dir "$UPD_MERGE_DIR" \
  --stickers 572 >/dev/null
saved_stks="$(grep '^stickers=' "$UPD_MERGE_DIR/.installed-manifest" || true)"
if [[ "$saved_stks" == *"253"* && "$saved_stks" == *"572"* ]]; then
  ok "--update --stickers merges previously saved sticker IDs"
else
  bad "--update --stickers dropped saved IDs: $saved_stks"
fi

# Regression 13: CRLF SHA256SUMS.txt must be accepted
CRLF_RELEASE="$TMP/crlf-release"
cp -R "$RELEASE_DIR" "$CRLF_RELEASE"
awk '{ sub(/\r$/, ""); printf "%s\r\n", $0 }' "$RELEASE_DIR/SHA256SUMS.txt" > "$CRLF_RELEASE/SHA256SUMS.txt"
CRLF_PORT_FILE="$TMP/crlf.port"
CRLF_PID=""
start_http_server "$CRLF_RELEASE" "$CRLF_PORT_FILE" CRLF_PID
CRLF_URL="http://127.0.0.1:$(<"$CRLF_PORT_FILE")"
if "${RUN_ENV[@]}" bash "$INSTALLER" --version "$TEST_VERSION" --base-url "$CRLF_URL" --dir "$TMP/crlf-install" --config minimal \
  >/dev/null 2>"$TMP/crlf.err"; then
  ok "CRLF SHA256SUMS.txt verified cleanly"
else
  bad "CRLF SHA256SUMS.txt rejected: $(cat "$TMP/crlf.err")"
fi
kill "$CRLF_PID" 2>/dev/null || true
wait "$CRLF_PID" 2>/dev/null || true

# Regression 18: build_release.sh --validate-only must reject archives containing symlinks
SYM_REL="$TMP/sym-release"
cp -R "$RELEASE_DIR" "$SYM_REL"
python3 - "$SYM_REL/fastfetch-atelier-core-${TEST_VERSION}.tar.gz" <<'PY'
import sys, tarfile
with tarfile.open(sys.argv[1], "w:gz") as tf:
    info = tarfile.TarInfo(name="evil-link")
    info.type = tarfile.SYMTYPE
    info.linkname = "/etc/hostname"
    tf.addfile(info)
PY
(cd -- "$SYM_REL" && sha256sum -- "fastfetch-atelier-core-${TEST_VERSION}.tar.gz" "fastfetch-atelier-stickers-runtime-768-${TEST_VERSION}.tar.gz" "fastfetch-atelier-ascii-pack-${TEST_VERSION}.tar.gz" sticker-*.png | LC_ALL=C sort -k2) > "$SYM_REL/SHA256SUMS.txt"
if bash "$BUILDER" --version "$TEST_VERSION" --out-dir "$SYM_REL" --validate-only >/dev/null 2>"$TMP/symrel.err"; then
  bad "build_release.sh --validate-only should reject symlink entry"
elif grep -q "non-regular entry" "$TMP/symrel.err"; then
  ok "build_release.sh --validate-only rejects symlink entries"
else
  bad "unexpected build_release.sh symlink error: $(cat "$TMP/symrel.err")"
fi

# Regression S1: interrupted commit must clean up *.fftmp.* and manifest temp files
S1_BIN="$TMP/s1-bin"
mkdir -p "$S1_BIN"
for tool in bash tar gzip sha256sum awk grep mktemp find sort install realpath rm rmdir mkdir dirname basename cut curl; do
  tp="$(command -v "$tool" || true)"
  if [[ -n "$tp" ]]; then ln -s "$tp" "$S1_BIN/$tool"; fi
done
cat > "$S1_BIN/mv" <<'EOF'
#!/usr/bin/env bash
exit 143
EOF
chmod +x "$S1_BIN/mv"
S1_DIR="$TMP/s1-install"
env -i "PATH=$S1_BIN" "HOME=$TEST_HOME" "XDG_CONFIG_HOME=$TEST_CONFIG" "XDG_STATE_HOME=$TEST_STATE" \
  bash "$INSTALLER" --version "$TEST_VERSION" --base-url "$BASE_URL" --dir "$S1_DIR" --config minimal \
  >/dev/null 2>&1 || true
s1_leftovers="$(find "$S1_DIR" \( -name '*.fftmp.*' -o -name '*.tmp.*' \) 2>/dev/null | wc -l)"
if ((s1_leftovers == 0)); then
  ok "interrupted commit cleans up temporary files"
else
  bad "interrupted commit left $s1_leftovers temporary file(s)"
fi

# Regression S7: malformed manifest line 'file|onlyonefield' must be rejected
S7_DIR="$TMP/s7-corrupt-mf"
mkdir -p "$S7_DIR"
printf 'version=v1.0.0\nfile|onlyonefield\n' > "$S7_DIR/.installed-manifest"
printf 'USER_DATA\n' > "$S7_DIR/onlyonefield"
if "${RUN_ENV[@]}" bash "$INSTALLER" --uninstall --dir "$S7_DIR" >/dev/null 2>"$TMP/s7.err"; then
  bad "malformed manifest line should have been rejected"
elif [[ -f "$S7_DIR/onlyonefield" ]] && grep -q "Malformed" "$TMP/s7.err"; then
  ok "malformed manifest line rejected and user file preserved"
else
  bad "unexpected malformed manifest behavior: $(cat "$TMP/s7.err")"
fi

# Regression: build_release.sh derives sticker/ASCII counts from manifests (reduced fixture)
RED_REPO="$TMP/reduced-repo"
RED_RT="$TMP/reduced-rt"
RED_OUT="$TMP/reduced-out"
mkdir -p "$RED_REPO/scripts" "$RED_REPO/configs" "$RED_REPO/assets/ascii/logos" "$RED_REPO/assets/ascii/licenses" "$RED_RT/images"
cp "$BUILDER" "$RED_REPO/scripts/build_release.sh"
chmod +x "$RED_REPO/scripts/build_release.sh"
cp "$REPO_ROOT/LICENSE" "$RED_REPO/LICENSE"
cp "$REPO_ROOT/launch.sh" "$RED_REPO/launch.sh"
cp "$REPO_ROOT/config.jsonc" "$REPO_ROOT/startup.jsonc" "$REPO_ROOT/configs.json" "$RED_REPO/"
cp "$REPO_ROOT/configs/"*.jsonc "$RED_REPO/configs/"
cp "$REPO_ROOT/assets/ascii/CREDITS.md" "$REPO_ROOT/assets/ascii/metadata.json" "$RED_REPO/assets/ascii/"
cp "$REPO_ROOT/assets/ascii/licenses/"* "$RED_REPO/assets/ascii/licenses/"
printf 'A\n' > "$RED_REPO/assets/ascii/logos/a.txt"
printf 'B\n' > "$RED_REPO/assets/ascii/logos/b.txt"
printf '{"count":2,"ascii":[{"name":"a.txt","path":"assets/ascii/logos/a.txt"},{"name":"b.txt","path":"assets/ascii/logos/b.txt"}]}\n' > "$RED_REPO/ascii.json"
printf 'PNG1' > "$RED_RT/images/001.png"
printf 'PNG2' > "$RED_RT/images/002.png"
printf '{"directory":"images","maxDimension":768,"count":2,"stickers":[{"name":"001.png","path":"images/001.png"},{"name":"002.png","path":"images/002.png"}]}\n' > "$RED_RT/stickers.json"
cp "$RED_RT/stickers.json" "$RED_REPO/stickers.json"

if bash "$RED_REPO/scripts/build_release.sh" --version v0.0.1-red --out-dir "$RED_OUT" --include-stickers --runtime-stickers-dir "$RED_RT" >/dev/null 2>"$TMP/red.err"; then
  ok "build_release.sh --include-stickers succeeds on reduced 2-sticker / 2-ASCII fixture"
else
  bad "build_release.sh failed on reduced fixture: $(cat "$TMP/red.err")"
fi

printf '{"count":0,"stickers":[]}\n' > "$RED_REPO/stickers.json"
if bash "$RED_REPO/scripts/build_release.sh" --version v0.0.1-zero --out-dir "$TMP/zero-out" --include-stickers --runtime-stickers-dir "$RED_RT" >/dev/null 2>"$TMP/zero.err"; then
  bad "build_release.sh should fail when manifest count is zero"
elif grep -q "count must be > 0" "$TMP/zero.err"; then
  ok "build_release.sh rejects zero manifest count"
else
  bad "build_release.sh zero count unexpected error: $(cat "$TMP/zero.err")"
fi

printf '{broken json\n' > "$RED_REPO/stickers.json"
if bash "$RED_REPO/scripts/build_release.sh" --version v0.0.1-bad --out-dir "$TMP/badjson-out" --include-stickers --runtime-stickers-dir "$RED_RT" >/dev/null 2>"$TMP/badjson.err"; then
  bad "build_release.sh should fail when manifest is unreadable"
elif grep -q "Failed to read manifest" "$TMP/badjson.err"; then
  ok "build_release.sh rejects unreadable manifest"
else
  bad "build_release.sh unreadable manifest unexpected error: $(cat "$TMP/badjson.err")"
fi

# Regression: default build_release.sh excludes stickers; install.sh rejects --stickers/--all-stickers cleanly
NO_STK_REL="$TMP/release-no-stickers/$TEST_VERSION"
if bash "$BUILDER" --version "$TEST_VERSION" --out-dir "$NO_STK_REL" >/dev/null 2>"$TMP/nostk-build.err"; then
  nostk_pngs="$(find "$NO_STK_REL" -maxdepth 1 -type f -name 'sticker-*.png' | wc -l)"
  nostk_sums="$(wc -l < "$NO_STK_REL/SHA256SUMS.txt")"
  if ((nostk_pngs == 0 && nostk_sums == 2)) && [[ ! -e "$NO_STK_REL/fastfetch-atelier-stickers-runtime-768-${TEST_VERSION}.tar.gz" ]]; then
    ok "default build_release.sh excludes sticker archive and individual PNGs"
  else
    bad "default build_release.sh included unexpected sticker files (pngs=$nostk_pngs, sums=$nostk_sums)"
  fi
else
  bad "default build_release.sh failed: $(cat "$TMP/nostk-build.err")"
fi

NOSTK_PORT_FILE="$TMP/nostk.port"
NOSTK_PID=""
start_http_server "$NO_STK_REL" "$NOSTK_PORT_FILE" NOSTK_PID
NOSTK_URL="http://127.0.0.1:$(<"$NOSTK_PORT_FILE")"

NOSTK_INSTALL="$TMP/nostk-install"
if "${RUN_ENV[@]}" bash "$INSTALLER" --version "$TEST_VERSION" --base-url "$NOSTK_URL" --dir "$NOSTK_INSTALL" --config ascii --ascii-category logos >/dev/null 2>"$TMP/nostk-ok.err"; then
  if [[ -f "$NOSTK_INSTALL/LICENSE" && -x "$NOSTK_INSTALL/launch.sh" ]]; then
    ok "core + ASCII install from no-stickers release includes LICENSE"
  else
    bad "no-stickers install missing LICENSE or launch.sh"
  fi
else
  bad "core + ASCII install from no-stickers release failed: $(cat "$TMP/nostk-ok.err")"
fi

NOSTK_ALL="$TMP/nostk-all"
if "${RUN_ENV[@]}" bash "$INSTALLER" --version "$TEST_VERSION" --base-url "$NOSTK_URL" --dir "$NOSTK_ALL" --all-stickers >/dev/null 2>"$TMP/nostk-all.err"; then
  bad "--all-stickers should fail on release without stickers"
elif [[ ! -e "$NOSTK_ALL" ]] && grep -q "not included in this release" "$TMP/nostk-all.err"; then
  ok "--all-stickers fails cleanly before changes when stickers absent"
else
  bad "unexpected --all-stickers error: $(cat "$TMP/nostk-all.err")"
fi

NOSTK_ONE="$TMP/nostk-one"
if "${RUN_ENV[@]}" bash "$INSTALLER" --version "$TEST_VERSION" --base-url "$NOSTK_URL" --dir "$NOSTK_ONE" --stickers 253 >/dev/null 2>"$TMP/nostk-one.err"; then
  bad "--stickers should fail on release without stickers"
elif [[ ! -e "$NOSTK_ONE" ]] && grep -q "not included in this release" "$TMP/nostk-one.err"; then
  ok "--stickers fails cleanly before changes when stickers absent"
else
  bad "unexpected --stickers error: $(cat "$TMP/nostk-one.err")"
fi

kill "$NOSTK_PID" 2>/dev/null || true
wait "$NOSTK_PID" 2>/dev/null || true

echo "=== Summary: $PASS passed, $FAIL failed ==="
((FAIL == 0))
