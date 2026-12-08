// Smooth UI, scroll-reveal, launcher tab, dropdown, and page transitions powered by anime.js v3.2.2
export {};

interface AnimeInstance {
  (params: Record<string, unknown>): unknown;
  stagger: (val: number | [number, number], opts?: Record<string, unknown>) => unknown;
  remove: (targets: unknown) => void;
}

declare global {
  interface Window {
    anime?: AnimeInstance;
  }
}

function getAnime(): AnimeInstance | null {
  if (typeof window === "undefined") return null;
  if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return null;
  return typeof window.anime === "function" ? window.anime : null;
}

function animatePageEntrance(anime: AnimeInstance): void {
  const heroTargets = document.querySelectorAll(
    ".hero .hero-meta, .hero .hero-title, .hero .hero-sub, .hero .hero-cta-row",
  );
  const preview = document.getElementById("preview");
  const previewBar = document.querySelector(".preview-controls-bar");

  if (heroTargets.length > 0) {
    anime({
      targets: heroTargets,
      opacity: [0, 1],
      translateY: [10, 0],
      delay: anime.stagger(50, { start: 20 }),
      duration: 420,
      easing: "cubicBezier(0.22, 1, 0.36, 1)",
    });
    if (preview) {
      anime({
        targets: preview,
        opacity: [0, 1],
        translateY: [14, 0],
        scale: [0.985, 1],
        delay: 180,
        duration: 520,
        easing: "cubicBezier(0.22, 1, 0.36, 1)",
      });
    }
    if (previewBar) {
      anime({
        targets: previewBar,
        opacity: [0, 1],
        translateY: [8, 0],
        delay: 280,
        duration: 380,
        easing: "cubicBezier(0.22, 1, 0.36, 1)",
      });
    }
    return;
  }

  const pageCards = document.querySelectorAll("main > .glass-card, main > section > .glass-card");
  if (pageCards.length > 0) {
    anime({
      targets: pageCards,
      opacity: [0, 1],
      translateY: [10, 0],
      delay: anime.stagger(45),
      duration: 360,
      easing: "cubicBezier(0.22, 1, 0.36, 1)",
    });
  }
}

function initScrollReveals(anime: AnimeInstance): void {
  const sections = document.querySelectorAll<HTMLElement>(".section");
  if (sections.length === 0 || typeof IntersectionObserver !== "function") return;

  const observer = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        if (!entry.isIntersecting) return;
        const section = entry.target as HTMLElement;
        observer.unobserve(section);

        const targets = section.querySelectorAll(
          ".section-head, .ed-row, .feature-card, .feature-row, .release-card, .faq-item",
        );
        if (targets.length === 0) return;

        anime({
          targets,
          opacity: [0, 1],
          translateY: [12, 0],
          delay: anime.stagger(48),
          duration: 420,
          easing: "cubicBezier(0.22, 1, 0.36, 1)",
        });
      });
    },
    { threshold: 0.08, rootMargin: "0px 0px -32px 0px" },
  );

  sections.forEach((sec) => {
    const rect = sec.getBoundingClientRect();
    if (rect.top > window.innerHeight * 0.92) {
      sec
        .querySelectorAll<HTMLElement>(
          ".section-head, .ed-row, .feature-card, .feature-row, .release-card, .faq-item",
        )
        .forEach((el) => {
          el.style.opacity = "0";
        });
      observer.observe(sec);
    }
  });
}

function initScrollProgressBar(): void {
  const header = document.querySelector<HTMLElement>(".site-header");
  if (!header) return;
  const bar = document.createElement("div");
  bar.className = "scroll-progress";
  header.appendChild(bar);

  let raf = 0;
  const update = () => {
    raf = 0;
    const maxScroll = Math.max(1, document.documentElement.scrollHeight - window.innerHeight);
    const ratio = Math.max(0, Math.min(1, window.scrollY / maxScroll));
    bar.style.transform = `scaleX(${ratio.toFixed(4)})`;
  };
  window.addEventListener(
    "scroll",
    () => {
      if (!raf) raf = requestAnimationFrame(update);
    },
    { passive: true },
  );
  update();
}

