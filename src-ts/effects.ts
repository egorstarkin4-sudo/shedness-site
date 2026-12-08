// Shedness Site — Lightweight GPU CSS Snowfall (matches Shedness Launcher winter mode)
export {};

const LAYER_ID = "winter-snow-layer";
const FLAKE_COUNT = 54;

function initSnowfall(): void {
  if (typeof window === "undefined" || typeof document === "undefined") return;
  if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  if (document.getElementById(LAYER_ID)) return;

  const layer = document.createElement("div");
  layer.id = LAYER_ID;
  layer.setAttribute("aria-hidden", "true");

  const frag = document.createDocumentFragment();
  for (let i = 0; i < FLAKE_COUNT; i++) {
    const flake = document.createElement("span");
    const depth = Math.random();
    const isCrystal = depth > 0.58 && i % 3 === 0;
    flake.className = isCrystal ? "wf wf-crystal" : "wf wf-dot";

    const size = isCrystal ? 11 + depth * 9 : 3.5 + depth * 5.0;
    const duration = 7.0 + (1 - depth) * 9.0;
    const swayDur = 3.0 + Math.random() * 3.4;
    const delay = -(Math.random() * duration);
    const leftPct = Math.random() * 100;
    const swayPx = (14 + Math.random() * 26) * (Math.random() < 0.5 ? 1 : -1);
    const opacity = (0.32 + depth * 0.52).toFixed(2);

    flake.style.left = `${leftPct.toFixed(2)}%`;
    flake.style.width = `${size.toFixed(1)}px`;
    flake.style.height = `${size.toFixed(1)}px`;
    flake.style.opacity = opacity;
    flake.style.setProperty("--wf-dur", `${duration.toFixed(2)}s`);
    flake.style.setProperty("--wf-delay", `${delay.toFixed(2)}s`);
    flake.style.setProperty("--wf-sway-dur", `${swayDur.toFixed(2)}s`);
    flake.style.setProperty("--wf-sway", `${swayPx.toFixed(1)}px`);

    frag.appendChild(flake);
  }

  layer.appendChild(frag);
  document.body.appendChild(layer);
}

document.addEventListener("DOMContentLoaded", initSnowfall);
