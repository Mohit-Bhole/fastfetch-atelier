#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
LAUNCHER="$ROOT/launch.sh"
PASS=0
FAIL=0

ok() { PASS=$((PASS + 1)); echo "  PASS: $1"; }
bad() { FAIL=$((FAIL + 1)); echo "  FAIL: $1" >&2; }

echo "=== Environment & Dependencies ==="
echo "  bash: $(bash --version | head -n 1)"
command -v stat >/dev/null && echo "  coreutils stat: $(stat --version 2>/dev/null | head -n 1 || echo present)"
command -v find >/dev/null && echo "  findutils: $(find --version 2>/dev/null | head -n 1 || echo present)"
if command -v python3 >/dev/null 2>&1; then
  echo "  python3: $(python3 --version)"
else
  echo "  python3: NOT INSTALLED"
fi
if command -v fastfetch >/dev/null 2>&1; then
  echo "  fastfetch: $(fastfetch --version)"
else
  echo "  fastfetch: NOT INSTALLED"
fi

TMP="$(mktemp -d -t ff-suite-XXXXXX)"
trap 'rm -rf "$TMP"' EXIT

# Build isolated fixture with spaces in both install path and XDG_STATE_HOME
FX="$TMP/my fastfetch dir"
HOME_A="$TMP/home a"
STATE_A="$TMP/state a"
HOME_B="$TMP/home b"
STATE_B="$TMP/state b"
MOCKBIN="$TMP/mockbin"
mkdir -p "$FX/images" "$FX/assets/ascii/logos" "$FX/configs" "$HOME_A" "$STATE_A" "$HOME_B" "$STATE_B" "$MOCKBIN"

printf 'PNG' > "$FX/images/001.png"
printf 'PNG' > "$FX/images/two space.png"
printf 'ARCH\n' > "$FX/assets/ascii/logos/arch.txt"
printf 'CAT\n' > "$FX/assets/ascii/logos/cat.txt"
printf '{"modules":["os"]}\n' > "$FX/config.jsonc"
printf '{"modules":["os"]}\n' > "$FX/startup.jsonc"
printf '{"modules":["os"]}\n' > "$FX/configs/minimal.jsonc"
printf '{"modules":["os"]}\n' > "$FX/configs/detailed.jsonc"
printf '{"modules":["os"]}\n' > "$FX/configs/ascii.jsonc"
printf '{"modules":["os"]}\n' > "$FX/configs/cyberpunk.jsonc"
cp "$LAUNCHER" "$FX/launch.sh"
chmod +x "$FX/launch.sh"

# Mock fastfetch that echoes exact argv
cat > "$MOCKBIN/fastfetch" <<'EOF'
#!/usr/bin/env bash
printf 'MOCK_FF'
for a in "$@"; do printf ' [%s]' "$a"; done
printf '\n'
EOF
chmod +x "$MOCKBIN/fastfetch"

cat > "$FX/configs.json" <<'EOF'
{
  "count": 6,
  "configs": [
    {"name": "config", "filename": "config.jsonc", "path": "config.jsonc"},
    {"name": "startup", "filename": "startup.jsonc", "path": "startup.jsonc"},
    {"name": "minimal", "filename": "minimal.jsonc", "path": "configs/minimal.jsonc"},
    {"name": "detailed", "filename": "detailed.jsonc", "path": "configs/detailed.jsonc"},
    {"name": "ascii", "filename": "ascii.jsonc", "path": "configs/ascii.jsonc"},
    {"name": "cyberpunk", "filename": "cyberpunk.jsonc", "path": "configs/cyberpunk.jsonc"}
  ]
}
EOF

cat > "$FX/stickers.json" <<'EOF'
{
  "count": 2,
  "stickers": [
    {"name": "001.png", "path": "images/001.png"},
    {"name": "two space.png", "path": "images/two space.png"}
  ]
}
EOF