function initSubtleCardLight(): void {
  const selector = ".feature-card, .feature-row, .release-card";
  document.addEventListener(
    "pointermove",
    (e) => {
      const target = (e.target as HTMLElement | null)?.closest<HTMLElement>(selector);
      if (!target) return;
      const rect = target.getBoundingClientRect();
      const x = ((e.clientX - rect.left) / Math.max(1, rect.width)) * 100;
      const y = ((e.clientY - rect.top) / Math.max(1, rect.height)) * 100;
      target.style.setProperty("--mx", `${x.toFixed(1)}%`);
      target.style.setProperty("--my", `${y.toFixed(1)}%`);
    },
    { passive: true },
  );
}

function initLauncherTabAnimations(anime: AnimeInstance): void {
  document.querySelectorAll<HTMLButtonElement>("[data-launcher-tab]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const target = btn.dataset.launcherTab;
      const view = document.querySelector<HTMLElement>(`[data-launcher-view="${target}"]`);
      if (!view) return;
      const cards = view.querySelectorAll(".glass-subcard");
      if (cards.length === 0) return;

      anime.remove(cards);
      anime({
        targets: cards,
        opacity: [0, 1],
        translateY: [10, 0],
        delay: anime.stagger(45),
        duration: 300,
        easing: "easeOutCubic",
      });
    });
  });

  document.querySelectorAll<HTMLButtonElement>("[data-loader-choice]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const pill = document.getElementById("preview-loader-pill");
      if (!pill) return;
      anime.remove(pill);
      anime({
        targets: pill,
        opacity: [0.4, 1],
        duration: 160,
        easing: "cubicBezier(0.22, 1, 0.36, 1)",
      });
    });
  });
}

function initFaqAnimations(anime: AnimeInstance): void {
  document.querySelectorAll<HTMLButtonElement>(".faq-trigger").forEach((btn) => {
    btn.addEventListener("click", () => {
      const item = btn.closest(".faq-item");
      const answer = item?.querySelector<HTMLElement>(".faq-answer");
      if (!item || !answer) return;
      window.requestAnimationFrame(() => {
        if (item.classList.contains("open")) {
          anime.remove(answer);
          anime({
            targets: answer,
            opacity: [0, 1],
            translateY: [-6, 0],
            duration: 260,
            easing: "easeOutCubic",
          });
        }
      });
    });
  });
}

function initDynamicPopupAnimations(anime: AnimeInstance): void {
  const observer = new MutationObserver((mutations) => {
    mutations.forEach((m) => {
      if (m.type !== "attributes" || m.attributeName !== "class") return;
      const el = m.target as HTMLElement;
      const isMenu = el.classList.contains("c-select-menu");
      const isAlert = el.classList.contains("alert-banner");
      const isDash = el.id === "dashboard-section" || el.id === "admin-console";

      if (!el.classList.contains("hidden")) {
        if (isMenu) {
          anime.remove(el);
          anime({
            targets: el,
            opacity: [0, 1],
            translateY: [-6, 0],
            scale: [0.97, 1],
            duration: 180,
            easing: "easeOutCubic",
          });
        } else if (isAlert) {
          anime.remove(el);
          anime({
            targets: el,
            opacity: [0, 1],
            translateY: [-8, 0],
            duration: 240,
            easing: "easeOutCubic",
          });
        } else if (isDash) {
          const cards = el.querySelectorAll(".glass-card");
          if (cards.length > 0) {
            anime.remove(cards);
            anime({
              targets: cards,
              opacity: [0, 1],
              translateY: [14, 0],
              delay: anime.stagger(55),
              duration: 420,
              easing: "easeOutExpo",
            });
          }
        }
      }
    });
  });

  observer.observe(document.body, {
    subtree: true,
    attributes: true,
    attributeFilter: ["class"],
  });
}

