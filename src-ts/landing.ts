import { getSupabaseClient } from "./api";

interface PublicRelease {
  id: string;
  version: string;
  platform: string;
  channel: string;
  file_name: string;
  file_size: number;
  sha256: string;
  min_os: string;
}

function initLauncherTabs(): void {
  const navBtns = document.querySelectorAll<HTMLButtonElement>("[data-launcher-tab]");
  const views = document.querySelectorAll<HTMLElement>("[data-launcher-view]");

  navBtns.forEach((btn) => {
    btn.addEventListener("click", () => {
      const target = btn.dataset.launcherTab;
      navBtns.forEach((b) => b.classList.toggle("active", b === btn));
      views.forEach((v) => v.classList.toggle("active", v.dataset.launcherView === target));
    });
  });

  const loaderBtns = document.querySelectorAll<HTMLButtonElement>("[data-loader-choice]");
  const loaderPill = document.getElementById("preview-loader-pill");
  const consoleLine = document.getElementById("preview-console-line");

  const LOADER_LABELS: Record<string, string> = {
    vanilla: "Vanilla",
    fabric: "Fabric",
    quilt: "Quilt",
    neoforge: "NeoForge",
    forge: "Forge",
  };

  let currentLoader = "fabric";
  const updateConsoleLine = () => {
    if (!consoleLine) return;
    const tFn = window.ShednessSiteI18n?.t;
    consoleLine.textContent = tFn
      ? tFn("prof.consoleReady", { loader: currentLoader })
      : `[Shedness] Профиль ${currentLoader} 1.21.11 готов к запуску`;
  };

  loaderBtns.forEach((btn) => {
    btn.addEventListener("click", () => {
      const val = btn.dataset.loaderChoice ?? "fabric";
      currentLoader = val;
      loaderBtns.forEach((b) => b.classList.toggle("active", b === btn));
      if (loaderPill) loaderPill.textContent = LOADER_LABELS[val] ?? val;
      updateConsoleLine();
    });
  });

  window.addEventListener("shedness:lang-change", updateConsoleLine);
  updateConsoleLine();
}

function initFaq(): void {
  document.querySelectorAll<HTMLButtonElement>(".faq-trigger").forEach((btn) => {
    btn.addEventListener("click", () => {
      const item = btn.closest(".faq-item");
      if (!item) return;
      const isOpen = item.classList.contains("open");
      document.querySelectorAll(".faq-item").forEach((other) => other.classList.remove("open"));
      if (!isOpen) item.classList.add("open");
    });
  });
}

async function initAuthHeaderAndReleases(): Promise<void> {
  const supabase = getSupabaseClient();
  if (!supabase) return;

  const { data: userRes } = await supabase.auth.getUser();
  const profileBtnText = document.getElementById("nav-account-label");
  if (profileBtnText && userRes.user) {
    profileBtnText.dataset.i18n = "nav.account";
    profileBtnText.textContent = window.ShednessSiteI18n?.t("nav.account") ?? "Кабинет";
  }

  const listEl = document.getElementById("public-releases-list");
  if (!listEl) return;

  const { data: releases } = await supabase.rpc("get_public_releases");
  if (!Array.isArray(releases) || releases.length === 0) return;

  listEl.replaceChildren();
  (releases as PublicRelease[]).slice(0, 4).forEach((rel) => {
    const card = document.createElement("div");
    card.className = "release-card";

    const top = document.createElement("div");
    top.className = "release-top";

    const title = document.createElement("span");
    title.className = "release-ver";
    const platformLabel =
      rel.platform === "windows" ? "Windows" : rel.platform === "macos" ? "macOS" : rel.platform === "linux" ? "Linux" : rel.platform;
    title.textContent = `v${rel.version} · ${platformLabel}`;

    const badge = document.createElement("span");
    badge.className = "mono";
    badge.style.fontSize = "12px";
    badge.style.color = "var(--text-muted)";
    badge.textContent = `${rel.channel} · ${(rel.file_size / (1024 * 1024)).toFixed(1)} MB`;

    top.append(title, badge);

    const meta = document.createElement("div");
    meta.className = "release-meta";
    meta.textContent = `${rel.file_name} · ${rel.min_os}`;

    const sha = document.createElement("div");
    sha.className = "release-sha";
    sha.textContent = `SHA-256: ${rel.sha256}`;

    card.append(top, meta, sha);
    listEl.appendChild(card);
  });
}

document.addEventListener("DOMContentLoaded", () => {
  initLauncherTabs();
  initFaq();
  void initAuthHeaderAndReleases();
});
