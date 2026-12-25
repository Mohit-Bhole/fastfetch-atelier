#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
LAUNCHER="$ROOT/launch.sh"
PASS=0
FAIL=0

ok() { PASS=$((PASS + 1)); printf '  PASS: %s\n' "$1"; }
bad() { FAIL=$((FAIL + 1)); printf '  FAIL: %s\n' "$1" >&2; }
has() { [[ "$1" == *"$2"* ]]; }

check_has() {
    if has "$1" "$2"; then ok "$3"; else bad "$3"; fi
}

expect_failure() {
    local label="$1"
    shift
    if "$@" >/dev/null 2>&1; then bad "$label"; else ok "$label"; fi
}

echo "=== Environment & Dependencies ==="
echo "  bash: $(bash --version | head -n 1)"
if command -v stat >/dev/null 2>&1; then
    echo "  coreutils stat: $(stat --version 2>/dev/null | head -n 1 || echo present)"
fi
if command -v find >/dev/null 2>&1; then
    find . -maxdepth 0 -print >/dev/null 2>&1
    echo "  findutils: available"
fi
if command -v python3 >/dev/null 2>&1; then echo "  python3: $(python3 --version)"; else echo "  python3: NOT INSTALLED"; fi
if command -v fastfetch >/dev/null 2>&1; then echo "  fastfetch: $(fastfetch --version)"; else echo "  fastfetch: NOT INSTALLED"; fi

TMP="$(mktemp -d -t ff-suite-XXXXXX)"
trap 'rm -rf "$TMP"' EXIT

FX="$TMP/my fastfetch dir"
HOME_A="$TMP/home a"; STATE_A="$TMP/state a"
HOME_B="$TMP/home b"; STATE_B="$TMP/state b"
MOCKBIN="$TMP/mockbin"
mkdir -p "$FX/images" "$FX/assets/ascii/logos" "$FX/configs" "$HOME_A" "$STATE_A" "$HOME_B" "$STATE_B" "$MOCKBIN"

printf 'PNG' > "$FX/images/001.png"
printf 'PNG' > "$FX/images/two space.png"
printf 'ARCH\n' > "$FX/assets/ascii/logos/arch.txt"
printf 'CAT\n' > "$FX/assets/ascii/logos/cat.txt"
for cfg in config startup minimal detailed ascii cyberpunk; do
    if [[ "$cfg" == config || "$cfg" == startup ]]; then
        printf '{"modules":["os"]}\n' > "$FX/$cfg.jsonc"
    else
        printf '{"modules":["os"]}\n' > "$FX/configs/$cfg.jsonc"
    fi
done
cp "$LAUNCHER" "$FX/launch.sh"
chmod +x "$FX/launch.sh"

cat > "$MOCKBIN/fastfetch" <<'EOF'
#!/usr/bin/env bash
printf 'MOCK_FF'
for arg in "$@"; do printf ' [%s]' "$arg"; done
printf '\n'
EOF
chmod +x "$MOCKBIN/fastfetch"

cat > "$FX/configs.json" <<'EOF'
{"count":6,"configs":[
{"name":"config","filename":"config.jsonc","path":"config.jsonc"},
{"name":"startup","filename":"startup.jsonc","path":"startup.jsonc"},
{"name":"minimal","filename":"minimal.jsonc","path":"configs/minimal.jsonc"},
{"name":"detailed","filename":"detailed.jsonc","path":"configs/detailed.jsonc"},
{"name":"ascii","filename":"ascii.jsonc","path":"configs/ascii.jsonc"},
{"name":"cyberpunk","filename":"cyberpunk.jsonc","path":"configs/cyberpunk.jsonc"}
]}
EOF
cat > "$FX/stickers.json" <<'EOF'
{"count":2,"stickers":[
{"name":"001.png","path":"images/001.png"},
{"name":"two space.png","path":"images/two space.png"}
]}
EOF
cat > "$FX/ascii.json" <<'EOF'
{"count":2,"ascii":[
{"name":"arch.txt","path":"assets/ascii/logos/arch.txt"},
{"name":"cat.txt","path":"assets/ascii/logos/cat.txt"}
]}
EOF

