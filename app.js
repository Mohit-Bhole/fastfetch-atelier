(() => {
  "use strict";

  const STORAGE = {
    THEME: "ff_theme",
    SEED: "ff_seed",
    FAVS: "ff_favorites",
    REPO: "ff_gh_repo",
    BRANCH: "ff_gh_branch",
    TOKEN: "ff_gh_token",
    DENSITY: "ff_density",
  };

  const ALLOWED_EXT = /\.(png|jpe?g|webp|gif|svg)$/i;

  function detectRepoFromLocation() {
    const { hostname, pathname } = window.location;
    if (hostname.endsWith(".github.io")) {
      const owner = hostname.replace(/\.github\.io$/, "");
      const repoName = pathname.split("/").filter(Boolean)[0];
      if (owner && repoName) return `${owner}/${repoName}`;
    }
    return "";
  }

  function readFavorites() {
    try {
      const parsed = JSON.parse(localStorage.getItem(STORAGE.FAVS) || "[]");
      return Array.isArray(parsed) ? parsed : [];
    } catch {
      return [];
    }
  }

  const state = {
    activeTab: "stickers",
    stickers: [],
    ascii: [],
    asciiFiltered: [],
    asciiCategory: "all",
    asciiFormat: "all",
    asciiSort: "name-asc",
    asciiCache: new Map(),
    asciiModalIndex: -1,
    configs: [],
    configsFiltered: [],
    configCache: new Map(),
    configModalIndex: -1,
    filtered: [],
    favorites: new Set(readFavorites()),
    selected: new Set(),
    selectMode: false,
    filter: "all",
    sort: "name-asc",
    search: "",
    density: localStorage.getItem(STORAGE.DENSITY) || "comfortable",
    previewIndex: -1,
    uploadQueue: [],
    imagesDir: "images",
    repo: localStorage.getItem(STORAGE.REPO) || detectRepoFromLocation(),
    branch: localStorage.getItem(STORAGE.BRANCH) || "main",
    token: localStorage.getItem(STORAGE.TOKEN) || "",
  };

  const $ = (id) => document.getElementById(id);
  const el = {
    grid: $("stickerGrid"),
    asciiGrid: $("asciiGrid"),
    configsGrid: $("configsGrid"),
    stickerControlsBar: $("stickerControlsBar"),
    asciiControlsBar: $("asciiControlsBar"),
    asciiCategoryChips: $("asciiCategoryChips"),
    asciiSortSelect: $("asciiSortSelect"),
    asciiDialog: $("asciiDialog"),
    asciiModalTitle: $("asciiModalTitle"),
    asciiModalBadge: $("asciiModalBadge"),
    asciiModalPre: $("asciiModalPre"),
    empty: $("emptyState"),
    status: $("statusBanner"),
    searchInput: $("searchInput"),
    clearSearchBtn: $("clearSearchBtn"),
    sortSelect: $("sortSelect"),
    countAll: $("countAll"),
    countFav: $("countFav"),
    selectModeBtn: $("selectModeBtn"),
    selectionBar: $("selectionBar"),
    selectionCount: $("selectionCount"),
    selectAllBtn: $("selectAllBtn"),
    clearSelectionBtn: $("clearSelectionBtn"),
    downloadZipBtn: $("downloadZipBtn"),
    themeToggleBtn: $("themeToggleBtn"),
    themeIcon: $("themeIcon"),
    githubSyncBtn: $("githubSyncBtn"),
    syncBtnLabel: $("syncBtnLabel"),
    repoSubtitle: $("repoSubtitle"),
    snackbar: $("snackbar"),
    // Preview dialog
    previewDialog: $("previewDialog"),
    previewTitle: $("previewTitle"),
    previewBadge: $("previewBadge"),
    previewStage: $("previewStage"),
    previewImage: $("previewImage"),
    fastfetchMockup: $("fastfetchMockup"),
    mockupLogo: $("mockupLogo"),
    previewFavBtn: $("previewFavBtn"),
    previewDownloadBtn: $("previewDownloadBtn"),
    previewCopyImgBtn: $("previewCopyImgBtn"),
    previewDeleteBtn: $("previewDeleteBtn"),
    metaPath: $("metaPath"),
    metaSize: $("metaSize"),
    metaDims: $("metaDims"),
    configSnippet: $("configSnippet"),
    // Add dialog
    addDialog: $("addDialog"),
    dropZone: $("dropZone"),
    fileInput: $("fileInput"),
    uploadPreviewWrap: $("uploadPreviewWrap"),
    uploadThumb: $("uploadThumb"),
    uploadFilename: $("uploadFilename"),
    convertPngCheck: $("convertPngCheck"),
    compressPresetSelect: $("compressPresetSelect"),
    uploadQueueNote: $("uploadQueueNote"),
    uploadModeText: $("uploadModeText"),
    submitAddBtn: $("submitAddBtn"),
    submitAddLabel: $("submitAddLabel"),
    // Sync dialog
    syncDialog: $("syncDialog"),
    repoInput: $("repoInput"),
    branchInput: $("branchInput"),
    tokenInput: $("tokenInput"),
  };

  let snackTimer = null;
  function toast(msg) {
    el.snackbar.textContent = msg;
    el.snackbar.classList.add("show");
    clearTimeout(snackTimer);
    snackTimer = setTimeout(() => el.snackbar.classList.remove("show"), 3000);
  }

  async function copyText(text, successMsg, failMsg = "Clipboard copy failed") {
    try {
      await navigator.clipboard.writeText(text);
      toast(successMsg);
    } catch {
      toast(failMsg);
    }
  }

  function formatBytes(bytes) {
    if (!bytes && bytes !== 0) return "—";
    if (bytes < 1024) return `${bytes} B`;
    if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
    return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
  }

  function encodeImagePath(name) {
    return `${state.imagesDir}/${encodeURIComponent(name)}`;
  }

  function applyTheme(theme, seed) {
    document.documentElement.setAttribute("data-theme", theme);
    document.documentElement.setAttribute("data-seed", seed);
    el.themeIcon.textContent = theme === "dark" ? "light_mode" : "dark_mode";
    localStorage.setItem(STORAGE.THEME, theme);
    localStorage.setItem(STORAGE.SEED, seed);
  }

  function initTheme() {
    const theme = localStorage.getItem(STORAGE.THEME) || "dark";
    const seed = localStorage.getItem(STORAGE.SEED) || "violet";
    applyTheme(theme, seed);
    setDensity(state.density);
  }

  function setDensity(density) {
    state.density = density;
    localStorage.setItem(STORAGE.DENSITY, density);
    el.grid.className = `sticker-grid density-${density}`;
    document.querySelectorAll(".seg-item").forEach((btn) => {
      btn.classList.toggle("active", btn.dataset.density === density);
    });
  }

  function updateSyncUI() {
    const repoLabel = state.repo || "Local repository";
    el.repoSubtitle.textContent = `${repoLabel} · ${state.imagesDir}/`;
    el.syncBtnLabel.textContent = state.token ? "GitHub Connected" : "GitHub Sync";
    $("addDialogTitle").textContent = `Add Sticker to ${state.imagesDir}/`;
    $("uploadFilenameLabel").textContent = `Filename in ${state.imagesDir}/`;
    el.uploadModeText.textContent = "";
    if (state.token) {
      el.uploadModeText.append(
        document.createTextNode("Connected to "),
        Object.assign(document.createElement("strong"), { textContent: state.repo }),
        document.createTextNode(` (${state.branch}). Collaborators with write access can commit directly to `),
        Object.assign(document.createElement("code"), { textContent: `${state.imagesDir}/` }),
        document.createTextNode(".")
      );
    } else {
      el.uploadModeText.append(
        Object.assign(document.createElement("strong"), { textContent: "Collaborator access required:" }),
        document.createTextNode(" Connect a GitHub token with write access in "),
        Object.assign(document.createElement("strong"), { textContent: "GitHub Sync" }),
        document.createTextNode(" to upload directly to "),
        Object.assign(document.createElement("code"), { textContent: `${state.imagesDir}/` }),
        document.createTextNode(", or add here for local session preview only.")
      );
    }
  }

  async function fetchManifest() {
    try {
      const res = await fetch(`./stickers.json?t=${Date.now()}`);
      if (!res.ok) return null;
      return await res.json();
    } catch {
      return null;
    }
  }

  async function loadStickers() {
    el.status.classList.add("hidden");
    const manifest = await fetchManifest();
    if (manifest) {
      if (manifest.directory) state.imagesDir = manifest.directory;
      if (!localStorage.getItem(STORAGE.REPO) && !state.repo && manifest.repo) state.repo = manifest.repo;
      if (!localStorage.getItem(STORAGE.BRANCH) && manifest.branch) state.branch = manifest.branch;
      updateSyncUI();
    }

    let loaded = [];
    if (state.token && state.repo) {
      try {
        const res = await fetch(
          `https://api.github.com/repos/${state.repo}/contents/${encodeURIComponent(state.imagesDir)}?ref=${encodeURIComponent(state.branch)}`,
          {
            headers: {
              Authorization: `Bearer ${state.token}`,
              Accept: "application/vnd.github+json",
            },
          }
        );
        if (!res.ok) throw new Error(`GitHub API ${res.status}`);
        const items = await res.json();
        const activeName = manifest?.active || null;
        loaded = items
          .filter((item) => item.type === "file" && ALLOWED_EXT.test(item.name) && item.name !== "active.png")
          .map((item) => ({
            name: item.name,
            path: `${state.imagesDir}/${item.name}`,
            url: item.download_url || encodeImagePath(item.name),
            size: item.size,
            sha: item.sha,
            active: item.name === activeName,
            source: "github",
          }));
      } catch (err) {
        toast(`GitHub sync fallback: ${err.message}`);
      }
    }

    if (loaded.length === 0) {
      if (manifest) {
        loaded = (manifest.stickers || []).map((s) => ({
          ...s,
          url: encodeImagePath(s.name),
          thumbUrl: s.thumbnail ? `./${s.thumbnail}` : null,
          source: "manifest",
        }));
      } else {
        el.status.textContent = `Could not load stickers.json. If opening via file://, run a local server (e.g. python3 -m http.server).`;
        el.status.classList.remove("hidden");
      }
    }

    state.stickers = loaded;
    $("tabCountStickers").textContent = loaded.length;
    await loadExtraCollections();
    applyFilters();
  }

  async function loadExtraCollections() {
    try {
      const [asciiRes, cfgRes] = await Promise.all([
        fetch(`./ascii.json?t=${Date.now()}`).catch(() => null),
        fetch(`./configs.json?t=${Date.now()}`).catch(() => null),
      ]);
      if (asciiRes && asciiRes.ok) {
        const d = await asciiRes.json();
        state.ascii = d.ascii || [];
      }
      if (cfgRes && cfgRes.ok) {
        const d = await cfgRes.json();
        state.configs = d.configs || [];
      }
    } catch {
      // Optional manifests
    }
    $("tabCountAscii").textContent = state.ascii.length;
    $("tabCountConfigs").textContent = state.configs.length;
    buildAsciiCategoryChips();
  }

  // Documented FastFetch preview palette for $1-$9 color placeholders
  const FASTFETCH_PALETTE = {
    1: "#56d4dd", // primary (cyan)
    2: "#f1f5f9", // secondary (bright white)
    3: "#60a5fa", // blue
    4: "#4ade80", // green
    5: "#facc15", // yellow
    6: "#f87171", // red
    7: "#e879f9", // magenta
    8: "#94a3b8", // muted gray
    9: "#ffffff", // white
  };

  const ANSI_16 = [
    "#1e222a", "#e06c75", "#98c379", "#e5c07b",
    "#61afef", "#c678dd", "#56b6c2", "#abb2bf",
    "#5c6370", "#ff7b86", "#b5e890", "#ffd68a",
    "#7ec8ff", "#e29bff", "#72e3f0", "#ffffff",
  ];

  function ansi256ToCss(n) {
    if (!Number.isInteger(n) || n < 0 || n > 255) return null;
    if (n < 16) return ANSI_16[n];
    if (n < 232) {
      const idx = n - 16;
      const levels = [0, 95, 135, 175, 215, 255];
      const r = levels[Math.floor(idx / 36)];
      const g = levels[Math.floor((idx % 36) / 6)];
      const b = levels[idx % 6];
      return `rgb(${r},${g},${b})`;
    }
    const v = 8 + (n - 232) * 10;
    return `rgb(${v},${v},${v})`;
  }

  function appendStyledText(frag, text, style) {
    if (!text) return;
    const hasStyle =
      style.fg || style.bg || style.bold || style.dim ||
      style.italic || style.underline || style.inverse;
    if (!hasStyle) {
      frag.appendChild(document.createTextNode(text));
      return;
    }
    const span = document.createElement("span");
    let fg = style.fg;
    let bg = style.bg;
    if (style.inverse) {
      const tmp = fg || "#e2e8f0";
      fg = bg || "#0c0e14";
      bg = tmp;
    }
    if (fg) span.style.color = fg;
    if (bg) span.style.backgroundColor = bg;
    if (style.bold) span.style.fontWeight = "700";
    if (style.dim) span.style.opacity = "0.65";
    if (style.italic) span.style.fontStyle = "italic";
    if (style.underline) span.style.textDecoration = "underline";
    span.textContent = text;
    frag.appendChild(span);
  }

  function applySgrParams(params, style) {
    const codes = params === "" ? [0] : params.split(";").map((x) => (x === "" ? 0 : Number(x)));
    for (let i = 0; i < codes.length; i++) {
      const c = codes[i];
      if (!Number.isInteger(c)) continue;
      if (c === 0) {
        style.fg = null; style.bg = null; style.bold = false;
        style.dim = false; style.italic = false; style.underline = false; style.inverse = false;
      } else if (c === 1) style.bold = true;
      else if (c === 2) style.dim = true;
      else if (c === 3) style.italic = true;
      else if (c === 4) style.underline = true;
      else if (c === 7) style.inverse = true;
      else if (c === 22) { style.bold = false; style.dim = false; }
      else if (c === 23) style.italic = false;
      else if (c === 24) style.underline = false;
      else if (c === 27) style.inverse = false;
      else if (c >= 30 && c <= 37) style.fg = ANSI_16[c - 30];
      else if (c === 39) style.fg = null;
      else if (c >= 40 && c <= 47) style.bg = ANSI_16[c - 40];
      else if (c === 49) style.bg = null;
      else if (c >= 90 && c <= 97) style.fg = ANSI_16[8 + (c - 90)];
      else if (c >= 100 && c <= 107) style.bg = ANSI_16[8 + (c - 100)];
      else if ((c === 38 || c === 48) && i + 1 < codes.length) {
        const mode = codes[i + 1];
        if (mode === 5 && i + 2 < codes.length) {
          const css = ansi256ToCss(codes[i + 2]);
          if (css) { if (c === 38) style.fg = css; else style.bg = css; }
          i += 2;
        } else if (mode === 2 && i + 4 < codes.length) {
          const r = codes[i + 2], g = codes[i + 3], b = codes[i + 4];
          if ([r, g, b].every((v) => Number.isInteger(v) && v >= 0 && v <= 255)) {
            const css = `rgb(${r},${g},${b})`;
            if (c === 38) style.fg = css; else style.bg = css;
          }
          i += 4;
        }
      }
    }
  }

  function renderArtworkToFragment(rawText, item) {
    const text = rawText.replace(/\r\n/g, "\n").replace(/\r/g, "\n");
    const frag = document.createDocumentFragment();
    const style = { fg: null, bg: null, bold: false, dim: false, italic: false, underline: false, inverse: false };
    const usePlaceholders = !item?.ansi && /\$[1-9]/.test(text);

    const tokenRe = /\x1b(?:\[([0-9;?]*)([A-Za-z@~])|\][^\x07\x1b]*(?:\x07|\x1b\\)|.)|(\$[1-9])/g;
    let last = 0;
    let m;
    while ((m = tokenRe.exec(text)) !== null) {
      if (m.index > last) {
        appendStyledText(frag, text.slice(last, m.index), style);
      }
      if (m[3]) {
        if (usePlaceholders) {
          const num = Number(m[3][1]);
          style.fg = FASTFETCH_PALETTE[num] || null;
          style.bold = num === 1 || num === 2;
        } else {
          appendStyledText(frag, m[3], style);
        }
      } else if (m[2] === "m" && /^[0-9;]*$/.test(m[1] || "")) {
        applySgrParams(m[1] || "", style);
      }
      last = tokenRe.lastIndex;
    }
    if (last < text.length) {
      appendStyledText(frag, text.slice(last), style);
    }
    return frag;
  }

  function buildAsciiCategoryChips() {
    if (!el.asciiCategoryChips) return;
    const counts = new Map();
    for (const a of state.ascii) {
      counts.set(a.category, (counts.get(a.category) || 0) + 1);
    }
    const cats = ["all", ...[...counts.keys()].sort()];
    el.asciiCategoryChips.innerHTML = "";
    for (const cat of cats) {
      const btn = document.createElement("button");
      btn.className = `m3-chip${state.asciiCategory === cat ? " active" : ""}`;
      btn.dataset.asciiCat = cat;
      const count = cat === "all" ? state.ascii.length : counts.get(cat);
      btn.innerHTML = `<span>${cat === "all" ? "All" : escapeHtml(cat)}</span><span class="chip-count">${count}</span>`;
      btn.addEventListener("click", () => {
        state.asciiCategory = cat;
        buildAsciiCategoryChips();
        renderAsciiGrid();
      });
      el.asciiCategoryChips.appendChild(btn);
    }
  }

  const MAX_CONCURRENT_ASCII = 4;
  const asciiFetchQueue = [];
  let activeAsciiFetches = 0;
  let asciiObserver = null;

  function pumpAsciiQueue() {
    while (activeAsciiFetches < MAX_CONCURRENT_ASCII && asciiFetchQueue.length > 0) {
      const job = asciiFetchQueue.shift();
      if (!job.pre.isConnected && !state.asciiCache.has(job.item.path)) continue;
      activeAsciiFetches++;
      fetchAsciiText(job.item)
        .then((txt) => {
          if (job.pre.isConnected) {
            job.pre.textContent = "";
            job.pre.appendChild(renderArtworkToFragment(txt, job.item));
          }
        })
        .catch(() => {
          if (job.pre.isConnected) job.pre.textContent = "Failed to load artwork";
        })
        .finally(() => {
          activeAsciiFetches--;
          pumpAsciiQueue();
        });
    }
  }

  async function fetchAsciiText(item) {
    if (state.asciiCache.has(item.path)) return state.asciiCache.get(item.path);
    const res = await fetch(`./${item.path}`);
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const txt = await res.text();
    state.asciiCache.set(item.path, txt);
    return txt;
  }

  function enqueueAsciiPreview(item, pre) {
    if (state.asciiCache.has(item.path)) {
      pre.textContent = "";
      pre.appendChild(renderArtworkToFragment(state.asciiCache.get(item.path), item));
      return;
    }
    asciiFetchQueue.push({ item, pre });
    pumpAsciiQueue();
  }

  const SEARCH_PLACEHOLDERS = {
    stickers: "Search stickers by name...",
    ascii: "Search artwork by name, artist, or category...",
    configs: "Search configurations by name...",
  };

  function switchTab(tab) {
    state.activeTab = tab;
    el.searchInput.placeholder = SEARCH_PLACEHOLDERS[tab] || SEARCH_PLACEHOLDERS.stickers;
    document.querySelectorAll(".m3-tab").forEach((t) => {
      const active = t.dataset.tab === tab;
      t.classList.toggle("active", active);
      t.setAttribute("aria-selected", String(active));
    });
    el.stickerControlsBar.classList.toggle("hidden", tab !== "stickers");
    el.asciiControlsBar.classList.toggle("hidden", tab !== "ascii");
    el.selectionBar.classList.toggle("hidden", tab !== "stickers" || !state.selectMode);
    el.grid.classList.toggle("hidden", tab !== "stickers");
    el.asciiGrid.classList.toggle("hidden", tab !== "ascii");
    el.configsGrid.classList.toggle("hidden", tab !== "configs");
    $("addStickerFab").classList.toggle("hidden", tab !== "stickers");

    if (tab === "stickers") applyFilters();
    else if (tab === "ascii") renderAsciiGrid();
    else renderConfigsGrid();
  }

  function filterAndSortAscii() {
    const q = state.search.trim().toLowerCase();
    const list = state.ascii.filter((a) => {
      if (state.asciiCategory !== "all" && a.category !== state.asciiCategory) return false;
      if (state.asciiFormat === "ansi" && !a.ansi) return false;
      if (state.asciiFormat === "plain" && a.ansi) return false;
      if (!q) return true;
      return (
        a.name.toLowerCase().includes(q) ||
        a.category.toLowerCase().includes(q) ||
        (a.artist || "").toLowerCase().includes(q) ||
        (a.license || "").toLowerCase().includes(q)
      );
    });

    list.sort((a, b) => {
      switch (state.asciiSort) {
        case "name-desc":
          return b.name.localeCompare(a.name, undefined, { sensitivity: "base" });
        case "width-desc":
          return (b.width || 0) - (a.width || 0);
        case "height-desc":
          return (b.height || 0) - (a.height || 0);
        case "size-desc":
          return (b.size || 0) - (a.size || 0);
        case "name-asc":
        default:
          return a.name.localeCompare(b.name, undefined, { sensitivity: "base" });
      }
    });
    state.asciiFiltered = list;
    return list;
  }

  function renderAsciiGrid() {
    if (asciiObserver) {
      asciiObserver.disconnect();
      asciiObserver = null;
    }
    asciiFetchQueue.length = 0;

    const list = filterAndSortAscii();
    el.asciiGrid.innerHTML = "";
    el.empty.classList.toggle("hidden", list.length > 0);
    if (!list.length) return;

    const frag = document.createDocumentFragment();
    const pendingObserve = [];

    list.forEach((item, idx) => {
      const card = document.createElement("article");
      card.className = "ascii-card";
      card.tabIndex = 0;
      card.setAttribute("role", "button");
      card.setAttribute("aria-label", `Preview ${item.name}`);

      const stage = document.createElement("div");
      stage.className = "ascii-card-stage";

      const badges = document.createElement("div");
      badges.className = "ascii-card-badges";
      if (item.ansi) {
        const b = document.createElement("span");
        b.className = "ansi-pill";
        b.textContent = "ANSI";
        badges.appendChild(b);
      }

      const pre = document.createElement("pre");
      pre.className = "ascii-card-pre";
      pre.textContent = "Loading preview…";

      stage.append(badges, pre);

      const body = document.createElement("div");
      body.className = "card-body";
      body.innerHTML = `
        <div class="card-meta">
          <div class="card-title" title="${escapeHtml(item.name)}">${escapeHtml(item.name)}</div>
          <div class="card-sub">${escapeHtml(item.category)} · ${item.width}×${item.height} · ${escapeHtml((item.format || "txt").toUpperCase())}</div>
        </div>
        <div class="card-actions">
          <button class="icon-btn small copy-art-btn" title="Copy artwork" aria-label="Copy artwork"><span class="material-symbols-rounded">content_copy</span></button>
          <button class="icon-btn small dl-art-btn" title="Download file" aria-label="Download artwork"><span class="material-symbols-rounded">download</span></button>
        </div>
      `;

      card.append(stage, body);
      frag.appendChild(card);

      card.querySelector(".copy-art-btn").addEventListener("click", async (e) => {
        e.stopPropagation();
        try {
          const txt = await fetchAsciiText(item);
          await copyText(txt, `Copied ${item.name}`, `Failed to copy ${item.name}`);
        } catch {
          toast(`Failed to copy ${item.name}`);
        }
      });

      card.querySelector(".dl-art-btn").addEventListener("click", async (e) => {
        e.stopPropagation();
        try {
          const txt = await fetchAsciiText(item);
          triggerDownload(new Blob([txt], { type: "text/plain;charset=utf-8" }), item.name);
        } catch {
          toast(`Failed to download ${item.name}`);
        }
      });

      card.addEventListener("click", () => openAsciiModal(idx));
      card.addEventListener("keydown", (e) => {
        if (e.key === "Enter" || e.key === " ") {
          e.preventDefault();
          openAsciiModal(idx);
        }
      });

      pendingObserve.push({ card, item, pre });
    });

    el.asciiGrid.appendChild(frag);

    if ("IntersectionObserver" in window) {
      asciiObserver = new IntersectionObserver(
        (entries) => {
          for (const entry of entries) {
            if (!entry.isIntersecting) continue;
            const match = pendingObserve.find((x) => x.card === entry.target);
            if (match) {
              asciiObserver.unobserve(entry.target);
              enqueueAsciiPreview(match.item, match.pre);
            }
          }
        },
        { rootMargin: "200px 0px" }
      );
      pendingObserve.forEach((x) => asciiObserver.observe(x.card));
    } else {
      pendingObserve.forEach((x) => enqueueAsciiPreview(x.item, x.pre));
    }
  }

  async function openAsciiModal(index) {
    if (index < 0 || index >= state.asciiFiltered.length) return;
    state.asciiModalIndex = index;
    const item = state.asciiFiltered[index];

    el.asciiModalTitle.textContent = item.name;
    el.asciiModalBadge.classList.toggle("hidden", !item.ansi);
    $("asciiMetaCat").textContent = item.category || "—";
    $("asciiMetaDims").textContent = `${item.width} × ${item.height} (${item.sizeTier || "—"})`;
    $("asciiMetaFmt").textContent = (item.format || "txt").toUpperCase();
    $("asciiMetaEnc").textContent = item.originalEncoding && item.originalEncoding !== item.encoding
      ? `${item.encoding || "utf-8"} (from ${item.originalEncoding})`
      : item.encoding || "utf-8";
    $("asciiMetaArtist").textContent = item.artist || "—";
    $("asciiMetaLicense").textContent = item.license || "—";

    const srcEl = $("asciiMetaSource");
    srcEl.textContent = "";
    if (item.source && /^https?:\/\//i.test(item.source)) {
      const a = document.createElement("a");
      a.href = item.source;
      a.target = "_blank";
      a.rel = "noopener noreferrer";
      a.textContent = "Upstream Source ↗";
      srcEl.appendChild(a);
    } else {
      srcEl.textContent = item.source || "—";
    }

    const licLink = $("asciiLicenseLink");
    if (item.licenseFile) {
      licLink.href = `./${item.licenseFile}`;
      licLink.classList.remove("hidden");
    } else {
      licLink.classList.add("hidden");
    }

    $("asciiConfigSnippet").textContent = JSON.stringify(
      {
        logo: {
          type: "file",
          source: `~/.local/share/fastfetch-atelier/${item.path}`,
        },
      },
      null,
      2
    );

    el.asciiModalPre.textContent = "Loading…";
    if (!el.asciiDialog.open) el.asciiDialog.showModal();

    try {
      const txt = await fetchAsciiText(item);
      if (state.asciiFiltered[state.asciiModalIndex]?.path === item.path) {
        el.asciiModalPre.textContent = "";
        el.asciiModalPre.appendChild(renderArtworkToFragment(txt, item));
      }
    } catch {
      el.asciiModalPre.textContent = "Failed to load artwork.";
    }
  }

  async function fetchConfigText(item) {
    if (state.configCache.has(item.path)) return state.configCache.get(item.path);
    const res = await fetch(`./${item.path}`);
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const txt = await res.text();
    state.configCache.set(item.path, txt);
    return txt;
  }

  function renderConfigsGrid() {
    const q = state.search.trim().toLowerCase();
    const list = state.configs.filter(
      (c) =>
        !q ||
        c.name.toLowerCase().includes(q) ||
        (c.displayName || "").toLowerCase().includes(q) ||
        c.path.toLowerCase().includes(q)
    );
    state.configsFiltered = list;
    el.configsGrid.innerHTML = "";
    el.empty.classList.toggle("hidden", list.length > 0);

    const frag = document.createDocumentFragment();
    list.forEach((item, idx) => {
      const card = document.createElement("article");
      card.className = "config-card";
      card.tabIndex = 0;
      card.setAttribute("role", "button");
      card.setAttribute("aria-label", `Preview ${item.displayName || item.filename}`);

      const hasShot = Boolean(item.screenshot);
      const title = item.displayName || item.filename;
      card.innerHTML = `
        ${
          hasShot
            ? `<div class="config-shot-thumb"><img loading="lazy" decoding="async" src="./${escapeHtml(item.screenshot)}" alt="${escapeHtml(title)} Kitty terminal screenshot" width="1280" height="720" /></div>`
            : `<pre class="text-card-pre">Loading…</pre>`
        }
        <div class="card-body">
          <div class="card-meta">
            <div class="card-title" title="${escapeHtml(item.filename)}">${escapeHtml(title)}</div>
            <div class="card-sub">${escapeHtml(item.filename)} · ${item.modules} modules</div>
          </div>
          <div class="card-actions">
            <button class="icon-btn small copy-cfg-btn" title="Copy JSONC" aria-label="Copy JSONC"><span class="material-symbols-rounded">content_copy</span></button>
            <button class="icon-btn small dl-cfg-btn" title="Download" aria-label="Download preset"><span class="material-symbols-rounded">download</span></button>
          </div>
        </div>
      `;

      if (!hasShot) {
        const pre = card.querySelector(".text-card-pre");
        fetchConfigText(item).then((txt) => { pre.textContent = txt; }).catch(() => { pre.textContent = "Failed to load"; });
      }

      card.querySelector(".copy-cfg-btn").addEventListener("click", async (e) => {
        e.stopPropagation();
        try {
          const txt = await fetchConfigText(item);
          await copyText(txt, `Copied ${item.filename}`, `Failed to copy ${item.filename}`);
        } catch {
          toast(`Failed to copy ${item.filename}`);
        }
      });

      card.querySelector(".dl-cfg-btn").addEventListener("click", async (e) => {
        e.stopPropagation();
        try {
          const txt = await fetchConfigText(item);
          triggerDownload(new Blob([txt], { type: "application/json" }), item.filename);
        } catch {
          toast(`Failed to download ${item.filename}`);
        }
      });

      card.addEventListener("click", () => openConfigModal(idx));
      card.addEventListener("keydown", (e) => {
        if (e.key === "Enter" || e.key === " ") {
          e.preventDefault();
          openConfigModal(idx);
        }
      });

      frag.appendChild(card);
    });
    el.configsGrid.appendChild(frag);
  }

  async function openConfigModal(index) {
    if (index < 0 || index >= state.configsFiltered.length) return;
    state.configModalIndex = index;
    const item = state.configsFiltered[index];
    const dialog = $("configDialog");

    $("configModalTitle").textContent = `${item.displayName || item.name} (${item.filename})`;
    $("cfgMetaPath").textContent = item.path;
    $("cfgMetaModules").textContent = String(item.modules);
    $("cfgMetaSize").textContent = formatBytes(item.size);
    $("cfgRunCmd").textContent =
      item.name === "ascii"
        ? `./launch.sh -m ascii -c ${item.name}`
        : `./launch.sh -c ${item.name}`;

    const shotWrap = $("configModalShotWrap");
    const shotImg = $("configModalShot");
    if (item.screenshot) {
      shotImg.src = `./${item.screenshot}`;
      shotImg.alt = `${item.displayName || item.name} Kitty terminal screenshot`;
      shotWrap.classList.remove("hidden");
    } else {
      shotWrap.classList.add("hidden");
    }

    const pre = $("configModalPre");
    pre.textContent = "Loading…";
    if (!dialog.open) dialog.showModal();

    try {
      const txt = await fetchConfigText(item);
      if (state.configsFiltered[state.configModalIndex]?.path === item.path) {
        pre.textContent = txt;
      }
    } catch {
      pre.textContent = "Failed to load configuration source.";
    }
  }

  const MAX_CONCURRENT_STICKERS = 6;
  const stickerImgQueue = [];
  let activeStickerLoads = 0;
  let stickerObserver = null;

  function pumpStickerImgQueue() {
    while (activeStickerLoads < MAX_CONCURRENT_STICKERS && stickerImgQueue.length > 0) {
      const img = stickerImgQueue.shift();
      if (!img.isConnected) continue;
      const targetSrc = img.dataset.src;
      if (!targetSrc) continue;
      activeStickerLoads++;
      const media = img.closest(".card-media");
      const fallbackSrc = img.dataset.fallback || "";

      const finish = () => {
        activeStickerLoads--;
        pumpStickerImgQueue();
      };

      img.addEventListener(
        "load",
        () => {
          img.classList.remove("img-pending", "img-error");
          if (media) media.classList.remove("is-loading");
          finish();
        },
        { once: true }
      );

      img.addEventListener(
        "error",
        () => {
          if (fallbackSrc && img.dataset.triedFallback !== "1" && img.getAttribute("src") !== fallbackSrc) {
            img.dataset.triedFallback = "1";
            img.src = fallbackSrc;
            return;
          }
          img.classList.remove("img-pending");
          img.classList.add("img-error");
          if (media) media.classList.remove("is-loading");
          finish();
        },
        { once: true }
      );

      img.src = targetSrc;
      img.removeAttribute("data-src");
    }
  }

  function enqueueStickerImg(img) {
    if (!img.dataset.src) return;
    stickerImgQueue.push(img);
    pumpStickerImgQueue();
  }

  function updateActiveFilterVisibility() {
    const activeChip = document.querySelector('.m3-chip[data-filter="active"]');
    if (!activeChip) return;
    const hasActive = state.stickers.some((s) => s.active);
    activeChip.classList.toggle("hidden", !hasActive);
    if (!hasActive && state.filter === "active") {
      state.filter = "all";
      document.querySelectorAll(".m3-chip[data-filter]").forEach((c) => c.classList.toggle("active", c.dataset.filter === "all"));
    }
  }

  function applyFilters() {
    updateActiveFilterVisibility();
    const q = state.search.trim().toLowerCase();
    let list = state.stickers.filter((s) => {
      if (q && !s.name.toLowerCase().includes(q)) return false;
      if (state.filter === "favorites" && !state.favorites.has(s.name)) return false;
      if (state.filter === "active" && !s.active) return false;
      return true;
    });

    list.sort((a, b) => {
      switch (state.sort) {
        case "name-desc":
          return b.name.localeCompare(a.name, undefined, { sensitivity: "base" });
        case "size-desc":
          return (b.size || 0) - (a.size || 0);
        case "size-asc":
          return (a.size || 0) - (b.size || 0);
        case "name-asc":
        default:
          return a.name.localeCompare(b.name, undefined, { sensitivity: "base" });
      }
    });

    state.filtered = list;
    el.countAll.textContent = state.stickers.length;
    el.countFav.textContent = state.stickers.filter((s) => state.favorites.has(s.name)).length;
    renderGrid();
  }

  function renderGrid() {
    if (stickerObserver) {
      stickerObserver.disconnect();
      stickerObserver = null;
    }
    stickerImgQueue.length = 0;

    el.grid.innerHTML = "";
    el.empty.classList.toggle("hidden", state.filtered.length > 0);

    const frag = document.createDocumentFragment();
    const imgsToObserve = [];

    state.filtered.forEach((sticker, idx) => {
      const card = document.createElement("article");
      const isSelected = state.selected.has(sticker.name);
      const isFav = state.favorites.has(sticker.name);
      card.className = `sticker-card${isSelected ? " selected" : ""}`;
      card.dataset.index = idx;
      card.dataset.name = sticker.name;

      const preferredSrc = escapeHtml(sticker.thumbUrl || sticker.url);
      const fallbackSrc = escapeHtml(sticker.url);
      const dimsAttr = sticker.width && sticker.height ? ` width="${sticker.width}" height="${sticker.height}"` : "";
      const imgStyle = sticker.width && sticker.height ? ` style="aspect-ratio: ${sticker.width} / ${sticker.height}"` : "";

      card.innerHTML = `
        <div class="card-media is-loading">
          <img class="img-pending" loading="lazy" decoding="async"${dimsAttr}${imgStyle} data-src="${preferredSrc}" data-fallback="${fallbackSrc}" alt="${escapeHtml(sticker.name)}" />
          <div class="card-badges">
            ${sticker.active ? `<span class="m3-badge">Active</span>` : ""}
            ${sticker.source === "local" ? `<span class="m3-badge">Local</span>` : ""}
          </div>
          ${
            state.selectMode
              ? `<div class="card-check">${isSelected ? '<span class="material-symbols-rounded" style="font-size:16px">check</span>' : ""}</div>`
              : ""
          }
        </div>
        <div class="card-body">
          <div class="card-meta">
            <div class="card-title" title="${escapeHtml(sticker.name)}">${escapeHtml(sticker.name)}</div>
            <div class="card-sub">${formatBytes(sticker.size)}</div>
          </div>
          <div class="card-actions">
            <button class="icon-btn small fav-btn ${isFav ? "fav-active" : ""}" title="Favorite" aria-label="Toggle favorite">
              <span class="material-symbols-rounded">favorite</span>
            </button>
            <button class="icon-btn small dl-btn" title="Download" aria-label="Download sticker">
              <span class="material-symbols-rounded">download</span>
            </button>
          </div>
        </div>
      `;

      card.addEventListener("click", (e) => {
        if (e.target.closest(".fav-btn")) {
          e.stopPropagation();
          toggleFavorite(sticker.name);
          return;
        }
        if (e.target.closest(".dl-btn")) {
          e.stopPropagation();
          downloadSticker(sticker);
          return;
        }
        if (state.selectMode) {
          toggleSelect(sticker.name);
        } else {
          openPreview(idx);
        }
      });

      imgsToObserve.push(card.querySelector("img"));
      frag.appendChild(card);
    });

    el.grid.appendChild(frag);
    updateSelectionBar();

    if ("IntersectionObserver" in window) {
      stickerObserver = new IntersectionObserver(
        (entries) => {
          for (const entry of entries) {
            if (!entry.isIntersecting) continue;
            stickerObserver.unobserve(entry.target);
            enqueueStickerImg(entry.target);
          }
        },
        { rootMargin: "300px 0px" }
      );
      imgsToObserve.forEach((img) => stickerObserver.observe(img));
    } else {
      imgsToObserve.forEach((img) => enqueueStickerImg(img));
    }
  }

  function escapeHtml(str) {
    return str.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  }

  function toggleFavorite(name) {
    if (state.favorites.has(name)) state.favorites.delete(name);
    else state.favorites.add(name);
    localStorage.setItem(STORAGE.FAVS, JSON.stringify([...state.favorites]));
    const isFav = state.favorites.has(name);
    el.countFav.textContent = state.stickers.filter((s) => state.favorites.has(s.name)).length;
    if (state.filter === "favorites") {
      applyFilters();
    } else {
      const card = el.grid.querySelector(`.sticker-card[data-name="${CSS.escape(name)}"]`);
      const favBtn = card?.querySelector(".fav-btn");
      if (favBtn) favBtn.classList.toggle("fav-active", isFav);
    }
    if (state.previewIndex >= 0 && state.filtered[state.previewIndex]?.name === name) {
      el.previewFavBtn.classList.toggle("fav-active", isFav);
    }
  }

  function toggleSelect(name) {
    if (state.selected.has(name)) state.selected.delete(name);
    else state.selected.add(name);
    const isSelected = state.selected.has(name);
    const card = el.grid.querySelector(`.sticker-card[data-name="${CSS.escape(name)}"]`);
    if (card) {
      card.classList.toggle("selected", isSelected);
      const check = card.querySelector(".card-check");
      if (check) {
        check.innerHTML = isSelected ? '<span class="material-symbols-rounded" style="font-size:16px">check</span>' : "";
      }
    }
    updateSelectionBar();
  }

  function updateSelectionBar() {
    el.selectionBar.classList.toggle("hidden", !state.selectMode);
    el.selectModeBtn.classList.toggle("active", state.selectMode);
    el.selectionCount.textContent = `${state.selected.size} selected`;
    el.downloadZipBtn.disabled = state.selected.size === 0;
  }

  async function downloadSticker(sticker) {
    try {
      const res = await fetch(sticker.url);
      const blob = await res.blob();
      triggerDownload(blob, sticker.name);
      toast(`Downloaded ${sticker.name}`);
    } catch {
      const a = document.createElement("a");
      a.href = sticker.url;
      a.download = sticker.name;
      a.click();
    }
  }

  function triggerDownload(blob, filename) {
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = filename;
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  }

  // Preview Modal
  function openPreview(index) {
    if (index < 0 || index >= state.filtered.length) return;
    state.previewIndex = index;
    const s = state.filtered[index];

    el.previewTitle.textContent = s.name;
    el.previewBadge.classList.toggle("hidden", !s.active);
    el.previewFavBtn.classList.toggle("fav-active", state.favorites.has(s.name));
    el.previewDeleteBtn.classList.toggle("hidden", !(state.token && s.sha));

    el.previewImage.src = s.url;
    el.previewImage.alt = s.name;
    el.mockupLogo.src = s.url;
    el.metaPath.textContent = s.path;
    el.metaSize.textContent = formatBytes(s.size);
    el.metaDims.textContent = "Loading…";

    el.previewImage.onload = () => {
      el.metaDims.textContent = `${el.previewImage.naturalWidth} × ${el.previewImage.naturalHeight} px`;
    };
    el.previewImage.onerror = () => {
      el.metaDims.textContent = "Unavailable";
    };

    el.configSnippet.textContent = JSON.stringify(
      {
        logo: {
          type: "kitty",
          source: `~/.local/share/fastfetch-atelier/${s.path}`,
          width: 28,
          height: 14,
        },
      },
      null,
      2
    );

    if (!el.previewDialog.open) el.previewDialog.showModal();
  }

  function setPreviewBg(bg) {
    document.querySelectorAll(".bg-pill").forEach((b) => b.classList.toggle("active", b.dataset.bg === bg));
    el.previewStage.className = `preview-stage bg-${bg}`;
    const isTerm = bg === "terminal";
    el.previewImage.classList.toggle("hidden", isTerm);
    el.fastfetchMockup.classList.toggle("hidden", !isTerm);
  }

  async function copyCurrentImage() {
    const s = state.filtered[state.previewIndex];
    if (!s) return;
    try {
      const img = new Image();
      img.crossOrigin = "anonymous";
      img.src = s.url;
      await img.decode();
      const canvas = document.createElement("canvas");
      canvas.width = img.naturalWidth;
      canvas.height = img.naturalHeight;
      canvas.getContext("2d").drawImage(img, 0, 0);
      const blob = await new Promise((resolve) => canvas.toBlob(resolve, "image/png"));
      await navigator.clipboard.write([new ClipboardItem({ "image/png": blob })]);
      toast("Copied PNG to clipboard");
    } catch {
      toast("Clipboard image copy not supported in this browser");
    }
  }

  async function deleteCurrentFromRepo() {
    const s = state.filtered[state.previewIndex];
    if (!s || !state.token || !s.sha) return;
    if (!confirm(`Delete "${s.name}" from ${state.repo}/${state.imagesDir}?`)) return;

    try {
      const res = await fetch(
        `https://api.github.com/repos/${state.repo}/contents/${encodeURIComponent(state.imagesDir)}/${encodeURIComponent(s.name)}`,
        {
          method: "DELETE",
          headers: {
            Authorization: `Bearer ${state.token}`,
            Accept: "application/vnd.github+json",
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            message: `chore(images): remove ${s.name}`,
            sha: s.sha,
            branch: state.branch,
          }),
        }
      );
      if (!res.ok) throw new Error(`GitHub API ${res.status}`);
      el.previewDialog.close();
      toast(`Deleted ${s.name} from repo`);
      await loadStickers();
    } catch (err) {
      toast(`Delete failed: ${err.message}`);
    }
  }

  // Upload / Add Sticker
  let lastUploadThumbUrl = null;

  function isSafeUploadName(name) {
    if (!name || name === "." || name === "..") return false;
    return !name.includes("/") && !name.includes("\\") && !name.includes("..");
  }

  function handleFiles(files) {
    const valid = [...files].filter((f) => f.type.startsWith("image/"));
    if (!valid.length) {
      toast("Please choose an image file");
      return;
    }
    state.uploadQueue = valid;
    const first = valid[0];
    if (lastUploadThumbUrl) URL.revokeObjectURL(lastUploadThumbUrl);
    lastUploadThumbUrl = URL.createObjectURL(first);
    el.uploadThumb.src = lastUploadThumbUrl;
    el.uploadFilename.value = first.name;
    el.uploadPreviewWrap.classList.remove("hidden");
    el.uploadQueueNote.classList.toggle("hidden", valid.length <= 1);
    el.uploadQueueNote.textContent = `${valid.length} files queued (using original filenames for additional files).`;
    el.submitAddBtn.disabled = false;
    el.submitAddLabel.textContent = state.token
      ? valid.length > 1
        ? `Upload ${valid.length} to ${state.imagesDir}/`
        : `Upload to ${state.imagesDir}/`
      : "Add to Preview";
  }

  async function prepareFileBytes(file, customName, convertPng) {
    if (!convertPng) {
      const buf = await file.arrayBuffer();
      return { name: customName, bytes: new Uint8Array(buf), size: buf.byteLength };
    }
    const img = new Image();
    const url = URL.createObjectURL(file);
    img.src = url;
    await img.decode();
    URL.revokeObjectURL(url);

    const presetMax = { compact: 512, balanced: 800, hq: 1024 };
    const max = presetMax[el.compressPresetSelect?.value || "balanced"] || 800;
    let { naturalWidth: w, naturalHeight: h } = img;
    if (w > max || h > max) {
      const scale = max / Math.max(w, h);
      w = Math.round(w * scale);
      h = Math.round(h * scale);
    }
    const canvas = document.createElement("canvas");
    canvas.width = w;
    canvas.height = h;
    canvas.getContext("2d").drawImage(img, 0, 0, w, h);
    const blob = await new Promise((resolve) => canvas.toBlob(resolve, "image/png"));
    const buf = await blob.arrayBuffer();
    const pngName = customName.replace(/\.[^.]+$/, "") + ".png";
    return { name: pngName, bytes: new Uint8Array(buf), size: buf.byteLength, blob };
  }

  function uint8ToBase64(bytes) {
    let binary = "";
    const chunk = 0x8000;
    for (let i = 0; i < bytes.length; i += chunk) {
      binary += String.fromCharCode(...bytes.subarray(i, i + chunk));
    }
    return btoa(binary);
  }

  async function submitUpload() {
    if (!state.uploadQueue.length) return;
    el.submitAddBtn.disabled = true;
    const convertPng = el.convertPngCheck.checked;

    try {
      for (let i = 0; i < state.uploadQueue.length; i++) {
        const file = state.uploadQueue[i];
        const rawName = i === 0 ? el.uploadFilename.value.trim() || file.name : file.name;
        if (!isSafeUploadName(rawName)) {
          throw new Error(`Invalid filename: ${rawName}`);
        }
        const prepared = await prepareFileBytes(file, rawName, convertPng);

        if (state.token && state.repo) {
          const apiUrl = `https://api.github.com/repos/${state.repo}/contents/${encodeURIComponent(state.imagesDir)}/${encodeURIComponent(prepared.name)}`;
          let existingSha;
          const check = await fetch(`${apiUrl}?ref=${encodeURIComponent(state.branch)}`, {
            headers: { Authorization: `Bearer ${state.token}` },
          });
          if (check.ok) {
            const info = await check.json();
            existingSha = info.sha;
          }

          const putRes = await fetch(apiUrl, {
            method: "PUT",
            headers: {
              Authorization: `Bearer ${state.token}`,
              Accept: "application/vnd.github+json",
              "Content-Type": "application/json",
            },
            body: JSON.stringify({
              message: `feat(images): add ${prepared.name}`,
              content: uint8ToBase64(prepared.bytes),
              branch: state.branch,
              ...(existingSha ? { sha: existingSha } : {}),
            }),
          });
          if (!putRes.ok) {
            const errJson = await putRes.json().catch(() => ({}));
            throw new Error(errJson.message || `GitHub API ${putRes.status}`);
          }
        } else {
          const blob = prepared.blob || new Blob([prepared.bytes], { type: file.type });
          const localUrl = URL.createObjectURL(blob);
          state.stickers.unshift({
            name: prepared.name,
            path: `${state.imagesDir}/${prepared.name}`,
            url: localUrl,
            size: prepared.size,
            active: false,
            source: "local",
          });
        }
      }

      el.addDialog.close();
      state.uploadQueue = [];
      el.uploadPreviewWrap.classList.add("hidden");
      if (state.token) {
        toast(`Uploaded to ${state.imagesDir}/ on GitHub!`);
        await loadStickers();
      } else {
        toast("Added to local session preview");
        applyFilters();
      }
    } catch (err) {
      toast(`Upload error: ${err.message}`);
    } finally {
      el.submitAddBtn.disabled = false;
    }
  }

  // Zero-dependency Store ZIP builder for batch download
  const crcTable = (() => {
    const t = new Uint32Array(256);
    for (let i = 0; i < 256; i++) {
      let c = i;
      for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
      t[i] = c;
    }
    return t;
  })();

  function crc32(bytes) {
    let c = 0xffffffff;
    for (let i = 0; i < bytes.length; i++) c = crcTable[(c ^ bytes[i]) & 0xff] ^ (c >>> 8);
    return (c ^ 0xffffffff) >>> 0;
  }

  function createZipBlob(entries) {
    const enc = new TextEncoder();
    const localParts = [];
    const centralParts = [];
    let offset = 0;

    for (const { name, data } of entries) {
      const nameBytes = enc.encode(name);
      const crc = crc32(data);
      const local = new DataView(new ArrayBuffer(30));
      local.setUint32(0, 0x04034b50, true);
      local.setUint16(4, 20, true);
      local.setUint32(14, crc, true);
      local.setUint32(18, data.length, true);
      local.setUint32(22, data.length, true);
      local.setUint16(26, nameBytes.length, true);

      localParts.push(new Uint8Array(local.buffer), nameBytes, data);

      const central = new DataView(new ArrayBuffer(46));
      central.setUint32(0, 0x02014b50, true);
      central.setUint16(4, 20, true);
      central.setUint16(6, 20, true);
      central.setUint32(16, crc, true);
      central.setUint32(20, data.length, true);
      central.setUint32(24, data.length, true);
      central.setUint16(28, nameBytes.length, true);
      central.setUint32(42, offset, true);

      centralParts.push(new Uint8Array(central.buffer), nameBytes);
      offset += 30 + nameBytes.length + data.length;
    }

    const centralSize = centralParts.reduce((s, p) => s + p.length, 0);
    const end = new DataView(new ArrayBuffer(22));
    end.setUint32(0, 0x06054b50, true);
    end.setUint16(8, entries.length, true);
    end.setUint16(10, entries.length, true);
    end.setUint32(12, centralSize, true);
    end.setUint32(16, offset, true);

    return new Blob([...localParts, ...centralParts, new Uint8Array(end.buffer)], { type: "application/zip" });
  }

  const ZIP_WARN_BYTES = 100 * 1024 * 1024;
  const ZIP_FETCH_CONCURRENCY = 4;

  async function downloadSelectedZip() {
    const chosen = state.stickers.filter((s) => state.selected.has(s.name));
    if (!chosen.length) return;

    const totalBytes = chosen.reduce((sum, s) => sum + (s.size || 0), 0);
    if (totalBytes > ZIP_WARN_BYTES) {
      const ok = confirm(
        `You selected ${chosen.length} stickers (~${formatBytes(totalBytes)}).\n\n` +
        `The ZIP archive is assembled completely in browser memory before saving, which may slow down or crash low-memory tabs.\n\n` +
        `Continue?`
      );
      if (!ok) return;
    }

    el.downloadZipBtn.disabled = true;
    toast(`Packaging ${chosen.length} stickers…`);
    try {
      const entries = new Array(chosen.length);
      let cursor = 0;

      const worker = async () => {
        while (cursor < chosen.length) {
          const i = cursor++;
          const s = chosen[i];
          const res = await fetch(s.url);
          if (!res.ok) throw new Error(`HTTP ${res.status} for ${s.name}`);
          const buf = await res.arrayBuffer();
          entries[i] = { name: s.name, data: new Uint8Array(buf) };
        }
      };

      const workers = Array.from({ length: Math.min(ZIP_FETCH_CONCURRENCY, chosen.length) }, worker);
      await Promise.all(workers);

      const zip = createZipBlob(entries);
      triggerDownload(zip, "fastfetch-atelier-stickers.zip");
      toast(`Downloaded ${chosen.length} stickers as ZIP`);
    } catch (err) {
      toast(`ZIP failed: ${err.message}`);
    } finally {
      el.downloadZipBtn.disabled = false;
    }
  }

  // Event Wiring
  function bindEvents() {
    let searchTimer = null;
    el.searchInput.addEventListener("input", (e) => {
      state.search = e.target.value;
      el.clearSearchBtn.classList.toggle("hidden", !state.search);
      clearTimeout(searchTimer);
      searchTimer = setTimeout(() => {
        if (state.activeTab === "stickers") applyFilters();
        else if (state.activeTab === "ascii") renderAsciiGrid();
        else renderConfigsGrid();
      }, 150);
    });

    document.querySelectorAll(".m3-tab").forEach((tabBtn) => {
      tabBtn.addEventListener("click", () => switchTab(tabBtn.dataset.tab));
    });

    el.clearSearchBtn.addEventListener("click", () => {
      state.search = "";
      el.searchInput.value = "";
      el.clearSearchBtn.classList.add("hidden");
      if (state.activeTab === "stickers") applyFilters();
      else if (state.activeTab === "ascii") renderAsciiGrid();
      else renderConfigsGrid();
    });

    document.querySelectorAll("#asciiFormatFilter .seg-item").forEach((btn) => {
      btn.addEventListener("click", () => {
        document.querySelectorAll("#asciiFormatFilter .seg-item").forEach((b) => b.classList.remove("active"));
        btn.classList.add("active");
        state.asciiFormat = btn.dataset.format;
        renderAsciiGrid();
      });
    });

    el.asciiSortSelect.addEventListener("change", (e) => {
      state.asciiSort = e.target.value;
      renderAsciiGrid();
    });

    $("closeConfigBtn").addEventListener("click", () => $("configDialog").close());
    $("configPrevBtn").addEventListener("click", () => {
      if (!state.configsFiltered.length) return;
      openConfigModal((state.configModalIndex - 1 + state.configsFiltered.length) % state.configsFiltered.length);
    });
    $("configNextBtn").addEventListener("click", () => {
      if (!state.configsFiltered.length) return;
      openConfigModal((state.configModalIndex + 1) % state.configsFiltered.length);
    });
    $("copyConfigCmdBtn").addEventListener("click", () => copyText($("cfgRunCmd").textContent, "Command copied"));
    const copyCurrentCfgSrc = async () => {
      const item = state.configsFiltered[state.configModalIndex];
      if (!item) return;
      try {
        const txt = await fetchConfigText(item);
        await copyText(txt, `Copied ${item.filename}`, `Failed to copy ${item.filename}`);
      } catch {
        toast(`Failed to copy ${item.filename}`);
      }
    };
    $("copyConfigModalSrcBtn").addEventListener("click", copyCurrentCfgSrc);
    $("configModalCopyBtn").addEventListener("click", copyCurrentCfgSrc);
    $("configModalDownloadBtn").addEventListener("click", async () => {
      const item = state.configsFiltered[state.configModalIndex];
      if (!item) return;
      const txt = await fetchConfigText(item);
      triggerDownload(new Blob([txt], { type: "application/json" }), item.filename);
    });

    document.addEventListener("keydown", (e) => {
      if (!$("configDialog").open) return;
      if (e.key === "ArrowLeft") $("configPrevBtn").click();
      else if (e.key === "ArrowRight") $("configNextBtn").click();
    });

    $("closeAsciiBtn").addEventListener("click", () => el.asciiDialog.close());
    $("asciiPrevBtn").addEventListener("click", () => {
      if (!state.asciiFiltered.length) return;
      openAsciiModal((state.asciiModalIndex - 1 + state.asciiFiltered.length) % state.asciiFiltered.length);
    });
    $("asciiNextBtn").addEventListener("click", () => {
      if (!state.asciiFiltered.length) return;
      openAsciiModal((state.asciiModalIndex + 1) % state.asciiFiltered.length);
    });
    $("copyAsciiConfigBtn").addEventListener("click", () => copyText($("asciiConfigSnippet").textContent, "Fastfetch config copied"));
    $("asciiCopyRawBtn").addEventListener("click", async () => {
      const item = state.asciiFiltered[state.asciiModalIndex];
      if (!item) return;
      try {
        const txt = await fetchAsciiText(item);
        await copyText(txt, `Copied ${item.name}`, `Failed to copy ${item.name}`);
      } catch {
        toast(`Failed to copy ${item.name}`);
      }
    });
    $("asciiDownloadBtn").addEventListener("click", async () => {
      const item = state.asciiFiltered[state.asciiModalIndex];
      if (!item) return;
      const txt = await fetchAsciiText(item);
      triggerDownload(new Blob([txt], { type: "text/plain;charset=utf-8" }), item.name);
    });

    document.addEventListener("keydown", (e) => {
      if (!el.asciiDialog.open) return;
      if (e.key === "ArrowLeft") $("asciiPrevBtn").click();
      else if (e.key === "ArrowRight") $("asciiNextBtn").click();
    });

    el.sortSelect.addEventListener("change", (e) => {
      state.sort = e.target.value;
      applyFilters();
    });

    document.querySelectorAll(".m3-chip[data-filter]").forEach((chip) => {
      chip.addEventListener("click", () => {
        document.querySelectorAll(".m3-chip[data-filter]").forEach((c) => c.classList.remove("active"));
        chip.classList.add("active");
        state.filter = chip.dataset.filter;
        applyFilters();
      });
    });

    document.querySelectorAll(".seg-item").forEach((btn) => {
      btn.addEventListener("click", () => setDensity(btn.dataset.density));
    });

    el.selectModeBtn.addEventListener("click", () => {
      state.selectMode = !state.selectMode;
      if (!state.selectMode) state.selected.clear();
      renderGrid();
    });

    el.selectAllBtn.addEventListener("click", () => {
      state.filtered.forEach((s) => state.selected.add(s.name));
      renderGrid();
    });

    el.clearSelectionBtn.addEventListener("click", () => {
      state.selected.clear();
      renderGrid();
    });

    el.downloadZipBtn.addEventListener("click", downloadSelectedZip);

    $("resetFiltersBtn").addEventListener("click", () => {
      state.search = "";
      state.filter = "all";
      state.asciiCategory = "all";
      state.asciiFormat = "all";
      el.searchInput.value = "";
      el.clearSearchBtn.classList.add("hidden");
      document.querySelectorAll(".m3-chip[data-filter]").forEach((c) => c.classList.toggle("active", c.dataset.filter === "all"));
      document.querySelectorAll("#asciiFormatFilter .seg-item").forEach((b) => b.classList.toggle("active", b.dataset.format === "all"));
      buildAsciiCategoryChips();
      if (state.activeTab === "stickers") applyFilters();
      else if (state.activeTab === "ascii") renderAsciiGrid();
      else renderConfigsGrid();
    });

    // Theme & Seed
    el.themeToggleBtn.addEventListener("click", () => {
      const next = document.documentElement.getAttribute("data-theme") === "dark" ? "light" : "dark";
      applyTheme(next, document.documentElement.getAttribute("data-seed"));
    });

    document.querySelectorAll(".seed-dot").forEach((dot) => {
      dot.addEventListener("click", () => {
        applyTheme(document.documentElement.getAttribute("data-theme"), dot.dataset.seedChoice);
      });
    });

    // Preview modal controls
    $("closePreviewBtn").addEventListener("click", () => el.previewDialog.close());
    $("previewPrevBtn").addEventListener("click", () => openPreview((state.previewIndex - 1 + state.filtered.length) % state.filtered.length));
    $("previewNextBtn").addEventListener("click", () => openPreview((state.previewIndex + 1) % state.filtered.length));
    el.previewFavBtn.addEventListener("click", () => {
      const s = state.filtered[state.previewIndex];
      if (s) toggleFavorite(s.name);
    });
    el.previewDownloadBtn.addEventListener("click", () => {
      const s = state.filtered[state.previewIndex];
      if (s) downloadSticker(s);
    });
    el.previewCopyImgBtn.addEventListener("click", copyCurrentImage);
    el.previewDeleteBtn.addEventListener("click", deleteCurrentFromRepo);
    $("copyConfigBtn").addEventListener("click", () => copyText(el.configSnippet.textContent, "Fastfetch config copied"));

    document.querySelectorAll(".bg-pill").forEach((pill) => {
      pill.addEventListener("click", () => setPreviewBg(pill.dataset.bg));
    });

    document.addEventListener("keydown", (e) => {
      if (!el.previewDialog.open) return;
      if (e.key === "ArrowLeft") $("previewPrevBtn").click();
      else if (e.key === "ArrowRight") $("previewNextBtn").click();
    });

    // Add Sticker modal
    $("addStickerFab").addEventListener("click", () => {
      updateSyncUI();
      el.addDialog.showModal();
    });
    $("closeAddBtn").addEventListener("click", () => el.addDialog.close());
    $("cancelAddBtn").addEventListener("click", () => el.addDialog.close());
    el.dropZone.addEventListener("click", () => el.fileInput.click());
    el.fileInput.addEventListener("change", (e) => handleFiles(e.target.files));
    el.dropZone.addEventListener("dragover", (e) => {
      e.preventDefault();
      el.dropZone.classList.add("dragover");
    });
    el.dropZone.addEventListener("dragleave", () => el.dropZone.classList.remove("dragover"));
    el.dropZone.addEventListener("drop", (e) => {
      e.preventDefault();
      el.dropZone.classList.remove("dragover");
      handleFiles(e.dataTransfer.files);
    });
    el.submitAddBtn.addEventListener("click", submitUpload);

    // GitHub Sync modal
    el.githubSyncBtn.addEventListener("click", () => {
      el.repoInput.value = state.repo;
      el.branchInput.value = state.branch;
      el.tokenInput.value = state.token;
      el.syncDialog.showModal();
    });
    $("closeSyncBtn").addEventListener("click", () => el.syncDialog.close());
    $("saveSyncBtn").addEventListener("click", async () => {
      state.repo = el.repoInput.value.trim() || detectRepoFromLocation() || state.repo;
      state.branch = el.branchInput.value.trim() || state.branch || "main";
      state.token = el.tokenInput.value.trim();
      localStorage.setItem(STORAGE.REPO, state.repo);
      localStorage.setItem(STORAGE.BRANCH, state.branch);
      if (state.token) localStorage.setItem(STORAGE.TOKEN, state.token);
      else localStorage.removeItem(STORAGE.TOKEN);
      updateSyncUI();
      el.syncDialog.close();
      await loadStickers();
      toast(state.token ? "Synced with GitHub" : "Saved repository settings");
    });
    $("clearSyncBtn").addEventListener("click", async () => {
      state.token = "";
      localStorage.removeItem(STORAGE.TOKEN);
      el.tokenInput.value = "";
      updateSyncUI();
      el.syncDialog.close();
      await loadStickers();
      toast("Disconnected GitHub token");
    });
  }

  initTheme();
  updateSyncUI();
  bindEvents();
  loadStickers();
})();
