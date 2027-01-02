// Suma exacta en vivo del catálogo de Anura Store (misma fórmula de Store.qml: pacman -Slq + flatpak --app flathub).
const ARCH_API = "https://archlinux.org/packages/search/json/?limit=1";
const CACHYOS_INDEX = "https://mirror.cachyos.org/repo/x86_64/cachyos/";
const FLATHUB_APPSTREAM = "https://flathub.org/api/v2/appstream";
const ANURA_REPO_PKGS = 8;
const FALLBACK_CATALOG = 20593;
const CACHE_KEY_URL = "https://web.anuraos.workers.dev/api/catalogo";

const API_HEADERS = {
  "Content-Type": "application/json; charset=utf-8",
  "Cache-Control": "public, max-age=3600, s-maxage=43200",
  "X-Frame-Options": "SAMEORIGIN",
  "X-Content-Type-Options": "nosniff",
  "Content-Security-Policy": "frame-ancestors 'self'",
};

async function fetchCatalogCount() {
  const reqOpts = {
    headers: { "User-Agent": "AnuraOS-Web/1.0", Accept: "application/json" },
  };

  const [archRes, flatRes, cachyRes] = await Promise.allSettled([
    fetch(ARCH_API, { ...reqOpts, signal: AbortSignal.timeout(6000) }),
    fetch(FLATHUB_APPSTREAM, { ...reqOpts, signal: AbortSignal.timeout(6000) }),
    fetch(CACHYOS_INDEX, { headers: { "User-Agent": "AnuraOS-Web/1.0" }, signal: AbortSignal.timeout(6000) }),
  ]);

  let arch = 0;
  let flathub = 0;
  let cachyos = 885;

  if (archRes.status === "fulfilled" && archRes.value.ok) {
    try {
      const d = await archRes.value.json();
      arch = Number(d?.count) || Number(d?.num_pages) || 0;
    } catch (_) {}
  }

  if (flatRes.status === "fulfilled" && flatRes.value.ok) {
    try {
      const d = await flatRes.value.json();
      if (Array.isArray(d)) flathub = d.length;
    } catch (_) {}
  }

  if (cachyRes.status === "fulfilled" && cachyRes.value.ok) {
    try {
      const html = await cachyRes.value.text();
      const matches = html.match(/href="[^"]+\.pkg\.tar\.zst"/g);
      if (matches && matches.length > 200) cachyos = matches.length;
    } catch (_) {}
  }

  const apps = arch > 10000 && flathub > 2000
    ? arch + cachyos + flathub + ANURA_REPO_PKGS
    : FALLBACK_CATALOG;

  return {
    apps,
    arch,
    cachyos,
    flathub,
    anura: ANURA_REPO_PKGS,
    updated: new Date().toISOString(),
  };
}

// Descargas de la ISO desde R2: /descargar/2027.01.02/anuraos-2027.01.02-x86_64.iso (también .sha256 y .sig).
// Admite rangos (los gestores de descargas y el navegador retoman una descarga cortada) y HEAD.
const DESCARGA = /^\/descargar\/(\d{4}\.\d{2}\.\d{2}(?:\.\d+)?)\/(anuraos-[\w.]+-x86_64\.iso(?:\.sha256|\.sig)?)$/;

async function serveIso(request, env, key, name) {
  if (!env.ISO) return new Response("Descarga no disponible", { status: 503 });
  const head = request.method === "HEAD";
  const obj = head
    ? await env.ISO.head(key)
    : await env.ISO.get(key, { range: request.headers, onlyIf: request.headers });
  if (!obj) return new Response("No existe esa versión", { status: 404 });
  const h = new Headers();
  obj.writeHttpMetadata(h);
  h.set("ETag", obj.httpEtag);
  h.set("Accept-Ranges", "bytes");
  h.set("Content-Disposition", `attachment; filename="${name}"`);
  h.set("Cache-Control", "public, max-age=86400");
  if (!h.has("Content-Type")) h.set("Content-Type", name.endsWith(".iso") ? "application/x-iso9660-image" : "text/plain; charset=utf-8");
  if (head) { h.set("Content-Length", String(obj.size)); return new Response(null, { status: 200, headers: h }); }
  if (!("body" in obj)) return new Response(null, { status: 304, headers: h });     // onlyIf: el navegador ya lo tiene
  const r = obj.range;
  if (r && request.headers.has("Range")) {
    const suf = r.suffix !== undefined;
    const start = suf ? obj.size - r.suffix : (r.offset ?? 0);
    const len = suf ? r.suffix : (r.length ?? obj.size - start);
    h.set("Content-Range", `bytes ${start}-${start + len - 1}/${obj.size}`);
    h.set("Content-Length", String(len));
    return new Response(obj.body, { status: 206, headers: h });
  }
  h.set("Content-Length", String(obj.size));
  return new Response(obj.body, { status: 200, headers: h });
}

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    const iso = url.pathname.match(DESCARGA);
    if (iso && (request.method === "GET" || request.method === "HEAD")) return serveIso(request, env, iso[1] + "/" + iso[2], iso[2]);
    if (url.pathname !== "/api/catalogo" || (request.method !== "GET" && request.method !== "HEAD")) {
      return env.ASSETS.fetch(request);
    }

    const cache = caches.default;
    const cacheKey = new Request(CACHE_KEY_URL, { method: "GET" });
    const cached = await cache.match(cacheKey);
    if (cached) {
      if (request.method === "HEAD") {
        return new Response(null, { status: cached.status, headers: cached.headers });
      }
      return cached;
    }

    const payload = await fetchCatalogCount();
    const res = new Response(JSON.stringify(payload), { status: 200, headers: API_HEADERS });
    ctx.waitUntil(cache.put(cacheKey, res.clone()));

    if (request.method === "HEAD") {
      return new Response(null, { status: 200, headers: API_HEADERS });
    }
    return res;
  },
};
