// versiones publicadas: el contador suma todas (al publicar otra, se agrega aquí)
const VERSIONS = ["2026.12.22", "2026.12.24"];
const GH_RELEASES_API = "https://api.github.com/repos/riiisitass/AnuraOS/releases?per_page=100";
const CACHE_KEY_URL = "https://web.anuraos.workers.dev/api/descargas";

const API_HEADERS = {
  "Content-Type": "application/json; charset=utf-8",
  "Cache-Control": "public, max-age=300, s-maxage=900",
  "X-Frame-Options": "SAMEORIGIN",
  "X-Content-Type-Options": "nosniff",
  "Content-Security-Policy": "frame-ancestors 'self'",
};

async function fetchStats() {
  const tomorrow = new Date(Date.now() + 86400000).toISOString().slice(0, 10);
  const sfUrl = (v) => `https://sourceforge.net/projects/anuraos/files/${v}/anuraos-${v}-x86_64.iso/stats/json?start_date=2026-12-01&end_date=${tomorrow}`;
  const reqOpts = { headers: { "User-Agent": "AnuraOS-Web/1.0", Accept: "application/json" } };

  const [ghRes, ...sfAll] = await Promise.allSettled([
    fetch(GH_RELEASES_API, { ...reqOpts, signal: AbortSignal.timeout(6000) }),
    ...VERSIONS.map((v) => fetch(sfUrl(v), { ...reqOpts, signal: AbortSignal.timeout(6000) })),
  ]);

  let iso = 0;
  let exe = 0;
  let sfUpdated = null;

  for (const sfRes of sfAll) {
    if (sfRes.status !== "fulfilled" || !sfRes.value.ok) continue;
    try {
      const data = await sfRes.value.json();
      iso += Number(data?.total) || 0;
      if (typeof data?.stats_updated === "string") sfUpdated = data.stats_updated;
    } catch (_) {}
  }

  if (ghRes.status === "fulfilled" && ghRes.value.ok) {
    try {
      const data = await ghRes.value.json();
      const assets = (Array.isArray(data) ? data : []).flatMap((rel) => rel?.assets || []);
      for (const a of assets) if (a?.name === "Instalar-AnuraOS.exe") exe += Number(a.download_count) || 0;
    } catch (_) {}
  }

  return {
    iso,
    exe,
    updated: sfUpdated || new Date().toISOString(),
  };
}

export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    if (url.pathname !== "/api/descargas" || (request.method !== "GET" && request.method !== "HEAD")) {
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

    const stats = await fetchStats();
    const res = new Response(JSON.stringify(stats), { status: 200, headers: API_HEADERS });
    ctx.waitUntil(cache.put(cacheKey, res.clone()));

    if (request.method === "HEAD") {
      return new Response(null, { status: 200, headers: API_HEADERS });
    }
    return res;
  },
};