ENV_A=(env -i "PATH=$MOCKBIN:/usr/local/bin:/usr/bin:/bin" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_A")
ENV_B=(env -i "PATH=$MOCKBIN:/usr/local/bin:/usr/bin:/bin" "HOME=$HOME_B" "XDG_STATE_HOME=$STATE_B")

echo "=== 1. CLI Argument Construction ==="
out="$("${ENV_A[@]}" "$FX/launch.sh" --help)"
if has "$out" "minimal" && has "$out" "Kitty graphics protocol" && has "$out" "--mode ascii"; then ok "--help output"; else bad "--help output"; fi

out="$("${ENV_A[@]}" "$FX/launch.sh" --dry-run)"
if has "$out" "startup.jsonc" && has "$out" "--logo-type kitty" && [[ ! -e "$STATE_A/fastfetch/image_index" ]]; then ok "default dry-run leaves state untouched"; else bad "default dry-run"; fi

out="$("${ENV_A[@]}" "$FX/launch.sh" -m sticker -c minimal --random)"
check_has "$out" "configs/minimal.jsonc" "sticker random preset"
out="$("${ENV_A[@]}" "$FX/launch.sh" -m sticker --sequential)"
if has "$out" "001.png]"; then ok "sticker sequential first"; else bad "sticker sequential first"; fi
out="$("${ENV_A[@]}" "$FX/launch.sh" -m sticker --sequential)"
check_has "$out" "two space.png]" "sticker sequential filename with spaces"
out="$("${ENV_A[@]}" "$FX/launch.sh" -m sticker --sequential)"
check_has "$out" "001.png]" "sticker sequential wraparound"

out="$("${ENV_A[@]}" "$FX/launch.sh" -m ascii -c ascii --random)"
if has "$out" "configs/ascii.jsonc" && has "$out" "[--logo-type] [file]"; then ok "ASCII random"; else bad "ASCII random"; fi
out="$("${ENV_A[@]}" "$FX/launch.sh" -m ascii -c ascii --sequential)"
check_has "$out" "arch.txt]" "ASCII sequential first"
out="$("${ENV_A[@]}" "$FX/launch.sh" -m ascii -c ascii --sequential)"
check_has "$out" "cat.txt]" "ASCII sequential second"
out="$("${ENV_A[@]}" "$FX/launch.sh" -n -c cyberpunk)"
check_has "$out" "cyberpunk.jsonc" "cyberpunk dry-run"
out="$("${ENV_A[@]}" "$FX/launch.sh" --config detailed --dry-run)"
check_has "$out" "detailed.jsonc" "detailed dry-run"

echo "=== 2. State, Layout & Working Directory ==="
printf 'not_a_number\n' > "$STATE_A/fastfetch/image_index"
out="$("${ENV_A[@]}" "$FX/launch.sh" --sequential)"
check_has "$out" "001.png]" "corrupt state recovery"
out="$("${ENV_B[@]}" "$FX/launch.sh" --sequential)"
if has "$out" "001.png]" && [[ "$(cat "$STATE_A/fastfetch/image_index")" == "1" ]]; then ok "state isolation"; else bad "state isolation"; fi
out="$(cd /tmp && "${ENV_A[@]}" "$FX/launch.sh" -n -c minimal)"
check_has "$out" "minimal.jsonc" "absolute-path invocation from /tmp"
out="$(cd /tmp && "${ENV_A[@]}" FASTFETCH_DIR="$FX" "$LAUNCHER" -n -c detailed)"
check_has "$out" "detailed.jsonc" "FASTFETCH_DIR override"
TRAD="$HOME_B/.config/fastfetch"
mkdir -p "$HOME_B/.config"
cp -R "$FX" "$TRAD"
out="$(cd /tmp && "${ENV_B[@]}" "$TRAD/launch.sh" --dry-run)"
check_has "$out" ".config/fastfetch/startup.jsonc" "traditional config directory"

echo "=== 3. Python-Free Fallback ==="
NOPY="$TMP/nopy"; mkdir -p "$NOPY"
for tool in bash basename realpath find sort mkdir mktemp rm cat env; do
    tool_path="$(command -v "$tool" || true)"
    if [[ -n "$tool_path" ]]; then ln -s "$tool_path" "$NOPY/$tool"; fi
done
ln -s "$MOCKBIN/fastfetch" "$NOPY/fastfetch"
out="$(env -i "PATH=$NOPY" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_A" bash "$FX/launch.sh" --help)"
if has "$out" "minimal" && ! has "$out" "configs.json missing"; then ok "python-free help"; else bad "python-free help"; fi
out="$(env -i "PATH=$NOPY" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_A" bash "$FX/launch.sh" -m sticker -c minimal --random)"
check_has "$out" "minimal.jsonc" "python-free sticker selection"
out="$(env -i "PATH=$NOPY" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_A" bash "$FX/launch.sh" -m ascii -c ascii --sequential)"
if has "$out" "ascii.jsonc" && has "$out" "--logo-type] [file]"; then ok "python-free ASCII selection"; else bad "python-free ASCII selection"; fi

