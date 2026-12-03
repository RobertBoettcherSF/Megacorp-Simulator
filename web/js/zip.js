// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Robert Boettcher
//
// One owner-supplied zip. The host reads the central directory
// with File.slice, keeps the Blob in IndexedDB, and asks Ada
// what the names are. File bytes are not uploaded.
const MegacorpClassic = (() => {
  const VERDICT = [
    "Not a recognised classic data zip",
    "Classic base data found",
    "Classic data found",
    "Classic extra data found"
  ];
  const NONE = "No classic data is loaded. This page uses our own setting.";
  let blob = null;

  const u16 = (view, at) => view.getUint16(at, true);
  const u32 = (view, at) => view.getUint32(at, true);
  const u64 = (view, at) => view.getUint32(at, true)
    + view.getUint32(at + 4, true) * 4294967296;

  function db() {
    return new Promise((resolve, reject) => {
      const request = indexedDB.open("megacorp-classic", 1);
      request.onupgradeneeded = () => {
        if (!request.result.objectStoreNames.contains("zip")) {
          request.result.createObjectStore("zip");
        }
      };
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
    });
  }

  function idb(mode, fn) {
    return db().then((handle) => new Promise((resolve, reject) => {
      const tx = handle.transaction("zip", mode);
      let value;
      try {
        const request = fn(tx.objectStore("zip"));
        if (request) {
          request.onsuccess = () => {
            value = request.result;
          };
        }
      } catch (err) {
        reject(err);
        return;
      }
      tx.oncomplete = () => resolve(value);
      tx.onerror = () => reject(tx.error);
    }));
  }

  async function bytesOf(file, start, end) {
    return new DataView(await file.slice(start, end).arrayBuffer());
  }

  async function readZipIndex(file) {
    const size = file.size;
    const tailLen = Math.min(size, 65557 + 20);
    const tailAt = size - tailLen;
    const tail = await bytesOf(file, tailAt, size);
    let eo = -1;
    for (let i = tailLen - 22; i >= 0; i -= 1) {
      if (u32(tail, i) === 0x06054b50) {
        eo = i;
        break;
      }
    }
    if (eo < 0) {
      throw new Error("no zip directory found");
    }
    let count = u16(tail, eo + 10);
    let cdSize = u32(tail, eo + 12);
    let cdOff = u32(tail, eo + 16);
    if (eo >= 20 && u32(tail, eo - 20) === 0x07064b50) {
      const loc = u64(tail, eo - 12);
      const z = await bytesOf(file, loc, loc + 56);
      if (u32(z, 0) === 0x06064b50) {
        count = u64(z, 32);
        cdSize = u64(z, 40);
        cdOff = u64(z, 48);
      }
    }
    const cd = await bytesOf(file, cdOff, cdOff + cdSize);
    const utf8 = new TextDecoder("utf-8");
    const latin = new TextDecoder("windows-1252");
    const list = [];
    let p = 0;
    for (let k = 0; k < count && p + 46 <= cd.byteLength; k += 1) {
      if (u32(cd, p) !== 0x02014b50) {
        throw new Error(`bad zip directory entry ${k}`);
      }
      const flags = u16(cd, p + 8);
      const method = u16(cd, p + 10);
      let csize = u32(cd, p + 20);
      let usize = u32(cd, p + 24);
      let off = u32(cd, p + 42);
      const nl = u16(cd, p + 28);
      const xl = u16(cd, p + 30);
      const cl = u16(cd, p + 32);
      const nameBytes = new Uint8Array(cd.buffer, cd.byteOffset + p + 46, nl);
      const name = ((flags & 0x800) ? utf8 : latin).decode(nameBytes);
      for (let x = p + 46 + nl; x + 4 <= p + 46 + nl + xl;) {
        const id = u16(cd, x);
        const len = u16(cd, x + 2);
        let q = x + 4;
        if (id === 1) {
          if (usize === 0xffffffff) {
            usize = u64(cd, q);
            q += 8;
          }
          if (csize === 0xffffffff) {
            csize = u64(cd, q);
            q += 8;
          }
          if (off === 0xffffffff) {
            off = u64(cd, q);
          }
        }
        x += 4 + len;
      }
      list.push({ name, method, csize, usize, off });
      p += 46 + nl + xl + cl;
    }
    const firsts = new Set(list.map((e) => e.name.split(/[/\\]/)[0]));
    const nested = list.some((e) => /[/\\]/.test(e.name));
    const only = firsts.size === 1 ? [...firsts][0] : "";
    const keep = /^(data|datadisk|save|save2|sb16)$/i.test(only);
    const top = only && nested && !keep ? only : "";
    for (const e of list) {
      let key = top ? e.name.slice(top.length + 1) : e.name;
      key = key.replace(/\\/g, "/").toLowerCase();
      e.key = key;
    }
    return { list, top };
  }

  function rank(key) {
    let score = 12 - key.split("/").length;
    if (key.includes("sb16/")) {
      score -= 6;
    }
    if (key.includes("datadisk/data/")) {
      score += 2;
    }
    if (/(^|\/)data\/(hpalette|hblk01|col01|hspr)/.test(key)) {
      score += 2;
    }
    return score;
  }

  function commitIndex(wasm, list) {
    const cap = wasm.megacorp_classic_capacity();
    const ptr = wasm.megacorp_classic_buffer();
    const mem = new Uint8Array(wasm.memory.buffer);
    const view = new DataView(mem.buffer, ptr, cap);
    const enc = new TextEncoder();
    const ranked = list.slice().sort((a, b) => rank(b.key) - rank(a.key));
    const chosen = [];
    let total = 2;
    for (const entry of ranked) {
      if (!entry.key) {
        continue;
      }
      const name = enc.encode(entry.key);
      if (name.length === 0 || name.length > 80) {
        continue;
      }
      const need = 1 + name.length + 4;
      if (total + need > cap || chosen.length >= 1600) {
        continue;
      }
      const size = Number(entry.usize);
      chosen.push({
        name,
        size: Number.isFinite(size) && size > 0 ? size : 0
      });
      total += need;
    }
    view.setUint16(0, chosen.length, true);
    let at = 2;
    for (const entry of chosen) {
      mem[ptr + at] = entry.name.length;
      at += 1;
      mem.set(entry.name, ptr + at);
      at += entry.name.length;
      view.setUint32(at, entry.size >>> 0, true);
      at += 4;
    }
    const code = wasm.megacorp_classic_commit(at);
    const label = window.classicLabel
      ? window.classicLabel(code)
      : (VERDICT[code] || VERDICT[0]);
    return {
      code,
      files: wasm.megacorp_classic_field(1),
      text: label
    };
  }

  function status() {
    return document.getElementById("classic-status");
  }

  function showNone() {
    const el = status();
    if (!el) {
      return;
    }
    el.textContent = window.classicEmpty ? window.classicEmpty() : NONE;
    el.dataset.verdict = "";
    el.dataset.files = "0";
    const forget = document.getElementById("classic-forget");
    if (forget) {
      forget.hidden = true;
    }
  }

  function showVerdict(result) {
    const el = status();
    if (!el) {
      return;
    }
    el.textContent = result.text;
    el.dataset.verdict = String(result.code);
    el.dataset.files = String(result.files);
    const forget = document.getElementById("classic-forget");
    if (forget) {
      forget.hidden = false;
    }
  }

  async function storeBlob(file) {
    try {
      await idb("readwrite", (store) => store.put(file, "blob"));
      return;
    } catch (err) {
      /* Some WebKit builds refuse a Blob. Keep the same bytes. */
    }
    const copy = await file.arrayBuffer();
    await idb("readwrite", (store) => store.put(copy, "blob"));
  }

  async function loadBlob() {
    const saved = await idb("readonly", (store) => store.get("blob"));
    if (!saved) {
      return null;
    }
    if (saved instanceof Blob) {
      return saved;
    }
    return new Blob([saved]);
  }

  async function examine(file) {
    const wasm = window.wasmExports;
    if (!wasm || !wasm.megacorp_classic_commit) {
      throw new Error("the simulation is not ready");
    }
    const idx = await readZipIndex(file);
    const result = commitIndex(wasm, idx.list);
    blob = file;
    await storeBlob(file);
    showVerdict(result);
    return result;
  }

  async function forget() {
    blob = null;
    try {
      await idb("readwrite", (store) => store.delete("blob"));
    } catch (err) {
      /* A missing database is already forgotten. */
    }
    const input = document.getElementById("classic-file");
    if (input) {
      input.value = "";
    }
    showNone();
  }

  async function boot() {
    const input = document.getElementById("classic-file");
    const forgetBtn = document.getElementById("synd-forget");
    if (input && !input.dataset.bound) {
      input.dataset.bound = "yes";
      input.addEventListener("change", async () => {
        const file = input.files && input.files[0];
        input.value = "";
        if (!file) {
          return;
        }
        try {
          await examine(file);
        } catch (err) {
          showVerdict({ code: 0, files: 0, text: VERDICT[0] });
          const el = status();
          if (el) {
            el.dataset.error = String(err && err.message ? err.message : err);
          }
        }
      });
    }
    if (forgetBtn && !forgetBtn.dataset.bound) {
      forgetBtn.dataset.bound = "yes";
      forgetBtn.addEventListener("click", () => {
        forget();
      });
    }
    try {
      const saved = await loadBlob();
      if (saved) {
        await examine(saved);
      } else {
        showNone();
      }
    } catch (err) {
      showNone();
    }
  }

  // Read one entry. Stored bytes pass through. Deflate uses the
  // browser stream, then the built-in inflater.
  async function readEntry(entry) {
    if (!blob) {
      throw new Error("no zip");
    }
    const header = await bytesOf(blob, entry.off, entry.off + 30);
    if (u32(header, 0) !== 0x04034b50) {
      throw new Error("bad local header");
    }
    const start = entry.off + 30 + u16(header, 26) + u16(header, 28);
    const raw = new Uint8Array(
      await blob.slice(start, start + entry.csize).arrayBuffer()
    );
    if (entry.method === 0) {
      return raw;
    }
    if (entry.method === 8) {
      return MegacorpInflate.inflateRaw(raw);
    }
    throw new Error(`unsupported zip method ${entry.method}`);
  }

  return { boot, forget, examine, readZipIndex, readEntry, VERDICT };
})();
window.MegacorpClassic = MegacorpClassic;
window.MegacorpZip = MegacorpClassic;