cat > "$FX/ascii.json" <<'EOF'
{
  "count": 2,
  "ascii": [
    {"name": "arch.txt", "path": "assets/ascii/logos/arch.txt"},
    {"name": "cat.txt", "path": "assets/ascii/logos/cat.txt"}
  ]
}
EOF

ENV_A=(env -i "PATH=$MOCKBIN:/usr/local/bin:/usr/bin:/bin" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_A")
ENV_B=(env -i "PATH=$MOCKBIN:/usr/local/bin:/usr/bin:/bin" "HOME=$HOME_B" "XDG_STATE_HOME=$STATE_B")

echo "=== 1. CLI Argument Construction (Mock FastFetch) ==="
out="$("${ENV_A[@]}" "$FX/launch.sh" --help)"
[[ "$out" == *"minimal"* && "$out" == *"Kitty graphics protocol"* && "$out" == *"--mode ascii"* ]] && ok "--help lists presets & terminal note" || bad "--help output"

out="$("${ENV_A[@]}" "$FX/launch.sh" --dry-run)"
[[ "$out" == *"startup.jsonc"* && "$out" == *"--logo-type kitty"* && ! -e "$STATE_A/fastfetch/image_index" ]] && ok "default --dry-run leaves state untouched" || bad "default --dry-run: $out"

out="$("${ENV_A[@]}" "$FX/launch.sh" -m sticker -c minimal --random)"
[[ "$out" == *"[configs/minimal.jsonc]"* || "$out" == *"/configs/minimal.jsonc]"* ]] && ok "-m sticker -c minimal --random" || bad "minimal random: $out"

out="$("${ENV_A[@]}" "$FX/launch.sh" -m sticker --sequential)"
[[ "$out" == *"[--logo-type] [kitty]"* && "$out" == *"001.png]"* ]] && ok "-m sticker --sequential (1st)" || bad "sticker seq 1: $out"

out="$("${ENV_A[@]}" "$FX/launch.sh" -m sticker --sequential)"
[[ "$out" == *"two space.png]"* ]] && ok "-m sticker --sequential (2nd, spaces)" || bad "sticker seq 2: $out"

out="$("${ENV_A[@]}" "$FX/launch.sh" -m sticker --sequential)"
[[ "$out" == *"001.png]"* ]] && ok "-m sticker --sequential (wraparound)" || bad "sticker wrap: $out"

out="$("${ENV_A[@]}" "$FX/launch.sh" -m ascii -c ascii --random)"
[[ "$out" == *"configs/ascii.jsonc]"* && "$out" == *"[--logo-type] [file]"* ]] && ok "-m ascii -c ascii --random" || bad "ascii random: $out"

out="$("${ENV_A[@]}" "$FX/launch.sh" -m ascii -c ascii --sequential)"
[[ "$out" == *"arch.txt]"* ]] && ok "-m ascii -c ascii --sequential (1st)" || bad "ascii seq 1: $out"

out="$("${ENV_A[@]}" "$FX/launch.sh" -m ascii -c ascii --sequential)"
[[ "$out" == *"cat.txt]"* ]] && ok "-m ascii -c ascii --sequential (2nd)" || bad "ascii seq 2: $out"

out="$("${ENV_A[@]}" "$FX/launch.sh" -n -c cyberpunk)"
[[ "$out" == *"cyberpunk.jsonc"* ]] && ok "-n -c cyberpunk" || bad "cyberpunk dry-run: $out"

out="$("${ENV_A[@]}" "$FX/launch.sh" --config detailed --dry-run)"
[[ "$out" == *"detailed.jsonc"* ]] && ok "--config detailed --dry-run" || bad "detailed dry-run: $out"

echo "=== 2. State Isolation, Corrupt Recovery, Layouts & CWD ==="
printf 'not_a_number\n' > "$STATE_A/fastfetch/image_index"
out="$("${ENV_A[@]}" "$FX/launch.sh" --sequential)"
[[ "$out" == *"001.png]"* ]] && ok "corrupt state recovers to index 0" || bad "corrupt state: $out"

out="$("${ENV_B[@]}" "$FX/launch.sh" --sequential)"
[[ "$out" == *"001.png]"* && "$(cat "$STATE_A/fastfetch/image_index")" == "1" ]] && ok "isolated state across users" || bad "user state isolation"

out="$(cd /tmp && "${ENV_A[@]}" "$FX/launch.sh" -n -c minimal)"
[[ "$out" == *"minimal.jsonc"* ]] && ok "execution from /tmp via absolute path" || bad "exec from /tmp: $out"

out="$(cd /tmp && "${ENV_A[@]}" FASTFETCH_DIR="$FX" "$LAUNCHER" -n -c detailed)"
[[ "$out" == *"detailed.jsonc"* ]] && ok "FASTFETCH_DIR override" || bad "FASTFETCH_DIR: $out"

TRAD="$HOME_B/.config/fastfetch"
mkdir -p "$HOME_B/.config"
cp -r "$FX" "$TRAD"
out="$(cd /tmp && "${ENV_B[@]}" "$TRAD/launch.sh" --dry-run)"
[[ "$out" == *".config/fastfetch/startup.jsonc"* ]] && ok "traditional ~/.config/fastfetch layout" || bad "traditional layout: $out"

echo "=== 3. Python-Free Fallback Tests ==="
NOPY="$TMP/nopy"
mkdir -p "$NOPY"
for tool in bash basename realpath find sort mkdir mktemp rm cat env; do
  p="$(command -v "$tool" || true)"
  [[ -n "$p" ]] && ln -s "$p" "$NOPY/$tool"
done
ln -s "$MOCKBIN/fastfetch" "$NOPY/fastfetch"
out="$(env -i "PATH=$NOPY" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_A" bash "$FX/launch.sh" --help)"
[[ "$out" == *"minimal"* && "$out" != *"configs.json missing"* ]] && ok "python-free --help lists presets from FS" || bad "python-free --help: $out"
out="$(env -i "PATH=$NOPY" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_A" bash "$FX/launch.sh" -m sticker -c minimal --random)"
[[ "$out" == *"minimal.jsonc"* ]] && ok "python-free sticker selection" || bad "python-free sticker: $out"
out="$(env -i "PATH=$NOPY" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_A" bash "$FX/launch.sh" -m ascii -c ascii --sequential)"
[[ "$out" == *"ascii.jsonc"* && "$out" == *"--logo-type] [file]"* ]] && ok "python-free ascii selection" || bad "python-free ascii: $out"
if env -i "PATH=/nonexistent" "HOME=$HOME_A" "XDG_STATE_HOME=$STATE_A" /usr/bin/bash "$FX/launch.sh" 2>"$TMP/noff.err"; then
  bad "missing fastfetch should fail"
