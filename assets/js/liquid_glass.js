/*
 * Shedness Launcher — iOS 26 Liquid Glass Optical Engine (Optimized for 60+ FPS in Chromium/WebView2)
 *
 * Optimizations:
 *  - Pre-smoothed 128x96 / 96x40 Snell's Law convex-squircle displacement maps generated ONCE on Canvas
 *  - Minimal 2-primitive SVG filter graph (feImage -> feDisplacementMap) instead of 12-pass RGB split
 *  - objectBoundingBox mapping (zero Blink coordinate seams on any card aspect ratio)
 *  - Cached bounding rect on pointermove (zero per-frame layout thrashing)
 */
(() => {
  "use strict";

  const SVG_NS = "http://www.w3.org/2000/svg";
  const XLINK_NS = "http://www.w3.org/1999/xlink";
  const SVG_ID = "ios26-liquid-glass-svg";

  const N_AIR = 1.0;
  const N_GLASS = 1.52;

  function squircleHeight(t) {
    const u = 1 - Math.max(0, Math.min(1, t));
    return Math.pow(Math.max(0, 1 - u * u * u * u), 0.25);
  }

  function buildRefractionLUT(samples, ior) {
    const lut = new Float32Array(samples);
    let maxDisp = 0.0001;
    const eps = 1 / (samples * 2);

    for (let i = 0; i < samples; i++) {
      const t = (i + 0.5) / samples;
      const h0 = squircleHeight(Math.max(0, t - eps));
      const h1 = squircleHeight(Math.min(1, t + eps));
      const slope = Math.min(14.0, Math.max(0, (h1 - h0) / (2 * eps)));

      const invNorm = 1 / Math.sqrt(1 + slope * slope);
      const sinTheta1 = slope * invNorm;
      const sinTheta2 = Math.min(0.999, (N_AIR / ior) * sinTheta1);

      const theta1 = Math.asin(Math.min(0.999, sinTheta1));
      const theta2 = Math.asin(sinTheta2);
      const delta = Math.max(0, theta1 - theta2);

      const h = squircleHeight(t);
      const disp = Math.tan(delta) * (0.45 + 0.55 * h);
      lut[i] = disp;
      if (disp > maxDisp) maxDisp = disp;
    }

    for (let i = 0; i < samples; i++) {
      lut[i] /= maxDisp;
    }
    return lut;
  }

  function roundedRectInset(px, py, halfW, halfH, radius) {
    const r = Math.min(radius, halfW, halfH);
    const bx = halfW - r;
    const by = halfH - r;
    const qx = Math.abs(px) - bx;
    const qy = Math.abs(py) - by;

    const sx = px < 0 ? -1 : 1;
    const sy = py < 0 ? -1 : 1;

    if (qx > 0 && qy > 0) {
      const len = Math.sqrt(qx * qx + qy * qy) || 0.0001;
      const sdf = len - r;
      return {
        distFromEdge: Math.max(0, -sdf),
        nx: (qx / len) * sx,
        ny: (qy / len) * sy
      };
    } else {
      const dx = halfW - Math.abs(px);
      const dy = halfH - Math.abs(py);
      if (dx < dy) {
        return { distFromEdge: Math.max(0, dx), nx: sx, ny: 0 };
      } else {
        return { distFromEdge: Math.max(0, dy), nx: 0, ny: sy };
      }
    }
  }

  // Generates a compact, pre-smoothed Snell's Law displacement map ONCE at startup
  function generateDisplacementMap({ width, height, radius, bezelWidth, ior = N_GLASS }) {
    const rawCanvas = document.createElement("canvas");
    rawCanvas.width = width;
    rawCanvas.height = height;
    const rawCtx = rawCanvas.getContext("2d");
    const img = rawCtx.createImageData(width, height);
    const data = img.data;

    const lut = buildRefractionLUT(96, ior);
    const halfW = width * 0.5;
    const halfH = height * 0.5;

    for (let y = 0; y < height; y++) {
      const py = y + 0.5 - halfH;
      for (let x = 0; x < width; x++) {
        const px = x + 0.5 - halfW;
        const idx = (y * width + x) * 4;
        const { distFromEdge, nx, ny } = roundedRectInset(px, py, halfW, halfH, radius);

        if (distFromEdge >= bezelWidth) {
          data[idx] = 128;
          data[idx + 1] = 128;
          data[idx + 2] = 128;
          data[idx + 3] = 255;
        } else {
          const t = Math.max(0, Math.min(0.999, distFromEdge / bezelWidth));
          const lutIdx = Math.min(95, Math.floor(t * 96));
          const mag = lut[lutIdx];

          const innerSmooth = 1 - t * t * (3 - 2 * t);
          const outerSmooth = Math.min(1, distFromEdge / 1.8);
          const smooth = innerSmooth * outerSmooth;

          const dx = -nx * mag * smooth;
          const dy = -ny * mag * smooth;

          data[idx] = Math.max(0, Math.min(255, Math.round(128 + dx * 127)));
          data[idx + 1] = Math.max(0, Math.min(255, Math.round(128 + dy * 127)));
          data[idx + 2] = 128;
          data[idx + 3] = 255;
        }
      }
    }
    rawCtx.putImageData(img, 0, 0);

    // Pre-blur the displacement map once on CPU/Canvas so Chromium does NOT run feGaussianBlur every frame
    const outCanvas = document.createElement("canvas");
    outCanvas.width = width;
    outCanvas.height = height;
    const outCtx = outCanvas.getContext("2d");
    outCtx.fillStyle = "rgb(128,128,128)";
    outCtx.fillRect(0, 0, width, height);
    outCtx.filter = "blur(1.2px)";
    outCtx.drawImage(rawCanvas, 0, 0);

    return outCanvas.toDataURL("image/png");
  }

  function svgEl(tag, attrs = {}) {
    const el = document.createElementNS(SVG_NS, tag);
    for (const [k, v] of Object.entries(attrs)) {
      if (k === "href") {
        el.setAttribute("href", v);
        el.setAttributeNS(XLINK_NS, "xlink:href", v);
      } else {
        el.setAttribute(k, String(v));
      }
    }
    return el;
  }

  // Ultra-light 2-primitive SVG filter (feImage -> feDisplacementMap) for high FPS
  function buildFastFilterNode(id, { dispUri, scale }) {
    const filter = svgEl("filter", {
      id,
      x: "0",
      y: "0",
      width: "1",
      height: "1",
      filterUnits: "objectBoundingBox",
      primitiveUnits: "objectBoundingBox",
      "color-interpolation-filters": "sRGB"
    });

    filter.appendChild(svgEl("feImage", {
      href: dispUri,
      x: "0",
      y: "0",
      width: "1",
      height: "1",
      preserveAspectRatio: "none",
      result: "dispMap"
    }));

    filter.appendChild(svgEl("feDisplacementMap", {
      in: "SourceGraphic",
      in2: "dispMap",
      scale: scale.toFixed(4),
      xChannelSelector: "R",
      yChannelSelector: "G"
    }));

    return filter;
  }

  let cachedMaps = null;
  let svgBuilt = false;
  let rafUpdateId = 0;

  function getMaps() {
    if (cachedMaps) return cachedMaps;
    cachedMaps = {
      card: generateDisplacementMap({ width: 128, height: 96, radius: 14, bezelWidth: 13, ior: 1.52 }),
      pill: generateDisplacementMap({ width: 96, height: 40, radius: 18, bezelWidth: 9, ior: 1.56 }),
      chrome: generateDisplacementMap({ width: 128, height: 48, radius: 2, bezelWidth: 7, ior: 1.44 })
    };
    return cachedMaps;
  }

  function ensureSvgFilters() {
    if (svgBuilt && document.getElementById(SVG_ID)) return;
    let svg = document.getElementById(SVG_ID);
    if (!svg) {
      svg = svgEl("svg", { id: SVG_ID, "aria-hidden": "true", focusable: "false" });
      svg.style.position = "fixed";
      svg.style.top = "0";
      svg.style.left = "0";
      svg.style.width = "100%";
      svg.style.height = "100%";
      svg.style.pointerEvents = "none";
      svg.style.visibility = "hidden";
      svg.style.zIndex = "-1";
      document.body.appendChild(svg);
    }
    while (svg.firstChild) svg.removeChild(svg.firstChild);

    const maps = getMaps();
    const defs = svgEl("defs");
    defs.appendChild(buildFastFilterNode("lg-ios26-card", { dispUri: maps.card, scale: 0.032 }));
    defs.appendChild(buildFastFilterNode("lg-ios26-pill", { dispUri: maps.pill, scale: 0.048 }));
    defs.appendChild(buildFastFilterNode("lg-ios26-chrome", { dispUri: maps.chrome, scale: 0.015 }));
    svg.appendChild(defs);
    svgBuilt = true;
  }

  function applySettings({ enabled, blur = 18 }) {
    if (!enabled) {
      const existing = document.getElementById(SVG_ID);
      if (existing) existing.remove();
      svgBuilt = false;
      return;
    }

    const blurPx = Math.max(0, Math.min(36, Number(blur) || 0));
    document.body.style.setProperty("--lg-blur-card", `${Math.max(2, blurPx * 0.45).toFixed(1)}px`);
    document.body.style.setProperty("--lg-blur-pill", `${Math.max(1.5, blurPx * 0.32).toFixed(1)}px`);
    document.body.style.setProperty("--lg-blur-chrome", `${Math.max(3, blurPx * 0.55).toFixed(1)}px`);

    ensureSvgFilters();
  }

  // Interactive cursor-locked specular highlight with cached bounding rect (zero layout thrash)
  const INTERACTIVE_SELECTOR = [
    ".ember-whatsnew-card",
    ".ember-launch-dock",
    ".hero-card",
    ".card",
    ".ember-float-card",
    ".ember-drawer-card",
    ".crash-modal-card",
    ".feature-modal-card",
    ".auth-gate-card",
    ".ember-ram-pill",
    ".sidebar-account",
    ".play-folder-btn",
    ".btn-dark",
    ".btn-ghost",
    ".btn-primary",
    ".btn-accent",
    ".nav-item.active"
  ].join(",");

  let activeGlowEl = null;
  let activeRect = null;
  let pendingPointer = null;
  let pointerRaf = 0;

  function clearActiveGlow() {
    if (activeGlowEl) {
      activeGlowEl.classList.remove("lg-lit");
      activeGlowEl.style.removeProperty("--lg-mx");
      activeGlowEl.style.removeProperty("--lg-my");
      activeGlowEl = null;
      activeRect = null;
    }
  }

  function flushPointer() {
    pointerRaf = 0;
    if (!pendingPointer || !document.body.classList.contains("liquid-glass")) return;
    const { target, x, y } = pendingPointer;
    pendingPointer = null;

    const el = target && target.closest ? target.closest(INTERACTIVE_SELECTOR) : null;
    if (activeGlowEl !== el) {
      clearActiveGlow();
      activeGlowEl = el;
      if (el) {
        activeRect = el.getBoundingClientRect();
        el.classList.add("lg-lit");
      }
    }
    if (!activeGlowEl || !activeRect || activeRect.width < 4 || activeRect.height < 4) return;

    const mx = Math.max(0, Math.min(100, ((x - activeRect.left) / activeRect.width) * 100));
    const my = Math.max(0, Math.min(100, ((y - activeRect.top) / activeRect.height) * 100));
    activeGlowEl.style.setProperty("--lg-mx", `${mx.toFixed(1)}%`);
    activeGlowEl.style.setProperty("--lg-my", `${my.toFixed(1)}%`);
  }

  window.addEventListener("pointermove", (e) => {
    if (!document.body.classList.contains("liquid-glass")) return;
    pendingPointer = { target: e.target, x: e.clientX, y: e.clientY };
    if (!pointerRaf) {
      pointerRaf = requestAnimationFrame(flushPointer);
    }
  }, { passive: true });

  // Invalidate cached rect on scroll/resize so highlight stays pixel-accurate
  const invalidateRect = () => {
    if (activeGlowEl) activeRect = activeGlowEl.getBoundingClientRect();
  };
  window.addEventListener("scroll", invalidateRect, { passive: true, capture: true });
  window.addEventListener("resize", invalidateRect, { passive: true });
  window.addEventListener("pointerleave", clearActiveGlow, { passive: true });

  window.ShednessLiquidGlass = {
    update(opts) {
      if (rafUpdateId) cancelAnimationFrame(rafUpdateId);
      rafUpdateId = requestAnimationFrame(() => {
        rafUpdateId = 0;
        applySettings(opts || {});
      });
    }
  };
})();