function initPageTransitions(anime: AnimeInstance): void {
  const content = document.querySelector<HTMLElement>(".site-content");
  if (!content) return;

  window.addEventListener("pageshow", () => {
    content.style.opacity = "1";
  });

  document.addEventListener("click", (e) => {
    if (e.defaultPrevented || e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) {
      return;
    }
    const anchor = (e.target as HTMLElement | null)?.closest("a");
    if (!anchor) return;
    if (anchor.hasAttribute("download") || anchor.target === "_blank") return;

    const href = anchor.getAttribute("href") ?? "";
    if (!href || href.startsWith("#") || href.startsWith("mailto:") || href.startsWith("tel:")) {
      return;
    }

    let dest: URL;
    try {
      dest = new URL(anchor.href, window.location.href);
    } catch {
      return;
    }
    if (dest.origin !== window.location.origin) return;
    if (dest.pathname === window.location.pathname && dest.hash) return;

    e.preventDefault();
    anime({
      targets: content,
      opacity: [1, 0],
      duration: 150,
      easing: "easeInQuad",
      complete: () => {
        window.location.href = dest.toString();
      },
    });
  });
}

function enhanceCustomSelects(): void {
  const selects = document.querySelectorAll<HTMLSelectElement>("select.input-field");
  if (selects.length === 0) return;

  const closeAll = (except?: HTMLElement) => {
    document.querySelectorAll<HTMLElement>(".c-select.open").forEach((el) => {
      if (el !== except) {
        el.classList.remove("open");
        el.querySelector(".c-select-menu")?.classList.add("hidden");
      }
    });
  };

  document.addEventListener("click", (e) => {
    const target = e.target as HTMLElement | null;
    if (!target?.closest(".c-select")) closeAll();
  });

  selects.forEach((sel) => {
    if (sel.dataset.cSelectInit === "1") return;
    sel.dataset.cSelectInit = "1";

    const wrap = document.createElement("div");
    wrap.className = "c-select";
    sel.parentNode?.insertBefore(wrap, sel);
    wrap.appendChild(sel);
    sel.classList.add("c-select-native");

    const trigger = document.createElement("button");
    trigger.type = "button";
    trigger.className = "c-select-trigger";

    const labelSpan = document.createElement("span");
    labelSpan.className = "tabular";
    labelSpan.style.overflow = "hidden";
    labelSpan.style.textOverflow = "ellipsis";
    labelSpan.style.whiteSpace = "nowrap";

    const arrow = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    arrow.setAttribute("viewBox", "0 0 24 24");
    arrow.setAttribute("class", "c-select-arrow");
    arrow.setAttribute("fill", "none");
    arrow.setAttribute("stroke", "currentColor");
    arrow.setAttribute("stroke-width", "1.75");
    const poly = document.createElementNS("http://www.w3.org/2000/svg", "polyline");
    poly.setAttribute("points", "6 9 12 15 18 9");
    arrow.appendChild(poly);

    trigger.append(labelSpan, arrow);

    const menu = document.createElement("div");
    menu.className = "c-select-menu hidden";

    wrap.append(trigger, menu);

    const sync = () => {
      const opts = Array.from(sel.options);
      const selected = opts[sel.selectedIndex] ?? opts[0];
      labelSpan.textContent = selected ? selected.textContent ?? "" : "—";
      menu.replaceChildren();
      opts.forEach((opt, idx) => {
        const item = document.createElement("div");
        item.className = "c-select-option tabular" + (idx === sel.selectedIndex ? " selected" : "");
        item.textContent = opt.textContent ?? "";
        item.addEventListener("click", () => {
          sel.selectedIndex = idx;
          sel.value = opt.value;
          sel.dispatchEvent(new Event("change", { bubbles: true }));
          sync();
          closeAll();
        });
        menu.appendChild(item);
      });
    };

    trigger.addEventListener("click", () => {
      const willOpen = !wrap.classList.contains("open");
      closeAll(wrap);
      wrap.classList.toggle("open", willOpen);
      menu.classList.toggle("hidden", !willOpen);
    });

    sel.addEventListener("change", sync);
    const mo = new MutationObserver(sync);
    mo.observe(sel, { childList: true, subtree: true, attributes: true });
    sync();
  });
}

document.addEventListener("DOMContentLoaded", () => {
  enhanceCustomSelects();
  initScrollProgressBar();
  initSubtleCardLight();

  const anime = getAnime();
  if (!anime) return;

  animatePageEntrance(anime);
  initScrollReveals(anime);
  initLauncherTabAnimations(anime);
  initFaqAnimations(anime);
  initDynamicPopupAnimations(anime);
  initPageTransitions(anime);
});
