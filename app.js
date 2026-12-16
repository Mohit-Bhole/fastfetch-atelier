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

  const state = {
    stickers: [],
    filtered: [],
    favorites: new Set(JSON.parse(localStorage.getItem(STORAGE.FAVS) || "[]")),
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
    el.uploadModeText.innerHTML = state.token
      ? `Connected to <strong>${state.repo}</strong> (${state.branch}). Collaborators with write access can commit directly to <code>${state.imagesDir}/</code>.`
      : `<strong>Collaborator access required:</strong> Connect a GitHub token with write access in <strong>GitHub Sync</strong> to upload directly to <code>${state.imagesDir}/</code>, or add here for local session preview only.`;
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
          source: "manifest",
        }));
      } else {
        el.status.textContent = `Could not load stickers.json. If opening via file://, run a local server (e.g. python3 -m http.server).`;
        el.status.classList.remove("hidden");
      }
    }

    state.stickers = loaded;
    applyFilters();
  }

  function applyFilters() {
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
    el.grid.innerHTML = "";
    el.empty.classList.toggle("hidden", state.filtered.length > 0);

    const frag = document.createDocumentFragment();
    state.filtered.forEach((sticker, idx) => {
      const card = document.createElement("article");
      const isSelected = state.selected.has(sticker.name);
      const isFav = state.favorites.has(sticker.name);
      card.className = `sticker-card${isSelected ? " selected" : ""}`;
      card.dataset.index = idx;

      card.innerHTML = `
        <div class="card-media">
          <img loading="lazy" src="${sticker.url}" alt="${escapeHtml(sticker.name)}" />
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

      frag.appendChild(card);
    });

    el.grid.appendChild(frag);
    updateSelectionBar();
  }

  function escapeHtml(str) {
    return str.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  }

  function toggleFavorite(name) {
    if (state.favorites.has(name)) state.favorites.delete(name);
    else state.favorites.add(name);
    localStorage.setItem(STORAGE.FAVS, JSON.stringify([...state.favorites]));
    applyFilters();
    if (state.previewIndex >= 0 && state.filtered[state.previewIndex]?.name === name) {
      el.previewFavBtn.classList.toggle("fav-active", state.favorites.has(name));
    }
  }

  function toggleSelect(name) {
    if (state.selected.has(name)) state.selected.delete(name);
    else state.selected.add(name);
    renderGrid();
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

    el.configSnippet.textContent = JSON.stringify(
      {
        logo: {
          type: "kitty-direct",
          source: `~/.config/fastfetch/${s.path}`,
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
  function handleFiles(files) {
    const valid = [...files].filter((f) => f.type.startsWith("image/"));
    if (!valid.length) {
      toast("Please choose an image file");
      return;
    }
    state.uploadQueue = valid;
    const first = valid[0];
    el.uploadThumb.src = URL.createObjectURL(first);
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

    const max = 1024;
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

  async function downloadSelectedZip() {
    const chosen = state.stickers.filter((s) => state.selected.has(s.name));
    if (!chosen.length) return;
    el.downloadZipBtn.disabled = true;
    toast(`Packaging ${chosen.length} stickers…`);
    try {
      const entries = await Promise.all(
        chosen.map(async (s) => {
          const res = await fetch(s.url);
          const buf = await res.arrayBuffer();
          return { name: s.name, data: new Uint8Array(buf) };
        })
      );
      const zip = createZipBlob(entries);
      triggerDownload(zip, "fastfetch-stickers.zip");
      toast(`Downloaded ${chosen.length} stickers as ZIP`);
    } catch (err) {
      toast(`ZIP failed: ${err.message}`);
    } finally {
      el.downloadZipBtn.disabled = false;
    }
  }

  // Event Wiring
  function bindEvents() {
    el.searchInput.addEventListener("input", (e) => {
      state.search = e.target.value;
      el.clearSearchBtn.classList.toggle("hidden", !state.search);
      applyFilters();
    });

    el.clearSearchBtn.addEventListener("click", () => {
      state.search = "";
      el.searchInput.value = "";
      el.clearSearchBtn.classList.add("hidden");
      applyFilters();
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
      el.searchInput.value = "";
      el.clearSearchBtn.classList.add("hidden");
      document.querySelectorAll(".m3-chip[data-filter]").forEach((c) => c.classList.toggle("active", c.dataset.filter === "all"));
      applyFilters();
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
    $("copyConfigBtn").addEventListener("click", async () => {
      await navigator.clipboard.writeText(el.configSnippet.textContent);
      toast("Fastfetch config copied");
    });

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
