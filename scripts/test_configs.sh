#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$ROOT"

echo "==> 1. Shell syntax & optional ShellCheck"
bash -n install.sh launch.sh scripts/build_release.sh scripts/test_launcher.sh scripts/test_installer.sh scripts/test_configs.sh
if command -v shellcheck >/dev/null 2>&1; then
  shellcheck -x install.sh launch.sh scripts/build_release.sh scripts/test_launcher.sh scripts/test_installer.sh scripts/test_configs.sh
else
  echo "  SKIP: shellcheck not installed"
fi

echo "==> 2. Manifest & JSONC validation"
python3 -m py_compile scripts/generate_manifest.py
python3 scripts/generate_manifest.py --check
# Regression: pull_request sets GITHUB_REF_NAME=<pr>/merge
GITHUB_REPOSITORY="Mohit-Bhole/fastfetch-atelier" GITHUB_BASE_REF="main" GITHUB_REF_NAME="42/merge" \
  python3 scripts/generate_manifest.py --check
GITHUB_REPOSITORY="Mohit-Bhole/fastfetch-atelier" GITHUB_REF_NAME="42/merge" \
  python3 scripts/generate_manifest.py --check

echo "==> 3. Portable launcher, state, Python-free & security suite"
bash scripts/test_launcher.sh

echo "==> 4. Frontend syntax & security regression tests"
if command -v node >/dev/null 2>&1; then
  node --check app.js
  node - <<'JS'
const fs = require("fs");
const assert = require("assert");
const src = fs.readFileSync("app.js", "utf8");
assert(!src.includes("uploadModeText.innerHTML"), "Unsafe uploadModeText.innerHTML found");

function makeNode(tag) {
  return { tag, style: {}, textContent: "", children: [], appendChild(c) { this.children.push(c); return c; } };
}
const mockDoc = {
  createElement: (tag) => makeNode(tag),
  createDocumentFragment: () => makeNode("#frag"),
  createTextNode: (text) => ({ tag: "#text", textContent: text }),
};
const start = src.indexOf("const FASTFETCH_PALETTE");
const end = src.indexOf("function buildAsciiCategoryChips");
const { renderArtworkToFragment } = new Function("document", src.slice(start, end) + "\nreturn { renderArtworkToFragment };")(mockDoc);

const ansi = renderArtworkToFragment("\x1b[1;38;5;196mOK\x1b[2J\x1b[0m", { ansi: true });
assert.strictEqual(ansi.children[0].textContent, "OK");
assert.strictEqual(ansi.children[0].style.fontWeight, "700");

const ph = renderArtworkToFragment("$HOME $1ok", { ansi: false });
assert.strictEqual(ph.children[0].textContent, "$HOME ");
assert.strictEqual(ph.children[1].textContent, "ok");

// Regression 15: corrupted localStorage favorites must not throw at init
const favHelperMatch = src.match(/function readFavorites\(\)[\s\S]*?\n  \}/);
assert(favHelperMatch, "Missing safe readFavorites() helper in app.js");
const readFavorites = new Function("localStorage", "STORAGE", favHelperMatch[0] + "\nreturn readFavorites;")(
  { getItem: () => "{not-json" },
  { FAVS: "ff_favorites" }
);
assert.deepStrictEqual(readFavorites(), []);

// Regression 16: generated snippets must match default install dir and kitty logo type
assert(!src.includes("~/.config/fastfetch/"), "Snippet still hardcodes ~/.config/fastfetch/");
assert(!src.includes('"kitty-direct"'), "Snippet still uses kitty-direct instead of kitty");
assert(src.includes("~/.local/share/fastfetch-atelier/"), "Snippet missing default install dir");

// Regression 17: previewImage.onerror handler and guarded clipboard copy helper
assert(src.includes("el.previewImage.onerror"), "Missing el.previewImage.onerror handler");
const clipHelperMatch = src.match(/async function copyText\([\s\S]*?\n  \}/);
assert(clipHelperMatch, "Missing guarded copyText() helper in app.js");
const directClipCalls = src.match(/navigator\.clipboard\.writeText\(/g) || [];
assert.strictEqual(directClipCalls.length, 1, `Expected only copyText() to call navigator.clipboard.writeText, found ${directClipCalls.length}`);

// Regression S4: uploadThumb blob URL revoked and upload filename rejects traversal/slashes
assert(src.includes("revokeObjectURL(lastUploadThumbUrl)"), "Missing revokeObjectURL for uploadThumb");
const safeNameMatch = src.match(/function isSafeUploadName\([\s\S]*?\n  \}/);
assert(safeNameMatch, "Missing isSafeUploadName() helper in app.js");
const isSafeUploadName = new Function(safeNameMatch[0] + "\nreturn isSafeUploadName;")();
assert.strictEqual(isSafeUploadName("sticker.png"), true);
assert.strictEqual(isSafeUploadName("../evil.png"), false);
assert.strictEqual(isSafeUploadName("a/b.png"), false);
assert.strictEqual(isSafeUploadName("a\\b.png"), false);
console.log("  PASS: app.js ANSI, placeholder, and XSS checks");
JS
else
  echo "  SKIP: node not installed"
fi

echo "All validation checks passed."
