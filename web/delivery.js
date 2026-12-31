// Brings the engine and the game's data to the page from free static hosts, so Firebase serves only this light page.
// tools/dev/pack-web.py cuts index.wasm and index.pck into gzip pieces named by their SHA-256 and writes the list into
// the page (window.FP_FILES). Godot's loader asks for the two files with fetch(); this answers those two requests and
// leaves every other one alone. Why it is built this way: docs/guides/web-delivery.md.
(function () {
  const M = window.FP_FILES;      // { hosts: [...], files: { name: { size, pieces: [[sha256, gzip bytes], ...] } } }
  const CACHE = "farpoint-pieces";
  const AT_ONCE = 4;              // downloads in parallel
  const STALL_MS = 20000;         // a host that sends nothing for this long is given up for this piece
  const ROUNDS = 3;               // times every host is tried before the player is told
  const realFetch = window.fetch.bind(window);

  const all = [];
  for (const f of Object.values(M.files)) all.push(...f.pieces);
  const total = all.reduce((n, p) => n + p[1], 0);
  const got = new Map();          // sha -> bytes received so far
  const D = window.FPDelivery = {
    total, onProgress: null, onFail: null, failed: false,
    // Pieces of older versions leave the browser once this version runs.
    tidy: async function () {
      try {
        const keep = new Set(all.map((p) => p[0]));
        const cache = await caches.open(CACHE);
        for (const r of await cache.keys()) if (!keep.has(r.url.split("/").pop())) await cache.delete(r);
      } catch (e) { /* no cache here: nothing to tidy */ }
    },
  };
  function report(sha, bytes) {
    got.set(sha, bytes);
    if (D.onProgress) { let n = 0; got.forEach((b) => { n += b; }); D.onProgress(Math.min(n, total), total); }
  }

  const hex = (buf) => Array.from(new Uint8Array(buf), (b) => b.toString(16).padStart(2, "0")).join("");
  async function whole(sha, size, data) {
    if (data.byteLength !== size) return false;
    if (!(window.crypto && crypto.subtle)) return true;    // plain http in a local network has no crypto.subtle
    return hex(await crypto.subtle.digest("SHA-256", data)) === sha;
  }

  async function download(url, sha, size) {
    const stop = new AbortController();
    let timer = setTimeout(() => stop.abort(), STALL_MS);
    try {
      // no-store: the checked piece is kept below; the browser's own copy would be a second one, or a passing 404
      const r = await realFetch(url, { signal: stop.signal, mode: "cors", credentials: "omit", cache: "no-store" });
      if (!r.ok || !r.body) throw new Error("HTTP " + r.status);
      const reader = r.body.getReader();
      const data = new Uint8Array(size);
      let n = 0;
      for (;;) {
        const { done, value } = await reader.read();
        if (done) break;
        clearTimeout(timer);
        timer = setTimeout(() => stop.abort(), STALL_MS);
        if (n + value.length > size) throw new Error("longer than expected");
        data.set(value, n);
        n += value.length;
        report(sha, n);
      }
      if (n !== size || !(await whole(sha, size, data))) throw new Error("damaged");
      return data;
    } finally { clearTimeout(timer); }
  }

  const cacheKey = (sha) => new URL("piece/" + sha, location.href).href;
  async function piece([sha, size]) {
    let cache = null;
    try {
      cache = await caches.open(CACHE);
      const hit = await cache.match(cacheKey(sha));
      if (hit) {
        const data = new Uint8Array(await hit.arrayBuffer());
        if (await whole(sha, size, data)) { report(sha, size); return data; }
        await cache.delete(cacheKey(sha));
      }
    } catch (e) { cache = null; }                          // private windows may refuse the cache: play without it
    let last = null;
    for (let round = 0; round < ROUNDS; round++) {
      for (const host of M.hosts) {
        try {
          const data = await download(host + sha, sha, size);
          if (cache) cache.put(cacheKey(sha), new Response(data)).catch(() => {});
          return data;
        } catch (e) { last = e; report(sha, 0); }
      }
      await new Promise((ok) => setTimeout(ok, 1000 * (round + 1)));
    }
    throw last || new Error("no host");
  }

  // One queue for both files, in order, so the engine (first) starts compiling while the data still arrives.
  const jobs = new Map();
  let running = 0;
  const waiting = [];
  function next() {
    while (running < AT_ONCE && waiting.length) {
      const job = waiting.shift();
      running++;
      piece(job.p).then(job.ok, job.no).finally(() => { running--; next(); });
    }
  }
  function want(p) {
    if (!jobs.has(p[0])) {
      const job = new Promise((ok, no) => waiting.push({ p, ok, no }));
      job.catch((e) => { D.failed = true; if (D.onFail) D.onFail(e); });
      jobs.set(p[0], job);
    }
    next();
    return jobs.get(p[0]);
  }
  D.start = function () { all.forEach(want); };

  function answer(file, type) {
    let i = 0;
    let reader = null;
    const body = new ReadableStream({
      async pull(out) {
        for (;;) {
          if (!reader) {
            if (i >= file.pieces.length) { out.close(); return; }
            const p = file.pieces[i++];
            const data = await want(p);
            jobs.set(p[0], Promise.resolve(data));
            reader = new Blob([data]).stream().pipeThrough(new DecompressionStream("gzip")).getReader();
            jobs.delete(p[0]);                             // its memory is free once it is unpacked
          }
          const { done, value } = await reader.read();
          if (!done) { out.enqueue(value); return; }
          reader = null;
        }
      },
    });
    return new Response(body, { headers: { "Content-Type": type } });
  }

  window.fetch = function (what, init) {
    const name = typeof what === "string" ? what : "";
    const file = M.files[name];
    if (!file) return realFetch(what, init);
    return Promise.resolve(answer(file, name.endsWith(".wasm") ? "application/wasm" : "application/octet-stream"));
  };
})();
