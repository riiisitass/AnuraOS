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

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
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
