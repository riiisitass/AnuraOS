// AnuraOS 2: escaparate de capturas, visor, descarga y copiar.
(function () {
  "use strict";

  const reduced = window.matchMedia("(prefers-reduced-motion: reduce)");
  const $ = (sel, root) => (root || document).querySelector(sel);
  const $$ = (sel, root) => Array.from((root || document).querySelectorAll(sel));

  // Navegación: fondo al bajar, menú móvil y sección activa
  const nav = $(".nav");
  const onScroll = () => nav && nav.classList.toggle("is-scrolled", window.scrollY > 12);
  window.addEventListener("scroll", onScroll, { passive: true });
  onScroll();

  const toggle = $(".nav__toggle");
  const links = $("#nav-links");
  const setMenu = (open, focusBack) => {
    if (!toggle || !links) return;
    links.classList.toggle("is-open", open);
    toggle.setAttribute("aria-expanded", String(open));
    toggle.setAttribute("aria-label", open ? "Cerrar menú" : "Abrir menú");
    if (!open && focusBack) toggle.focus();
  };
  if (toggle && links) {
    toggle.addEventListener("click", () => setMenu(!links.classList.contains("is-open")));
    $$("a", links).forEach((a) => a.addEventListener("click", () => setMenu(false)));
    document.addEventListener("keydown", (ev) => {
      if (ev.key === "Escape" && links.classList.contains("is-open")) setMenu(false, true);
    });
  }

  if ("IntersectionObserver" in window && links) {
    const navLinks = $$("a[href^='#']", links);
    const spy = new IntersectionObserver((entries) => {
      entries.forEach((e) => {
        if (!e.isIntersecting) return;
        navLinks.forEach((a) => a.classList.toggle("is-active", a.getAttribute("href") === "#" + e.target.id));
      });
    }, { rootMargin: "-35% 0px -55% 0px" });
    navLinks.forEach((a) => {
      const target = document.getElementById(a.getAttribute("href").slice(1));
      if (target) spy.observe(target);
    });
  }

  // Visor de capturas
  const GALLERY = [
    { src: "assets/capturas/escritorio-oscuro.webp", cap: "Escritorio en modo oscuro con el menú del clic derecho" },
    { src: "assets/capturas/escritorio-claro.webp", cap: "Escritorio en modo claro" },
    { src: "assets/capturas/lanzador-oscuro.webp", cap: "Lanzador de aplicaciones" },
    { src: "assets/capturas/personalizar-oscuro.webp", cap: "Personalizar, sección Estilos" },
    { src: "assets/capturas/personalizar-claro.webp", cap: "Personalizar, sección Fondo y colores" },
    { src: "assets/capturas/tienda-oscuro.webp", cap: "Anura Store: nativa o Flatpak desde la misma ficha" },
    { src: "assets/capturas/control-oscuro.webp", cap: "Centro de control con Modo Juego" },
    { src: "assets/capturas/bienvenida-claro.webp", cap: "Bienvenida en español al primer arranque" }
  ];
  const lb = $("#lightbox");
  const lbImg = $("#lb-img");
  const lbCap = $("#lb-cap");
  const lbCount = $("#lb-count");
  let current = -1;
  let opener = null;

  const show = (i, trigger) => {
    if (!lb) return;
    const first = lb.hidden;
    if (trigger) opener = trigger;
    current = (i + GALLERY.length) % GALLERY.length;
    lbImg.src = GALLERY[current].src;
    lbImg.alt = GALLERY[current].cap;
    lbCap.textContent = GALLERY[current].cap;
    lbCount.textContent = (current + 1) + " de " + GALLERY.length;
    lb.hidden = false;
    document.body.classList.add("lb-open");
    if (first) $(".lightbox__close", lb).focus();
  };
  const close = () => {
    if (!lb || lb.hidden) return;
    lb.hidden = true;
    document.body.classList.remove("lb-open");
    if (opener) opener.focus();
    opener = null;
  };

  $$("[data-lb-open]").forEach((b) => b.addEventListener("click", () => show(parseInt(b.getAttribute("data-lb-open"), 10) || 0, b)));
  if (lb) {
    $(".lightbox__close", lb).addEventListener("click", close);
    $(".lightbox__prev", lb).addEventListener("click", () => show(current - 1));
    $(".lightbox__next", lb).addEventListener("click", () => show(current + 1));
    lb.addEventListener("click", (ev) => { if (ev.target === lb) close(); });
    let sx = 0;
    lb.addEventListener("touchstart", (ev) => { sx = ev.changedTouches[0].clientX; }, { passive: true });
    lb.addEventListener("touchend", (ev) => {
      const dx = ev.changedTouches[0].clientX - sx;
      if (Math.abs(dx) > 48) show(current + (dx < 0 ? 1 : -1));
    }, { passive: true });
    document.addEventListener("keydown", (ev) => {
      if (lb.hidden) return;
      if (ev.key === "Escape") close();
      else if (ev.key === "ArrowLeft") show(current - 1);
      else if (ev.key === "ArrowRight") show(current + 1);
      else if (ev.key === "Tab") {
        const f = $$("button", lb);
        const first = f[0];
        const last = f[f.length - 1];
        if (ev.shiftKey && document.activeElement === first) { ev.preventDefault(); last.focus(); }
        else if (!ev.shiftKey && document.activeElement === last) { ev.preventDefault(); first.focus(); }
      }
    });
  }

  // Escaparate: rota las capturas oscuras mientras está a la vista; el usuario puede pausar.
  // Las capturas que no se ven se cargan después, para no competir con lo primero que se lee.
  const showcase = $("#escritorio");
  const tabs = $$(".tab");
  const shots = $$(".shot");
  const cap = $("#sim-cap");
  const pauseBtn = $("[data-sim-pausa]");
  const island = $("#island");

  const loadShot = (img) => {
    const set = img && img.getAttribute("data-srcset");
    if (!set) return;
    img.srcset = set;
    img.src = set.split(",").pop().trim().split(" ")[0];
    img.removeAttribute("data-srcset");
  };
  window.addEventListener("load", () => {
    const later = () => shots.forEach(loadShot);
    if ("requestIdleCallback" in window) window.requestIdleCallback(later, { timeout: 4000 });
    else window.setTimeout(later, 2500);
  });

  // Isla dinámica con la hora de quien visita
  const islandStates = ["clock", "music", "ribbit", "volume"];
  let islandIdx = 0;
  let islandTimer = 0;
  let islandDone = false;
  const paintClock = () => {
    const now = new Date();
    const t = $("#island-time");
    const d = $("#island-date");
    if (t) t.textContent = now.toLocaleTimeString("es", { hour: "2-digit", minute: "2-digit", hour12: false });
    if (d) d.textContent = now.toLocaleDateString("es", { weekday: "short" }).replace(".", "") + " " + now.getDate();
  };
  paintClock();
  window.setInterval(paintClock, 30000);
  const stopIsland = () => { window.clearInterval(islandTimer); islandTimer = 0; };
  const runIsland = (on) => {
    if (!island || reduced.matches || islandDone || !on) { stopIsland(); return; }
    if (islandTimer) return;
    islandTimer = window.setInterval(() => {
      islandIdx += 1;
      if (islandIdx >= islandStates.length) { islandIdx = 0; islandDone = true; stopIsland(); }
      island.setAttribute("data-state", islandStates[islandIdx]);
    }, 3200);
  };

  if (showcase && tabs.length) {
    let idx = 0;
    let userPaused = reduced.matches;
    let hover = false;
    let inView = false;
    let timer = 0;

    const setScene = (i) => {
      idx = (i + tabs.length) % tabs.length;
      const layer = tabs[idx].getAttribute("data-scene");
      tabs.forEach((t, n) => {
        t.classList.toggle("is-active", n === idx);
        t.setAttribute("aria-pressed", String(n === idx));
      });
      shots.forEach((s) => {
        const on = s.getAttribute("data-layer") === layer;
        if (on) loadShot(s);
        s.classList.toggle("is-shown", on);
      });
      if (cap) cap.textContent = tabs[idx].getAttribute("data-cap");
    };
    const nextAuto = () => {
      for (let k = 1; k <= tabs.length; k++) {
        const n = (idx + k) % tabs.length;
        if (tabs[n].hasAttribute("data-auto")) return n;
      }
      return idx;
    };
    const paintPause = () => {
      if (!pauseBtn) return;
      pauseBtn.setAttribute("aria-pressed", String(userPaused));
      pauseBtn.setAttribute("aria-label", userPaused ? "Reanudar el cambio de capturas" : "Pausar el cambio de capturas");
      $("use", pauseBtn).setAttribute("href", userPaused ? "#i-play" : "#i-pause");
    };
    const sync = () => {
      window.clearInterval(timer);
      const running = !userPaused && !hover && inView && !document.hidden;
      runIsland(!userPaused && inView && !document.hidden);
      if (!running) return;
      timer = window.setInterval(() => setScene(nextAuto()), 5000);
    };
    const pauseByUser = () => { userPaused = true; paintPause(); sync(); };

    tabs.forEach((t, n) => t.addEventListener("click", () => { setScene(n); pauseByUser(); }));
    $(".tabs").addEventListener("keydown", (ev) => {
      if (ev.key !== "ArrowLeft" && ev.key !== "ArrowRight") return;
      const pos = tabs.indexOf(document.activeElement);
      if (pos < 0) return;
      ev.preventDefault();
      const n = (pos + (ev.key === "ArrowRight" ? 1 : -1) + tabs.length) % tabs.length;
      tabs[n].focus();
      setScene(n);
      pauseByUser();
    });
    if (pauseBtn) pauseBtn.addEventListener("click", () => { userPaused = !userPaused; paintPause(); sync(); });
    const zoom = $("#sim-zoom");
    if (zoom) zoom.addEventListener("click", () => { pauseByUser(); show(parseInt(tabs[idx].getAttribute("data-scene"), 10), zoom); });
    $("#sim-stage").addEventListener("mouseenter", () => { hover = true; sync(); });
    $("#sim-stage").addEventListener("mouseleave", () => { hover = false; sync(); });
    document.addEventListener("visibilitychange", sync);
    if ("IntersectionObserver" in window) {
      new IntersectionObserver((entries) => { inView = entries.some((e) => e.isIntersecting); sync(); }, { threshold: 0.3 }).observe(showcase);
    } else { inView = true; sync(); }
    paintPause();
    setScene(0);
  }

  // Pestañas Windows / Linux
  const osTabs = $$("[data-os-tab]");
  const osPanes = $$("[data-os-pane]");
  const pickOs = (tab, focus) => {
    const key = tab.getAttribute("data-os-tab");
    osTabs.forEach((t) => {
      const on = t === tab;
      t.classList.toggle("is-active", on);
      t.setAttribute("aria-selected", String(on));
      t.tabIndex = on ? 0 : -1;
    });
    osPanes.forEach((p) => { p.hidden = p.getAttribute("data-os-pane") !== key; });
    if (focus) tab.focus();
  };
  osTabs.forEach((t, i) => {
    t.addEventListener("click", () => pickOs(t));
    t.addEventListener("keydown", (ev) => {
      if (ev.key !== "ArrowLeft" && ev.key !== "ArrowRight") return;
      ev.preventDefault();
      pickOs(osTabs[(i + 1) % osTabs.length], true);
    });
  });

  // Descarga: se activa solo con enlaces https; mientras tanto, aviso por Discord.
  const httpsUrl = (raw) => {
    try { const u = new URL((raw || "").trim()); return u.protocol === "https:" ? u.href : ""; } catch (_) { return ""; }
  };
  const box = $("#download-box");
  if (box) {
    const isoUrl = httpsUrl(box.getAttribute("data-iso-url"));
    const exeUrl = httpsUrl(box.getAttribute("data-exe-url"));
    const setHash = (key, value) => {
      const dd = $('[data-hash="' + key + '"]');
      value = (value || "").trim();
      if (!dd || !/^[0-9a-f]{64}$/i.test(value)) return;
      dd.textContent = "";
      const code = document.createElement("code");
      code.textContent = value;
      dd.appendChild(code);
    };
    if (isoUrl) {
      const btn = $("#download-btn");
      btn.href = isoUrl;
      btn.removeAttribute("target");
      btn.textContent = "Descargar la ISO";
      $("#download-status").textContent = "Imagen oficial lista. Comprueba el SHA-256 y la firma antes de instalar.";
      $("#download-status-wrap").classList.add("is-ready");
      $("#iso-sha-link").href = isoUrl + ".sha256";
      $("#iso-sig-link").href = isoUrl + ".sig";
      $("#iso-links").hidden = false;
      setHash("iso", box.getAttribute("data-iso-sha"));
    }
    const exeBtn = $("#exe-btn");
    if (exeUrl && exeBtn) {
      exeBtn.href = exeUrl;
      exeBtn.setAttribute("download", "");
      exeBtn.classList.remove("btn--quiet", "is-disabled");
      exeBtn.removeAttribute("aria-disabled");
      $("span", exeBtn).textContent = "Descargar el asistente para Windows";
      const sha = $("#exe-sha");
      sha.href = exeUrl + ".sha256";
      sha.hidden = false;
      setHash("exe", box.getAttribute("data-exe-sha"));
    } else if (exeBtn) {
      exeBtn.addEventListener("click", (ev) => ev.preventDefault());
    }
  }

  // Copiar comandos
  $$(".copy[data-copy]").forEach((btn) => {
    const use = $("use", btn);
    btn.addEventListener("click", async () => {
      window.clearTimeout(btn._t);
      try {
        await navigator.clipboard.writeText(btn.getAttribute("data-copy"));
        btn.classList.add("is-copied");
        use.setAttribute("href", "#i-check");
        btn.setAttribute("aria-label", "Copiado");
      } catch (_) {
        btn.setAttribute("aria-label", "No se pudo copiar; selecciona el texto");
      }
      btn._t = window.setTimeout(() => {
        btn.classList.remove("is-copied");
        use.setAttribute("href", "#i-copy");
        btn.setAttribute("aria-label", "Copiar comando");
      }, 1600);
    });
  });
})();