else
  grep -q "fastfetch" "$TMP/noff.err" && ! grep -q "dirname" "$TMP/noff.err" && ok "missing fastfetch clean error" || bad "missing fastfetch msg: $(cat "$TMP/noff.err")"
fi

echo "=== 4. Security Regression Tests (Manifest Traversal & Symlinks) ==="
OUT_CFG="$TMP/outside.jsonc"
OUT_IMG="$TMP/outside.png"
OUT_ASC="$TMP/outside.txt"
printf '{"modules":["os"]}\n' > "$OUT_CFG"
printf 'PNG' > "$OUT_IMG"
printf 'TXT\n' > "$OUT_ASC"

SEC="$TMP/sec"
cp -r "$FX" "$SEC"
ln -s "$OUT_CFG" "$SEC/configs/sym.jsonc"
ln -s "$OUT_IMG" "$SEC/images/sym.png"
ln -s "$OUT_ASC" "$SEC/assets/ascii/logos/sym.txt"

if command -v python3 >/dev/null 2>&1; then
  printf '{"configs":[{"name":"evil","filename":"e.jsonc","path":"../outside.jsonc"}]}\n' > "$SEC/configs.json"
  (! "${ENV_A[@]}" "$SEC/launch.sh" -c evil --dry-run >/dev/null 2>&1) && ok "blocked configs.json ../ traversal" || bad "configs ../ allowed"

  printf '{"configs":[{"name":"nest","filename":"n.jsonc","path":"configs/../../outside.jsonc"}]}\n' > "$SEC/configs.json"
  (! "${ENV_A[@]}" "$SEC/launch.sh" -c nest --dry-run >/dev/null 2>&1) && ok "blocked configs.json nested traversal" || bad "configs nested allowed"

  printf '{"configs":[{"name":"abs","filename":"a.jsonc","path":"%s"}]}\n' "$OUT_CFG" > "$SEC/configs.json"
  (! "${ENV_A[@]}" "$SEC/launch.sh" -c abs --dry-run >/dev/null 2>&1) && ok "blocked configs.json absolute path" || bad "configs abs allowed"

  printf '{"configs":[{"name":"sym","filename":"sym.jsonc","path":"configs/sym.jsonc"}]}\n' > "$SEC/configs.json"
  (! "${ENV_A[@]}" "$SEC/launch.sh" -c sym --dry-run >/dev/null 2>&1) && ok "blocked configs.json symlink escape" || bad "configs symlink allowed"

  printf '{"stickers":[{"name":"etc","path":"/etc/hostname"}]}\n' > "$SEC/stickers.json"
  (! "${ENV_A[@]}" "$SEC/launch.sh" --dry-run >/dev/null 2>&1) && ok "blocked stickers.json absolute path" || bad "stickers abs allowed"

  printf '{"stickers":[{"name":"sym.png","path":"images/sym.png"}]}\n' > "$SEC/stickers.json"
  (! "${ENV_A[@]}" "$SEC/launch.sh" --dry-run >/dev/null 2>&1) && ok "blocked stickers.json symlink escape" || bad "stickers symlink allowed"

  printf '{"ascii":[{"name":"evil.txt","path":"../outside.txt"}]}\n' > "$SEC/ascii.json"
  (! "${ENV_A[@]}" "$SEC/launch.sh" -m ascii --dry-run >/dev/null 2>&1) && ok "blocked ascii.json ../ traversal" || bad "ascii ../ allowed"

  printf '{"ascii":[{"name":"sym.txt","path":"assets/ascii/logos/sym.txt"}]}\n' > "$SEC/ascii.json"
  (! "${ENV_A[@]}" "$SEC/launch.sh" -m ascii --dry-run >/dev/null 2>&1) && ok "blocked ascii.json symlink escape" || bad "ascii symlink allowed"
else
  echo "  SKIP: manifest security tests (python3 not installed)"
fi

# Explicit CLI config path override must remain allowed
out="$("${ENV_A[@]}" "$FX/launch.sh" -c "$OUT_CFG" --dry-run)"
[[ "$out" == *"$OUT_CFG"* ]] && ok "explicit CLI config override allowed" || bad "CLI override failed: $out"

# Real FastFetch config validation (if installed)
echo "=== 5. Real FastFetch Config Validation ==="
if command -v fastfetch >/dev/null 2>&1; then
  for cfg in "$ROOT/config.jsonc" "$ROOT/startup.jsonc" "$ROOT"/configs/*.jsonc; do
    if fastfetch --config "$cfg" --logo none >/dev/null 2>&1; then
      ok "fastfetch --config ${cfg#"$ROOT/"}"
    else
      bad "fastfetch --config ${cfg#"$ROOT/"}"
    fi
  done
else
  echo "  SKIP: real fastfetch not installed"
fi

echo "=== Summary: $PASS passed, $FAIL failed ==="
((FAIL == 0))