if env -i "PATH=/nonexistent" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_A" /usr/bin/bash "$FX/launch.sh" 2>"$TMP/noff.err"; then
    bad "missing FastFetch should fail"
elif grep -q "fastfetch" "$TMP/noff.err" && ! grep -q "dirname" "$TMP/noff.err"; then
    ok "missing FastFetch clean error"
else
    bad "missing FastFetch error message"
fi

echo "=== 4. Security Regression Tests ==="
OUT_CFG="$TMP/outside.jsonc"; OUT_IMG="$TMP/outside.png"; OUT_ASC="$TMP/outside.txt"
printf '{"modules":["os"]}\n' > "$OUT_CFG"; printf 'PNG' > "$OUT_IMG"; printf 'TXT\n' > "$OUT_ASC"
SEC="$TMP/sec"; cp -R "$FX" "$SEC"
ln -s "$OUT_CFG" "$SEC/configs/sym.jsonc"
ln -s "$OUT_IMG" "$SEC/images/sym.png"
ln -s "$OUT_ASC" "$SEC/assets/ascii/logos/sym.txt"

if command -v python3 >/dev/null 2>&1; then
    printf '{"configs":[{"name":"evil","filename":"e.jsonc","path":"../outside.jsonc"}]}\n' > "$SEC/configs.json"
    expect_failure "blocked config traversal" "${ENV_A[@]}" "$SEC/launch.sh" -c evil --dry-run
    printf '{"configs":[{"name":"nest","filename":"n.jsonc","path":"configs/../../outside.jsonc"}]}\n' > "$SEC/configs.json"
    expect_failure "blocked nested config traversal" "${ENV_A[@]}" "$SEC/launch.sh" -c nest --dry-run
    printf '{"configs":[{"name":"abs","filename":"a.jsonc","path":"%s"}]}\n' "$OUT_CFG" > "$SEC/configs.json"
    expect_failure "blocked absolute config path" "${ENV_A[@]}" "$SEC/launch.sh" -c abs --dry-run
    printf '{"configs":[{"name":"sym","filename":"sym.jsonc","path":"configs/sym.jsonc"}]}\n' > "$SEC/configs.json"
    expect_failure "blocked config symlink escape" "${ENV_A[@]}" "$SEC/launch.sh" -c sym --dry-run
    printf '{"stickers":[{"name":"etc","path":"/etc/hostname"}]}\n' > "$SEC/stickers.json"
    expect_failure "blocked absolute sticker path" "${ENV_A[@]}" "$SEC/launch.sh" --dry-run
    printf '{"stickers":[{"name":"sym.png","path":"images/sym.png"}]}\n' > "$SEC/stickers.json"
    expect_failure "blocked sticker symlink escape" "${ENV_A[@]}" "$SEC/launch.sh" --dry-run
    printf '{"ascii":[{"name":"evil.txt","path":"../outside.txt"}]}\n' > "$SEC/ascii.json"
    expect_failure "blocked ASCII traversal" "${ENV_A[@]}" "$SEC/launch.sh" -m ascii --dry-run
    printf '{"ascii":[{"name":"sym.txt","path":"assets/ascii/logos/sym.txt"}]}\n' > "$SEC/ascii.json"
    expect_failure "blocked ASCII symlink escape" "${ENV_A[@]}" "$SEC/launch.sh" -m ascii --dry-run
else
    echo "  SKIP: security manifest tests (python3 not installed)"
fi

out="$("${ENV_A[@]}" "$FX/launch.sh" -c "$OUT_CFG" --dry-run)"
check_has "$out" "$OUT_CFG" "explicit CLI config override allowed"

# Regression: license texts in assets/ascii/licenses/ must never be picked as ASCII art
ASC_LIC="$TMP/ascii-lic"
STATE_LIC="$TMP/state-lic"
mkdir -p "$ASC_LIC/assets/ascii/licenses" "$ASC_LIC/assets/ascii/logos" "$ASC_LIC/configs" "$STATE_LIC"
printf 'LICENSE TEXT\n' > "$ASC_LIC/assets/ascii/licenses/FAL-1.3.txt"
printf 'ARCH LOGO\n' > "$ASC_LIC/assets/ascii/logos/arch.txt"
printf '{"modules":["os"]}\n' > "$ASC_LIC/configs/ascii.jsonc"
cp "$LAUNCHER" "$ASC_LIC/launch.sh"
chmod +x "$ASC_LIC/launch.sh"
out="$(env -i "PATH=$MOCKBIN:/usr/local/bin:/usr/bin:/bin" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_LIC" "$ASC_LIC/launch.sh" -m ascii --sequential --dry-run)"
if has "$out" "logos/arch.txt" && ! has "$out" "licenses/"; then
    ok "ASCII FS scan skips assets/ascii/licenses/"
