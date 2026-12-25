// AnuraOS: animaciones al bajar, recorrido, comparador, visor, descarga y copiar.
(function () {
  "use strict";

  document.documentElement.classList.add("js");
  const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  const smallScreen = window.matchMedia("(max-width: 700px)").matches;
  const $ = (sel, root) => (root || document).querySelector(sel);
  const $$ = (sel, root) => Array.from((root || document).querySelectorAll(sel));
  const cap = (name, w) => "assets/capturas/" + name + "-" + w + ".webp";
  const setOf = (name) => cap(name, 960) + " 960w, " + cap(name, 1920) + " 1920w, " + cap(name, 3840) + " 3840w";

  // ---------- navegación ----------
  const nav = $("#nav");
  const toggle = $(".nav__toggle");
  const links = $("#nav-links");
  const setMenu = (open, focusBack) => {
    nav.classList.toggle("is-open", open);
    toggle.setAttribute("aria-expanded", String(open));
    toggle.setAttribute("aria-label", open ? "Cerrar menú" : "Abrir menú");
    if (!open && focusBack) toggle.focus();
  };
  toggle.addEventListener("click", () => setMenu(!nav.classList.contains("is-open")));
  $$("a", links).forEach((a) => a.addEventListener("click", () => setMenu(false)));
  document.addEventListener("keydown", (ev) => { if (ev.key === "Escape" && nav.classList.contains("is-open")) setMenu(false, true); });

  if ("IntersectionObserver" in window) {
    const navLinks = $$("a[href^='#']", links);
    const spy = new IntersectionObserver((entries) => {
      entries.forEach((e) => {
        if (!e.isIntersecting) return;
        navLinks.forEach((a) => a.classList.toggle("is-current", a.getAttribute("href") === "#" + e.target.id));
      });
    }, { rootMargin: "-40% 0px -55% 0px" });
    navLinks.forEach((a) => { const t = document.getElementById(a.getAttribute("href").slice(1)); if (t) spy.observe(t); });
  }

  // ---------- aparición al entrar en pantalla ----------
  const rises = $$(".rise");
  if (reduced || !("IntersectionObserver" in window)) {
    rises.forEach((el) => el.classList.add("is-in"));
  } else {
    const io = new IntersectionObserver((entries) => {
      entries.forEach((e) => { if (e.isIntersecting) { e.target.classList.add("is-in"); io.unobserve(e.target); } });
    }, { rootMargin: "0px 0px -12% 0px" });
    rises.forEach((el) => io.observe(el));
  }

  // ---------- scroll: barra, pantalla que se endereza y recorrido ----------
  const steps = $$(".tour__step");
  const shots = $$(".tour__shot");
  const bar = $("#tour-bar");
  const desktopTour = window.matchMedia("(min-width: 961px)");
  let active = -1;

  const loadShot = (img) => {
    if (!img || img.getAttribute("src")) return;
    const name = img.getAttribute("data-src");
    img.sizes = "(max-width: 1280px) 64vw, 800px";
    img.srcset = setOf(name);
    img.src = cap(name, 1920);
  };
  const setStep = (i) => {
    if (i === active) return;
    active = i;
    steps.forEach((s, n) => s.classList.toggle("is-active", n === i));
    shots.forEach((s, n) => { if (n === i) loadShot(s); s.classList.toggle("is-shown", n === i); });
    loadShot(shots[i + 1]);
    if (bar) bar.style.width = ((i + 1) / steps.length * 100) + "%";
  };

  let ticking = false;
  const frame = () => {
    ticking = false;
    const vh = window.innerHeight;
    nav.classList.toggle("is-scrolled", window.scrollY > 12);
    if (steps.length && desktopTour.matches) {
      let pick = 0;
      steps.forEach((s, n) => { if (s.getBoundingClientRect().top < vh * 0.55) pick = n; });
      setStep(pick);
    }
  };
  const onScroll = () => { if (!ticking) { ticking = true; window.requestAnimationFrame(frame); } };
  window.addEventListener("scroll", onScroll, { passive: true });
  window.addEventListener("resize", onScroll);
  frame();


  // ---------- portada: la pantalla sigue al puntero y la isla cobra vida ----------
  const device = $("#hero-device");
  const stage = $("#hero-stage");
  if (device && !reduced && window.matchMedia("(pointer: fine)").matches) {
    stage.addEventListener("pointermove", (ev) => {
      const r = stage.getBoundingClientRect();
      const x = (ev.clientX - r.left) / r.width - 0.5;
      const y = (ev.clientY - r.top) / r.height - 0.5;
      device.style.setProperty("--ry", (-6 + x * 8).toFixed(2) + "deg");
      device.style.setProperty("--rx", (-y * 6).toFixed(2) + "deg");
    });
    stage.addEventListener("pointerleave", () => { device.style.removeProperty("--ry"); device.style.removeProperty("--rx"); });
  }

  // ---------- portada: video del escritorio en acción + galería de capturas ----------
  const HERO_SLIDES = [
    { video: true, name: "escritorio", lb: 0, cap: "Escritorio en acción" },
    { name: "lanzador", lb: 4, cap: "Lanzador de aplicaciones" },
    { name: "control", lb: 5, cap: "Centro de control" },
    { name: "ribbit", lb: 7, cap: "Ribbit AI" },
    { name: "tienda", lb: 1, cap: "Anura Store" },
    { name: "personalizar", lb: 2, cap: "Personalizar, en Estilos y Cristal" },
    { name: "escritorio-claro", lb: 8, cap: "Escritorio en modo claro" }
  ];
  const heroScreen = $("#hero-screen");
  const heroVideo = $("#hero-video");
  const heroImgA = $("#hero-img-a");
  const heroImgB = $("#hero-img-b");
  const heroCapTxt = $("#hero-cap-txt") || $("#hero-cap");
  const heroLiveDot = $("#hero-live-dot");
  const heroPrev = $("#hero-prev");
  const heroNext = $("#hero-next");
  const heroExpand = $("#hero-expand");
  const heroDots = $$("[data-hero-dot]");
  if (stage && heroScreen && heroImgA && heroImgB) {
    const layers = [heroImgA, heroImgB];
    const heroSizes = "(max-width: 960px) 94vw, 62vw";
    const heroConn = navigator.connection || navigator.mozConnection || navigator.webkitConnection;
    const heroSaveData = Boolean(heroConn && heroConn.saveData);
    let heroIdx = 0;
    let activeLayer = 0;
    let heroTimer = 0;
    const initRect = stage.getBoundingClientRect();
    let heroInView = initRect.top < window.innerHeight && initRect.bottom > 0;
    let heroHover = false;
    let heroFocus = false;
    let reqId = 0;

    const preloadSlide = (idx) => {
      const s = HERO_SLIDES[(idx + HERO_SLIDES.length) % HERO_SLIDES.length];
      if (s.video) return;
      const p = new Image();
      p.sizes = heroSizes;
      p.srcset = setOf(s.name);
      p.src = cap(s.name, 1920);
    };

    const syncHeroVideoPlayback = () => {
      if (!heroVideo) return;
      const shouldPlay = heroIdx === 0 && !reduced && !heroSaveData && heroInView && !document.hidden && !document.body.classList.contains("lb-open");
      if (shouldPlay) {
        heroVideo.classList.add("is-shown");
        const p = heroVideo.play();
        if (p && typeof p.catch === "function") {
          p.catch((err) => {
            if (err && err.name === "AbortError") return;
            heroVideo.classList.remove("is-shown");
            layers[activeLayer].classList.add("is-shown");
          });
        }
      } else if (!heroVideo.paused) {
        heroVideo.pause();
      }
    };

    if (heroVideo && (reduced || heroSaveData)) {
      heroVideo.classList.remove("is-shown");
      heroImgA.classList.add("is-shown");
    }

    const syncHeroUi = (slide, idx) => {
      if (heroCapTxt) heroCapTxt.textContent = slide.cap;
      if (heroLiveDot) heroLiveDot.hidden = !slide.video;
      heroDots.forEach((d, n) => {
        const on = n === idx;
        d.classList.toggle("is-active", on);
        d.setAttribute("aria-selected", String(on));
      });
      const lbVal = String(slide.lb);
      heroScreen.setAttribute("data-lb", lbVal);
      heroScreen.setAttribute("aria-label", "Ampliar: " + slide.cap);
      if (heroExpand) heroExpand.setAttribute("data-lb", lbVal);
    };

    const stopHeroTimer = () => {
      window.clearInterval(heroTimer);
      heroTimer = 0;
    };

    const startHeroTimer = () => {
      stopHeroTimer();
      // En la diapositiva 0 corre el reel en vivo en loop continuo; no lo interrumpimos con un temporizador corto.
      if (heroIdx === 0 || reduced || !heroInView || heroHover || heroFocus || document.hidden || document.body.classList.contains("lb-open")) return;
      heroTimer = window.setInterval(() => goHero(heroIdx + 1, false), 5000);
    };

    const goHero = (nextIdx, userInitiated) => {
      const idx = ((nextIdx % HERO_SLIDES.length) + HERO_SLIDES.length) % HERO_SLIDES.length;
      if (idx === heroIdx && userInitiated) {
        startHeroTimer();
        return;
      }
      if (idx === heroIdx) return;
      heroIdx = idx;
      const slide = HERO_SLIDES[idx];
      syncHeroUi(slide, idx);
      const id = ++reqId;

      if (slide.video && heroVideo && !reduced && !heroSaveData) {
        heroVideo.classList.add("is-shown");
        layers[0].classList.remove("is-shown");
        layers[1].classList.remove("is-shown");
        syncHeroVideoPlayback();
        stopHeroTimer();
        return;
      }

      if (heroVideo) {
        heroVideo.classList.remove("is-shown");
        if (!heroVideo.paused) heroVideo.pause();
      }

      const curImg = layers[activeLayer];
      const nextLayer = 1 - activeLayer;
      const nextImg = layers[nextLayer];

      const commitSwap = () => {
        if (id !== reqId) return;
        nextImg.classList.add("is-shown");
        curImg.classList.remove("is-shown");
        activeLayer = nextLayer;
        preloadSlide(idx + 1);
      };

      const targetSrc = cap(slide.name, 1920);
      nextImg.sizes = heroSizes;
      nextImg.alt = slide.cap;
      if (nextImg.getAttribute("src") === targetSrc && nextImg.complete) {
        nextImg.onload = nextImg.onerror = null;
        commitSwap();
      } else {
        nextImg.onload = () => {
          if (nextImg.decode) {
            nextImg.decode().then(commitSwap, commitSwap);
          } else {
            commitSwap();
          }
        };
        nextImg.onerror = commitSwap;
        nextImg.srcset = setOf(slide.name);
        nextImg.src = targetSrc;
      }

      if (userInitiated) startHeroTimer();
    };

    heroDots.forEach((d, n) => d.addEventListener("click", () => goHero(n, true)));
    if (heroPrev) heroPrev.addEventListener("click", () => goHero(heroIdx - 1, true));
    if (heroNext) heroNext.addEventListener("click", () => goHero(heroIdx + 1, true));

    stage.addEventListener("pointerenter", () => { heroHover = true; stopHeroTimer(); });
    stage.addEventListener("pointerleave", () => { heroHover = false; startHeroTimer(); });
    stage.addEventListener("focusin", () => { heroFocus = true; stopHeroTimer(); });
    stage.addEventListener("focusout", (ev) => {
      if (!stage.contains(ev.relatedTarget)) {
        heroFocus = false;
        startHeroTimer();
      }
    });
    document.addEventListener("visibilitychange", () => {
      syncHeroVideoPlayback();
      if (document.hidden) stopHeroTimer();
      else startHeroTimer();
    });
    if ("MutationObserver" in window) {
      new MutationObserver(() => {
        syncHeroVideoPlayback();
        if (document.body.classList.contains("lb-open")) stopHeroTimer();
        else startHeroTimer();
      }).observe(document.body, { attributes: true, attributeFilter: ["class"] });
    }
    if ("IntersectionObserver" in window) {
      new IntersectionObserver((entries) => {
        heroInView = entries[0].isIntersecting;
        syncHeroVideoPlayback();
        if (heroInView) startHeroTimer();
        else stopHeroTimer();
      }, { threshold: 0.2 }).observe(stage);
    }

    syncHeroVideoPlayback();
    if (!reduced) {
      preloadSlide(1);
    }
  }

  const isle = $("#isle");
  const paintClock = () => {
    const now = new Date();
    const t = $("#isle-time"), d = $("#isle-date");
    if (t) t.textContent = now.toLocaleTimeString("es", { hour: "2-digit", minute: "2-digit", hour12: false });
    if (d) d.textContent = now.toLocaleDateString("es", { weekday: "short" }).replace(".", "") + " " + now.getDate();
  };
  paintClock();
  window.setInterval(paintClock, 30000);
  if (isle && !reduced && !smallScreen) {
    const order = ["clock", "music", "clock", "ribbit", "clock", "game"];
    let k = 0, rounds = 0, timer = 0, seen = false;
    const run = (on) => {
      window.clearInterval(timer);
      if (!on || rounds >= 3) return;
      timer = window.setInterval(() => {
        k = (k + 1) % order.length;
        if (k === 0) rounds += 1;
        isle.setAttribute("data-state", order[k]);
        if (rounds >= 3) { isle.setAttribute("data-state", "clock"); window.clearInterval(timer); }
      }, 2600);
    };
    if ("IntersectionObserver" in window) {
      new IntersectionObserver((e) => { seen = e[0].isIntersecting; run(seen && !document.hidden); }, { threshold: 0.3 }).observe(isle);
      document.addEventListener("visibilitychange", () => run(seen && !document.hidden));
    }
  }

  // ---------- Ribbit: loop transparente con respaldo estático ----------
  const WEBM_IDLE_SRC = "assets/ribbit-idle.webm";
  const WEBP_IDLE_SRC = "assets/ribbit-idle.webp";
  const STATIC_IDLE_SRC = "assets/ribbit-quieto.webp";
  const moodSrc = (s) => {
    if (s === "quieto" && useAnimatedWebpFallback) return WEBP_IDLE_SRC;
    return "assets/ribbit-" + s + ".webp" + (s === "enojado" ? "?v=2" : "");
  };

  // Safari / WebKit en iOS no decodifica canal alfa en WebM (pinta fondo negro): allí usamos WebP animado transparente.
  const ua = navigator.userAgent || "";
  const isAppleWebKit = /AppleWebKit/i.test(ua) && !/Chrome|Chromium|CriOS|Edg|OPR|FxiOS|Firefox/i.test(ua);
  const conn = navigator.connection || navigator.mozConnection || navigator.webkitConnection;
  const saveData = Boolean(conn && conn.saveData);
  const slowNet = Boolean(conn && /^(slow-2g|2g)$/i.test(String(conn.effectiveType || "")));
  let useAnimatedWebpFallback = false;

  const initRibbitLoops = () => {
    if (reduced || saveData || slowNet) return;
    const videos = $$("[data-ribbit-video]");
    if (!videos.length) return;

    const testVid = document.createElement("video");
    const canPlayVp9 = !isAppleWebKit && Boolean(
      testVid.canPlayType && (
        testVid.canPlayType('video/webm; codecs="vp9"') ||
        testVid.canPlayType("video/webm")
      )
    );

    if (!canPlayVp9) {
      // iOS Safari / navegadores sin WebM alfa: sube las imágenes estáticas al loop WebP RGBA sin bloquear la carga.
      const probe = new Image();
      probe.onload = () => {
        useAnimatedWebpFallback = true;
        $$(".ribbit-stage").forEach((st) => {
          if (st.classList.contains("is-mood-override") || st.classList.contains("has-3d")) return;
          const img = $(".ribbit-media__img", st);
          if (img) {
            img.onerror = () => { img.onerror = null; img.src = STATIC_IDLE_SRC; };
            img.src = WEBP_IDLE_SRC;
          }
        });
      };
      probe.src = WEBP_IDLE_SRC;
      return;
    }

    const playStageVideo = (v) => {
      const stageEl = v.closest(".ribbit-stage");
      if (!stageEl || stageEl.classList.contains("has-3d")) return;
      if (!v.getAttribute("src")) {
        v.src = WEBM_IDLE_SRC;
        v.load();
      }
      const p = v.play();
      if (p && typeof p.catch === "function") {
        p.catch(() => {
          stageEl.classList.remove("is-video-on");
        });
      }
    };

    videos.forEach((v) => {
      const stageEl = v.closest(".ribbit-stage");
      if (!stageEl) return;
      v.addEventListener("playing", () => {
        if (!stageEl.classList.contains("has-3d")) stageEl.classList.add("is-video-on");
      });
      v.addEventListener("error", () => {
        stageEl.classList.remove("is-video-on");
      });
    });

    if ("IntersectionObserver" in window) {
      const vio = new IntersectionObserver((entries) => {
        entries.forEach((e) => {
          const v = e.target;
          const st = v.closest(".ribbit-stage");
          if (e.isIntersecting && (!st || !st.classList.contains("has-3d"))) {
            playStageVideo(v);
          } else if (!v.paused) {
            v.pause();
          }
        });
      }, { rootMargin: "120px 0px" });
      videos.forEach((v) => vio.observe(v));
    } else {
      videos.forEach(playStageVideo);
    }
  };

  if (document.readyState === "complete") {
    initRibbitLoops();
  } else {
    window.addEventListener("load", initRibbitLoops, { once: true });
  }

  // ---------- Ribbit en la esquina y ánimo por sección ----------
  const heroSection = $(".hero");
  const buddy = $("#buddy");
  const orb = $("#buddy-orb");
  const say = $("#buddy-say");
  const face = $("#buddy-img");
  const buddyVideo = $("#buddy-video");

  let ribbit3d = null;
  let currentSectionMood = "quieto";
  let heroIsVisible = true;
  let buddyMoodActive = false;

  const setStageStaticMood = (stageEl, imgEl, mood) => {
    if (!stageEl || !imgEl) return;
    if (mood === "quieto") {
      stageEl.classList.remove("is-mood-override");
      imgEl.src = moodSrc("quieto");
    } else {
      stageEl.classList.add("is-mood-override");
      imgEl.onerror = () => { imgEl.onerror = null; imgEl.src = STATIC_IDLE_SRC; };
      imgEl.src = moodSrc(mood);
    }
  };

  if (buddy && orb && say && face) {
    ["quieto", "feliz", "escuchando", "pensando", "enojado"].forEach((s) => {
      const p = new Image();
      p.src = "assets/ribbit-" + s + ".webp" + (s === "enojado" ? "?v=2" : "");
    });

    const TIPS = [
      ["feliz", "Pulsa Super + A en AnuraOS para abrirme y preguntarme lo que necesites."],
      ["pensando", "En Personalizar › Juegos puedes revisar ProtonDB, limpiar shaders y respaldar tus partidas."],
      ["escuchando", "Anura Store junta paquetes nativos y Flatpak en una sola ficha, sin duplicados."],
      ["feliz", "Arrastra el comparador para ver el modo oscuro y claro sobre el mismo escritorio."],
      ["pensando", "Si alguna actualización falla, vuelves atrás desde una copia Btrfs al encender el PC."],
      ["escuchando", "No necesitas pendrive: el asistente de Windows prepara un arranque temporal seguro."],
      ["feliz", "Activa el DNS con filtro de anuncios en un clic desde Personalizar o con ribbit dns."],
      ["pensando", "Cuando me cierras en el escritorio, libero la memoria RAM al instante."],
    ];
    const ANGRY_LINES = ["Ya basta!!", "Ya basta!!", "¡Oye, que me mareo!", "¡En serio, ya basta!!"];

    let tipIdx = 0;
    let hideTimer = 0;
    let calmTimer = 0;
    let smileTimer = 0;
    let angry = false;
    let angryHits = 0;
    let clickTimes = [];

    const clearAllTimers = () => {
      window.clearTimeout(hideTimer);
      window.clearTimeout(calmTimer);
      window.clearTimeout(smileTimer);
    };

    const setBuddyMoodVisual = (mood) => {
      buddyMoodActive = mood !== "quieto";
      if (ribbit3d) {
        ribbit3d.setState(mood, { hop: mood === "feliz", shake: mood === "enojado" });
      }
      setStageStaticMood(orb, face, mood);
    };

    const setBubble = (mood, text) => {
      setBuddyMoodVisual(mood);
      say.textContent = text;
      say.hidden = false;
      orb.setAttribute("aria-expanded", "true");
    };

    const hideBubble = () => {
      say.hidden = true;
      orb.setAttribute("aria-expanded", "false");
      buddyMoodActive = false;
      if (!angry) {
        if (ribbit3d) {
          ribbit3d.setState(currentSectionMood, { react: false });
        }
        setStageStaticMood(orb, face, currentSectionMood === "quieto" ? "quieto" : currentSectionMood);
        if (currentSectionMood === "quieto") orb.classList.remove("is-mood-override");
      }
    };

    const showTipOnDemand = () => {
      const tip = TIPS[tipIdx % TIPS.length];
      tipIdx += 1;
      buddy.classList.remove("is-angry", "is-calming");
      setBubble(tip[0], tip[1]);
      if (ribbit3d && tip[0] === "escuchando") ribbit3d.wink();
      window.clearTimeout(hideTimer);
      hideTimer = window.setTimeout(hideBubble, 5200);
    };

    const startCalmDown = () => {
      clearAllTimers();
      calmTimer = window.setTimeout(() => {
        buddy.classList.remove("is-angry");
        buddy.classList.add("is-calming");
        setBubble("pensando", "Uff… está bien, ya pasó.");
        smileTimer = window.setTimeout(() => {
          angry = false;
          angryHits = 0;
          buddy.classList.remove("is-calming");
          setBubble("feliz", "Ahora sí. Seguimos viendo AnuraOS.");
          hideTimer = window.setTimeout(hideBubble, 3200);
        }, 2200);
      }, 2600);
    };

    const triggerAngry = () => {
      clearAllTimers();
      angry = true;
      const line = ANGRY_LINES[angryHits % ANGRY_LINES.length];
      angryHits += 1;
      buddy.classList.remove("is-calming", "is-angry");
      void orb.offsetWidth;
      buddy.classList.add("is-angry");
      setBubble("enojado", line);
      startCalmDown();
    };

    // Solo muestra globo de texto cuando el usuario hace clic en Ribbit (nunca sale solo a cada rato)
    orb.addEventListener("click", () => {
      const now = Date.now();
      clickTimes = clickTimes.filter((t) => now - t < 2200);
      clickTimes.push(now);

      if (angry || clickTimes.length >= 5) {
        triggerAngry();
        return;
      }

      if (!say.hidden && clickTimes.length <= 2) {
        clearAllTimers();
        hideBubble();
        return;
      }

      clearAllTimers();
      showTipOnDemand();
    });

    // Escala levemente mayor mientras está recibiendo en el Hero, más compacto al bajar
    if (heroSection && "IntersectionObserver" in window) {
      new IntersectionObserver((entries) => {
        heroIsVisible = entries[0].isIntersecting;
        buddy.classList.toggle("is-in-hero", heroIsVisible);
      }, { threshold: 0.2 }).observe(heroSection);
    }

    // Cambia el ánimo de Ribbit silenciosamente al pasar por cada sección
    const SECTION_MOODS = [
      [".hero", "quieto"],
      [".news", "escuchando"],
      ["#escritorio", "escuchando"],
      [".modes", "feliz"],
      ["#tienda", "feliz"],
      [".custom", "pensando"],
      ["#juegos", "pensando"],
      ["#instalar", "escuchando"],
      ["#descarga", "feliz"],
      ["#preguntas", "pensando"]
    ];
    if ("IntersectionObserver" in window) {
      const moodObserver = new IntersectionObserver((entries) => {
        entries.forEach((e) => {
          if (!e.isIntersecting) return;
          const nextMood = e.target.getAttribute("data-ribbit-mood") || "quieto";
          if (nextMood === currentSectionMood) return;
          currentSectionMood = nextMood;
          if (ribbit3d && !angry) {
            ribbit3d.setState(nextMood, { hop: nextMood === "feliz" && !heroIsVisible, react: false });
          } else if (!angry && !buddyMoodActive && say.hidden) {
            if (nextMood === "quieto") {
              setStageStaticMood(orb, face, "quieto");
            } else {
              setStageStaticMood(orb, face, nextMood);
              window.setTimeout(() => {
                if (!angry && !buddyMoodActive && say.hidden) setStageStaticMood(orb, face, "quieto");
              }, 2000);
            }
          }
        });
      }, { rootMargin: "-35% 0px -45% 0px" });

      SECTION_MOODS.forEach(([sel, mood]) => {
        const el = $(sel);
        if (el) {
          el.setAttribute("data-ribbit-mood", mood);
          moodObserver.observe(el);
        }
      });
    }
  }

  // ---------- Ribbit 3D en escritorio (carga diferida; en celular queda el video) ----------
  const shouldLazyLoad3D = () => {
    if (reduced || saveData) return false;
    if (window.matchMedia("(max-width: 960px)").matches) return false;
    if (window.matchMedia("(pointer: coarse)").matches && !window.matchMedia("(pointer: fine)").matches) return false;
    if (conn && /^(slow-2g|2g|3g)$/i.test(String(conn.effectiveType || ""))) return false;
    return Boolean(orb);
  };

  if (shouldLazyLoad3D()) {
    const bootRibbit3D = () => {
      import("./ribbit3d/ribbit-3d.js?v=4")
        .then(async (mod) => {
          if (!mod.canRunRibbit3D()) return;
          const instance = await mod.createRibbit3D(orb, {
            glbUrl: "assets/ribbit.glb?v=2",
            dracoPath: "ribbit3d/draco/",
            initialState: currentSectionMood,
            onFallback: () => {
              orb.classList.remove("has-3d");
              ribbit3d = null;
              initRibbitLoops();
            }
          });
          ribbit3d = instance;
          orb.classList.add("has-3d");
          if (buddyVideo && !buddyVideo.paused) buddyVideo.pause();

          // Saludo silencioso y continuo con la mano al llegar a la portada (sin salto de escala ni globo)
          if (heroIsVisible) {
            window.setTimeout(() => {
              if (ribbit3d && heroIsVisible) {
                ribbit3d.setState("feliz", { hop: false, react: false });
                ribbit3d.wave();
                window.setTimeout(() => {
                  if (ribbit3d) ribbit3d.setState(currentSectionMood, { react: false });
                }, 1650);
              }
            }, 400);
          }

          // Mira el cursor en tiempo real desde la esquina
          let ptrRaf = 0;
          let lastClientX = window.innerWidth * 0.5;
          let lastClientY = window.innerHeight * 0.4;
          const applyPointer = () => {
            ptrRaf = 0;
            if (!ribbit3d || !orb) return;
            const r = orb.getBoundingClientRect();
            const cx = r.left + r.width * 0.5;
            const cy = r.top + r.height * 0.5;
            const spanX = Math.max(300, window.innerWidth * 0.75);
            const spanY = Math.max(260, window.innerHeight * 0.75);
            const nx = Math.max(-1, Math.min(1, (lastClientX - cx) / spanX));
            const ny = Math.max(-1, Math.min(1, (cy - lastClientY) / spanY));
            ribbit3d.setPointer(nx, ny);
          };
          window.addEventListener("pointermove", (ev) => {
            lastClientX = ev.clientX;
            lastClientY = ev.clientY;
            if (!ptrRaf) ptrRaf = window.requestAnimationFrame(applyPointer);
          }, { passive: true });

          // Reacciona físicamente al scroll (squash e inercia líquida)
          let prevScrollY = window.scrollY;
          window.addEventListener("scroll", () => {
            const sy = window.scrollY;
            const dy = sy - prevScrollY;
            prevScrollY = sy;
            if (!ribbit3d || Math.abs(dy) < 1) return;
            ribbit3d.addScrollImpulse(Math.max(-0.9, Math.min(0.9, -dy * 0.012)));
          }, { passive: true });
        })
        .catch(() => {
          // Fallback silencioso a WebM / WebP estático si falla la red o WebGL
        });
    };

    const scheduleIdleBoot = () => {
      if ("requestIdleCallback" in window) {
        window.requestIdleCallback(bootRibbit3D, { timeout: 1800 });
      } else {
        window.setTimeout(bootRibbit3D, 350);
      }
    };

    if (document.readyState === "complete") {
      scheduleIdleBoot();
    } else {
      window.addEventListener("load", scheduleIdleBoot, { once: true });
    }
  }

  // ---------- comparador claro / oscuro ----------
  const compare = $("#compare");
  const range = $("#compare-range");
  if (compare && range) {
    const paint = (v) => compare.style.setProperty("--pos", v + "%");
    const touched = () => { range.dataset.touched = "1"; };
    range.addEventListener("input", () => paint(range.value));
    range.addEventListener("pointerdown", () => { touched(); compare.classList.add("is-drag"); });
    range.addEventListener("keydown", touched);
    window.addEventListener("pointerup", () => compare.classList.remove("is-drag"));
    paint(range.value);
    // un vaivén la primera vez que aparece, para que se note que se arrastra
    if (!reduced && "IntersectionObserver" in window) {
      const hint = new IntersectionObserver((entries) => {
        if (!entries.some((e) => e.isIntersecting)) return;
        hint.disconnect();
        window.setTimeout(() => {
          const t0 = performance.now();
          const step = (t) => {
            if (range.dataset.touched) return;
            const k = Math.min(1, (t - t0) / 2000);
            const v = 50 + Math.sin(k * Math.PI * 2) * 20 * (1 - k);
            range.value = v; paint(v);
            if (k < 1) window.requestAnimationFrame(step);
          };
          window.requestAnimationFrame(step);
        }, 400);
      }, { threshold: 0.6 });
      hint.observe(compare);
    }
  }

  // ---------- contador de apps: cifra exacta real del catálogo (pacman + CachyOS + Flathub, nunca arranca en 0) ----------
  const count = $("#app-count");
  const countWrap = $("#store-counter");
  if (count) {
    const fmt = (n) => String(Math.floor(n)).replace(/\B(?=(\d{3})+(?!\d))/g, "\u00a0");
    let targetApps = Math.max(20000, parseInt(count.getAttribute("data-to"), 10) || 20587);
    let animatedDone = false;

    const applyFinalCount = (val) => {
      targetApps = val;
      count.setAttribute("data-to", String(val));
      count.textContent = fmt(val);
      if (countWrap) {
        countWrap.setAttribute("aria-label", String(val).replace(/\B(?=(\d{3})+(?!\d))/g, " ") + " aplicaciones en el catálogo");
      }
    };

    applyFinalCount(targetApps);

    (async () => {
      try {
        const r = await fetch("/api/catalogo", { headers: { accept: "application/json" } });
        if (!r.ok) return;
        const d = await r.json();
        const live = Math.floor(Number(d && d.apps));
        if (Number.isFinite(live) && live >= 20000) {
          targetApps = live;
          if (animatedDone || reduced || !("IntersectionObserver" in window)) {
            applyFinalCount(targetApps);
          } else {
            count.textContent = fmt(targetApps);
          }
        }
      } catch (_) {}
    })();

    if (!reduced && "IntersectionObserver" in window) {
      const watchTarget = countWrap || count;
      const watch = new IntersectionObserver((entries) => {
        if (!entries.some((e) => e.isIntersecting)) return;
        watch.disconnect();
        const from = Math.max(16000, targetApps - 4200);
        const t0 = performance.now();
        const tick = (t) => {
          const k = Math.min(1, (t - t0) / 1100);
          const cur = Math.round(from + (targetApps - from) * (1 - Math.pow(1 - k, 3)));
          count.textContent = fmt(cur);
          if (k < 1) {
            window.requestAnimationFrame(tick);
          } else {
            animatedDone = true;
            applyFinalCount(targetApps);
          }
        };
        window.requestAnimationFrame(tick);
      }, { threshold: 0.08 });
      watch.observe(watchTarget);
    }
  }

  // ---------- personalizar: oscuro / claro ----------
  const customImg = $("#custom-img");
  const customBtns = $$("[data-custom]");
  customBtns.forEach((b) => b.addEventListener("click", () => {
    const name = b.getAttribute("data-custom");
    customBtns.forEach((o) => { const on = o === b; o.classList.toggle("is-active", on); o.setAttribute("aria-pressed", String(on)); });
    customImg.style.opacity = "0";
    window.setTimeout(() => {
      customImg.onload = () => { customImg.style.opacity = "1"; };
      customImg.srcset = setOf(name);
      customImg.src = cap(name, 1920);
      customImg.alt = name === "personalizar" ? "Personalizar en modo oscuro, en Estilos y Cristal" : "Personalizar en modo claro";
    }, reduced ? 0 : 220);
    $("#custom-frame").setAttribute("data-lb", name === "personalizar" ? "2" : "3");
  }));

  // ---------- visor ----------
  const GALLERY = [
    { name: "escritorio", cap: "Escritorio en modo oscuro" },
    { name: "tienda", cap: "Anura Store" },
    { name: "personalizar", cap: "Personalizar, en Estilos y Cristal" },
    { name: "personalizar-claro", cap: "Personalizar en modo claro" },
    { name: "lanzador", cap: "Lanzador de aplicaciones" },
    { name: "control", cap: "Centro de control" },
    { name: "dashboard", cap: "Panel de inicio" },
    { name: "ribbit", cap: "Ribbit AI" },
    { name: "escritorio-claro", cap: "Escritorio en modo claro" },
    { name: "bienvenida", cap: "Bienvenida al primer arranque" }
  ];
  const lb = $("#lightbox");
  const lbImg = $("#lb-img");
  const big = window.matchMedia("(min-width: 1600px)");
  let current = 0;
  let opener = null;
  const show = (i, trigger) => {
    const first = lb.hidden;
    if (trigger) opener = trigger;
    current = (i + GALLERY.length) % GALLERY.length;
    const g = GALLERY[current];
    lbImg.src = cap(g.name, big.matches ? 3840 : 1920);
    lbImg.alt = g.cap;
    $("#lb-cap").textContent = g.cap;
    $("#lb-count").textContent = (current + 1) + " de " + GALLERY.length;
    lb.hidden = false;
    document.body.classList.add("lb-open");
    if (first) $(".lightbox__close", lb).focus();
  };
  const close = () => {
    if (lb.hidden) return;
    lb.hidden = true;
    document.body.classList.remove("lb-open");
    if (opener) opener.focus();
    opener = null;
  };
  $$("[data-lb]").forEach((b) => b.addEventListener("click", () => show(parseInt(b.getAttribute("data-lb"), 10) || 0, b)));
  $(".lightbox__close", lb).addEventListener("click", close);
  $(".lightbox__prev", lb).addEventListener("click", () => show(current - 1));
  $(".lightbox__next", lb).addEventListener("click", () => show(current + 1));
  lb.addEventListener("click", (ev) => { if (ev.target === lb) close(); });
  let sx = 0;
  lb.addEventListener("touchstart", (ev) => { sx = ev.changedTouches[0].clientX; }, { passive: true });
  lb.addEventListener("touchend", (ev) => { const dx = ev.changedTouches[0].clientX - sx; if (Math.abs(dx) > 48) show(current + (dx < 0 ? 1 : -1)); }, { passive: true });
  document.addEventListener("keydown", (ev) => {
    if (lb.hidden) return;
    if (ev.key === "Escape") close();
    else if (ev.key === "ArrowLeft") show(current - 1);
    else if (ev.key === "ArrowRight") show(current + 1);
    else if (ev.key === "Tab") {
      const f = $$("button", lb).filter((b) => b.offsetParent !== null);
      const a = f[0], z = f[f.length - 1];
      if (ev.shiftKey && document.activeElement === a) { ev.preventDefault(); z.focus(); }
      else if (!ev.shiftKey && document.activeElement === z) { ev.preventDefault(); a.focus(); }
    }
  });

  // ---------- pestañas Windows / Linux ----------
  const osTabs = $$("[data-os-tab]");
  const osPanes = $$("[data-os-pane]");
  const pickOs = (tab, focus) => {
    const key = tab.getAttribute("data-os-tab");
    osTabs.forEach((t) => { const on = t === tab; t.classList.toggle("is-active", on); t.setAttribute("aria-selected", String(on)); t.tabIndex = on ? 0 : -1; });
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

  // ---------- descarga: se activa solo con enlaces https ----------
  const httpsUrl = (raw) => { try { const u = new URL((raw || "").trim()); return u.protocol === "https:" ? u.href : ""; } catch (_) { return ""; } };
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
    const sidecar = (url, ext) => (url.endsWith("/download") ? url.slice(0, -9) + ext + "/download" : url + ext);
    if (isoUrl) {
      const btn = $("#download-btn");
      btn.href = isoUrl;
      btn.removeAttribute("target");
      btn.textContent = "Descargar la ISO";
      $("#download-status").textContent = "Imagen oficial lista. Comprueba el SHA-256 y la firma antes de instalar.";
      $(".status", box).classList.add("is-ready");
      $("#iso-sha-link").href = sidecar(isoUrl, ".sha256");
      $("#iso-sig-link").href = sidecar(isoUrl, ".sig");
      $("#iso-links").hidden = false;
      setHash("iso", box.getAttribute("data-iso-sha"));
    }
    const exeBtn = $("#exe-btn");
    const dlExeBtn = $("#download-exe-btn");
    const dlExeSha = $("#download-exe-sha");
    if (exeUrl && exeBtn) {
      exeBtn.href = exeUrl;
      exeBtn.setAttribute("download", "");
      exeBtn.classList.remove("is-disabled");
      exeBtn.removeAttribute("aria-disabled");
      $("span", exeBtn).textContent = "Descargar el asistente para Windows";
      const sha = $("#exe-sha");
      sha.href = sidecar(exeUrl, ".sha256");
      sha.hidden = false;
      if (dlExeBtn) {
        dlExeBtn.href = exeUrl;
        dlExeBtn.setAttribute("download", "");
        dlExeBtn.hidden = false;
      }
      if (dlExeSha) {
        dlExeSha.href = sidecar(exeUrl, ".sha256");
        dlExeSha.hidden = false;
      }
      setHash("exe", box.getAttribute("data-exe-sha"));
    } else if (exeBtn) {
      exeBtn.addEventListener("click", (ev) => ev.preventDefault());
    }
  }

  // ---------- copiar comandos ----------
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