else
    bad "ASCII FS scan picked license file: $out"
fi

# Regression: --mode ascii falls back to .default-config when configs/ascii.jsonc is absent
ASC_MIN="$TMP/ascii-minimal"
mkdir -p "$ASC_MIN/assets/ascii/logos" "$ASC_MIN/configs"
printf 'ARCH LOGO\n' > "$ASC_MIN/assets/ascii/logos/arch.txt"
printf '{"modules":["os"]}\n' > "$ASC_MIN/configs/minimal.jsonc"
printf 'minimal\n' > "$ASC_MIN/.default-config"
cp "$LAUNCHER" "$ASC_MIN/launch.sh"
chmod +x "$ASC_MIN/launch.sh"
if out="$(env -i "PATH=$MOCKBIN:/usr/local/bin:/usr/bin:/bin" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_LIC" "$ASC_MIN/launch.sh" --mode ascii --dry-run 2>&1)"; then
    if has "$out" "configs/minimal.jsonc" && has "$out" "--logo-type file" && has "$out" "logos/arch.txt"; then
        ok "--mode ascii falls back to .default-config without configs/ascii.jsonc"
    else
        bad "--mode ascii fallback output unexpected: $out"
    fi
else
    bad "--mode ascii failed without configs/ascii.jsonc: $out"
fi

# Regression: default mode uses installed ASCII art when no stickers exist
if out="$(env -i "PATH=$MOCKBIN:/usr/local/bin:/usr/bin:/bin" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_LIC" "$ASC_LIC/launch.sh" --dry-run 2>&1)"; then
    if has "$out" "--logo-type file" && has "$out" "logos/arch.txt"; then
        ok "default mode uses installed ASCII art when no stickers exist"
    else
        bad "default mode ignored installed ASCII art: $out"
    fi
else
    bad "default mode failed with ASCII-only install: $out"
fi

# Regression: corrupt JSON manifests fall back cleanly without Python traceback
BADJ="$TMP/bad-json"
cp -R "$FX" "$BADJ"
printf '{broken json' > "$BADJ/configs.json"
printf '{broken json' > "$BADJ/stickers.json"
if out="$(env -i "PATH=$MOCKBIN:/usr/local/bin:/usr/bin:/bin" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_LIC" "$BADJ/launch.sh" -c minimal --dry-run 2>&1)"; then
    if has "$out" "configs/minimal.jsonc" && has "$out" "images/" && ! has "$out" "Traceback"; then
        ok "corrupt manifests fall back cleanly without traceback"
    else
        bad "corrupt manifests unexpected output: $out"
    fi
else
    bad "corrupt manifests crashed launch.sh: $out"
fi

# Regression: warn on stderr when running sticker mode on a non-Kitty terminal
env -i "PATH=$MOCKBIN:/usr/local/bin:/usr/bin:/bin" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_LIC" "TERM=dumb" \
    "$FX/launch.sh" -m sticker --sequential >/dev/null 2>"$TMP/nonkitty.err"
if grep -q -- "--mode ascii" "$TMP/nonkitty.err"; then
    ok "non-Kitty terminal emits --mode ascii hint"
else
    bad "non-Kitty terminal emitted no hint (stderr: $(cat "$TMP/nonkitty.err"))"
fi
env -i "PATH=$MOCKBIN:/usr/local/bin:/usr/bin:/bin" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_LIC" "TERM=xterm-kitty" "KITTY_WINDOW_ID=1" \
    "$FX/launch.sh" -m sticker --sequential >/dev/null 2>"$TMP/kitty.err"
if [[ ! -s "$TMP/kitty.err" ]]; then
    ok "Kitty terminal emits no non-Kitty warning"
else
    bad "Kitty terminal unexpectedly warned: $(cat "$TMP/kitty.err")"
fi

echo "=== 5. Real FastFetch Config Validation ==="
if command -v fastfetch >/dev/null 2>&1; then
    for cfg in "$ROOT/config.jsonc" "$ROOT/startup.jsonc" "$ROOT"/configs/*.jsonc; do
        if fastfetch --config "$cfg" --logo none >/dev/null 2>&1; then
            ok "FastFetch config: ${cfg#"$ROOT/"}"
        else
            bad "FastFetch config: ${cfg#"$ROOT/"}"
        fi
    done
else
    echo "  SKIP: real FastFetch not installed"
fi

echo "=== Summary: $PASS passed, $FAIL failed ==="
((FAIL == 0))
