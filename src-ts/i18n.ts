// Shedness Site — Lightweight RU / EN Internationalization
export type SiteLang = "ru" | "en";

const STORAGE_KEY = "shedness_site_lang";

const DICT: Record<SiteLang, Record<string, string>> = {
  ru: {
    "page.title.home": "Shedness — Нативный лаунчер Minecraft",
    "page.title.profile": "Shedness — Личный кабинет",
    "page.title.terms": "Shedness — Пользовательское соглашение",
    "page.title.privacy": "Shedness — Политика конфиденциальности",
    "nav.launcher": "Лаунчер",
    "nav.features": "Возможности",
    "nav.releases": "Релизы",
    "nav.faq": "Вопросы",
    "nav.login": "Войти",
    "nav.account": "Кабинет",
    "nav.download": "Скачать",
    "nav.admin": "Админ-панель",
    "nav.home": "На главную",

    "hero.title": "Нативный лаунчер Minecraft для модов и сборок",
    "hero.sub": "Запуск Vanilla, Fabric, Quilt, NeoForge и Forge без лишнего веса. Встроенные каталоги Modrinth и CurseForge, обмен сборками с друзьями и 3D скин-студия в одном окне.",
    "hero.ctaDownload": "Скачать лаунчер",
    "hero.ctaRedeem": "Активировать ключ",

    "ember.tabPlay": "Играть",
    "ember.tabVersions": "Версии",
    "ember.tabMods": "Моды",
    "ember.tabSkins": "Скины",
    "ember.tabSettings": "Настройки",
    "ember.playBtn": "Играть",
    "preview.lgDesc": "Оптическое преломление iOS 26 Liquid Glass прямо в превью",
    "ember.whatsNew": "Что нового",
    "ember.wn1": "Зимний визуал, гирлянда и желейная физика интерфейса",
    "ember.wn2": "iOS 26 Liquid Glass и облачные аватарки друзей",
    "ember.wn3": "Каталог CurseForge Core API и загрузчик Quilt",
    "ember.ready": "Готово к запуску · Java 21 определена",
    "ember.accountsNote": "Microsoft OAuth · Offline · DPAPI",
    "ember.verLatest": "Актуальная",
    "ember.verRelease": "Релиз",
    "ember.verArchive": "Архив",
    "ember.ver1Desc": "Vanilla, Fabric, Quilt, NeoForge и Forge",
    "ember.ver2Desc": "Стабильные сборки Modrinth и CurseForge",
    "ember.ver3Desc": "Полный каталог релизов и снапшотов с изолированными инстанциями",
    "ember.mod1Meta": "Modrinth · Оптимизация",
    "ember.mod1Desc": "Переписанный рендер мира с высоким и ровным FPS",
    "ember.mod2Meta": "Modrinth · Шейдеры",
    "ember.mod2Desc": "Запуск современных шейдерпаков на Fabric, Quilt и NeoForge",
    "ember.mod3Meta": "Прямой каталог",
    "ember.mod3Desc": "Поиск модов, ресурспаков, шейдеров и .mrpack прямо из лаунчера",
    "ember.skinsTitle": "Скин-студия 64×64 и 3D-превью",
    "ember.skinsDesc": "Встроенный пиксельный редактор текстур, выбор модели Classic (4px) и Slim (3px), вращаемое WebGL 3D-превью и управление плащами.",
    "ember.settingsTitle": "Java, память и Discord RPC",
    "ember.settingsDesc": "Автопоиск Java через PATH и JAVA_HOME, раздельные настройки RAM и JVM-аргументов для каждой сборки, снапшоты миров и статус игры в Discord.",

    "feat.kicker": "Возможности",
    "feat.title": "Инструменты для сборок без лишнего шума",
    "feat.desc": "Нативный C++20 клиент под Windows: быстрый старт, изолированные профили и проверка каждого скачанного файла.",
    "feat.c1Title": "Modrinth и CurseForge в одном окне",
    "feat.c1Desc": "Установка модов, шейдеров, ресурспаков и сборок с автоматическим подбором зависимостей под Vanilla, Fabric, Quilt, NeoForge или Forge.",
    "feat.c2Title": "Друзья, чат и передача сборок",
    "feat.c2Desc": "Отправка своей сборки в формате .mrpack и приглашений на сервер прямо в личный чат лаунчера с облачными аватарками и установкой в один клик.",
    "feat.c3Title": "3D скин-студия",
    "feat.c3Desc": "Редактор 64×64, превью модели Classic/Slim и загрузка плащей",
    "feat.c4Title": "Стиль Ember и гибкое оформление",
    "feat.c4Desc": "Liquid Glass, желейная физика, свой CSS, экспорт .shedtheme и настройка блоков",
    "feat.c5Title": "Проверка SHA-256 и Signed URL",
    "feat.c5Desc": "Выдача установщика по временной ссылке на 60 секунд с эталонным хешем",
    "feat.c6Title": "Изоляция инстанций и Java",
    "feat.c6Desc": "Раздельные моды, конфиги, RAM, JVM-аргументы и резервные копии миров",

    "rel.kicker": "Релизы",
    "rel.title": "Актуальные сборки и SHA-256",
    "rel.desc": "Файлы выдаются в личном кабинете по активной лицензии через временную подписанную ссылку (60 секунд).",
    "rel.winDesc": "Официальный установщик Shedness Launcher с автоматической проверкой целостности.",
    "rel.licTitle": "Доступ по лицензии",
    "rel.licDesc": "Войдите и активируйте ключ для загрузки",
    "rel.licBtn": "Перейти к загрузке",

    "faq.kicker": "Вопросы",
    "faq.title": "Частые вопросы",
    "faq.q1": "Как скачать Shedness Launcher",
    "faq.a1": "Зарегистрируйтесь в личном кабинете, активируйте лицензионный ключ формата SHEDNESS-..., после чего в разделе загрузки станет доступна временная подписанная ссылка (TTL 60 сек) и эталонный SHA-256 хеш файла.",
    "faq.q2": "Какие загрузчики и версии Minecraft поддерживаются",
    "faq.a2": "Поддерживаются Vanilla, Fabric, Quilt, NeoForge и Forge от 1.7.10 до актуальных релизов и снапшотов, а также прямой поиск и установка модов, ресурспаков, шейдеров и сборок из Modrinth и CurseForge.",
    "faq.q3": "Как проверить целостность скачанного установщика",
    "faq.a3": "Рядом с кнопкой загрузки отображается эталонный SHA-256 хеш из базы данных. Его можно сверить локально командой Get-FileHash ShednessLauncherSetup.exe в PowerShell.",

    "footer.account": "Личный кабинет",
    "footer.terms": "Соглашение",
    "footer.privacy": "Конфиденциальность",

    "prof.authTitle": "Вход в Shedness",
    "prof.authSub": "Минимальный профиль: только ник и лицензия.",
    "prof.tabLogin": "Вход",
    "prof.tabRegister": "Регистрация",
    "prof.nick": "Никнейм",
    "prof.password": "Пароль",
    "prof.submitLogin": "Войти",
    "prof.forgot": "Забыли пароль?",
    "prof.logout": "Выйти",
    "prof.licStatus": "Статус лицензии",
    "prof.hwidBind": "Привязка HWID",
    "prof.hwidHint": "Привязывается при запуске",
    "prof.dlGuard": "Защита выдачи",
    "prof.redeemTitle": "Активация лицензионного ключа",
    "prof.redeemBtn": "Применить ключ",
    "prof.profileTitle": "Профиль",
    "prof.saveNick": "Сохранить ник",
    "prof.dlTitle": "Скачать Shedness Launcher",
    "prof.dlSub": "Временная подписанная ссылка выдаётся на 60 секунд.",
    "prof.dlLocked": "Для скачивания лаунчера необходима активная лицензия. Активируйте ключ выше.",
    "prof.version": "Версия",
    "prof.copySha": "Копировать SHA-256",
    "prof.dlBtn": "Скачать Shedness Launcher",
    "prof.consoleReady": "[Shedness] Профиль {loader} 1.21.11 готов к запуску",

    "terms.kicker": "Документы",
    "terms.title": "Пользовательское соглашение",
    "terms.sub": "Правила использования Shedness Launcher и лицензионных ключей.",
    "terms.r1t": "Персональная лицензия",
    "terms.r1d": "Лицензионный ключ Shedness Launcher выдаётся для персонального использования на одном устройстве с привязкой к HWID.",
    "terms.r2t": "Ограничения",
    "terms.r2d": "Передача или перепродажа ключей, попытки обхода защиты, спам в чате и автоматизированный скрейпинг инфраструктуры запрещены.",
    "terms.r3t": "Модерация",
    "terms.r3d": "При нарушении правил доступ к сетевым функциям и выдаче сборок может быть ограничен администрацией.",

    "privacy.kicker": "Документы",
    "privacy.title": "Политика конфиденциальности",
    "privacy.sub": "Какие данные хранит Shedness Launcher и зачем они нужны.",
    "privacy.r1t": "Минимальный профиль",
    "privacy.r1d": "Мы храним только необходимое: email для входа, выбранный никнейм, статус лицензии, аватарку и привязку HWID.",
    "privacy.r2t": "Безопасность и аудит",
    "privacy.r2d": "Технические события аудита безопасности используются исключительно для защиты аккаунта, проверки выдачи сборок и предотвращения злоупотреблений.",
    "privacy.r3t": "Сторонние аккаунты",
    "privacy.r3d": "Токены Microsoft OAuth хранятся локально в защищённом хранилище Windows DPAPI и никогда не передаются на наши серверы.",
  },
  en: {
    "page.title.home": "Shedness — Native Minecraft Launcher",
    "page.title.profile": "Shedness — Account",
    "page.title.terms": "Shedness — Terms of Service",
    "page.title.privacy": "Shedness — Privacy Policy",
    "nav.launcher": "Launcher",
    "nav.features": "Features",
    "nav.releases": "Releases",
    "nav.faq": "FAQ",
    "nav.login": "Sign in",
    "nav.account": "Account",
    "nav.download": "Download",
    "nav.admin": "Admin",
    "nav.home": "Home",

    "hero.title": "Native Minecraft launcher for mods and modpacks",
    "hero.sub": "Run Vanilla, Fabric, Quilt, NeoForge, and Forge without bloat. Built-in Modrinth and CurseForge catalogs, direct modpack sharing with friends, and a 3D skin studio in one window.",
    "hero.ctaDownload": "Download launcher",
    "hero.ctaRedeem": "Activate key",

    "ember.tabPlay": "Play",
    "ember.tabVersions": "Versions",
    "ember.tabMods": "Mods",
    "ember.tabSkins": "Skins",
    "ember.tabSettings": "Settings",
    "ember.playBtn": "Play",
    "preview.lgDesc": "Live iOS 26 Liquid Glass optical refraction inside the preview",
    "ember.whatsNew": "What's New",
    "ember.wn1": "Winter visual mode, garland, and jelly UI physics",
    "ember.wn2": "iOS 26 Liquid Glass and global cloud friend avatars",
    "ember.wn3": "CurseForge Core API catalog and Quilt loader support",
    "ember.ready": "Ready to launch · Java 21 detected",
    "ember.accountsNote": "Microsoft OAuth · Offline · DPAPI",
    "ember.verLatest": "Latest",
    "ember.verRelease": "Release",
    "ember.verArchive": "Archive",
    "ember.ver1Desc": "Vanilla, Fabric, Quilt, NeoForge, and Forge",
    "ember.ver2Desc": "Stable Modrinth and CurseForge modpacks",
    "ember.ver3Desc": "Full catalog of releases and snapshots with isolated instances",
    "ember.mod1Meta": "Modrinth · Optimization",
    "ember.mod1Desc": "Rewritten world renderer for high, steady FPS",
    "ember.mod2Meta": "Modrinth · Shaders",
    "ember.mod2Desc": "Modern shaderpack support on Fabric, Quilt, and NeoForge",
    "ember.mod3Meta": "Direct catalog",
    "ember.mod3Desc": "Search mods, resource packs, shaders, and .mrpack files right inside the launcher",
    "ember.skinsTitle": "64×64 Skin Studio and 3D preview",
    "ember.skinsDesc": "Built-in pixel texture editor, Classic (4px) and Slim (3px) models, interactive WebGL 3D viewer, and cape management.",
    "ember.settingsTitle": "Java, memory, and Discord RPC",
    "ember.settingsDesc": "Automatic Java detection via PATH and JAVA_HOME, per-instance RAM and JVM arguments, world snapshots, and Discord Rich Presence.",

    "feat.kicker": "Features",
    "feat.title": "Tools for modpacks without the clutter",
    "feat.desc": "Native C++20 Windows client: fast startup, isolated profiles, and cryptographic verification for every downloaded file.",
    "feat.c1Title": "Modrinth and CurseForge in one window",
    "feat.c1Desc": "Install mods, shaders, resource packs, and modpacks with automatic dependency resolution for Vanilla, Fabric, Quilt, NeoForge, or Forge.",
    "feat.c2Title": "Friends, chat, and modpack sharing",
    "feat.c2Desc": "Send .mrpack builds and server invites straight into launcher direct chat with cloud avatars and one-click installation.",
    "feat.c3Title": "3D skin studio",
    "feat.c3Desc": "64×64 pixel editor, Classic/Slim 3D preview, and cape uploads",
    "feat.c4Title": "Ember mode and customization",
    "feat.c4Desc": "Liquid Glass, jelly physics, custom CSS, .shedtheme export, and block layout",
    "feat.c5Title": "SHA-256 and Signed URL delivery",
    "feat.c5Desc": "Installer delivered via 60-second signed link paired with a verified hash",
    "feat.c6Title": "Instance and Java isolation",
    "feat.c6Desc": "Separate mods, configs, RAM, JVM flags, and world snapshots per build",

    "rel.kicker": "Releases",
    "rel.title": "Latest builds and SHA-256",
    "rel.desc": "Installers are issued in your account with an active license through a 60-second signed link.",
    "rel.winDesc": "Official Shedness Launcher installer with automatic integrity verification.",
    "rel.licTitle": "License access",
    "rel.licDesc": "Sign in and activate your key to download",
    "rel.licBtn": "Go to downloads",

    "faq.kicker": "FAQ",
    "faq.title": "Frequently asked questions",
    "faq.q1": "How do I download Shedness Launcher",
    "faq.a1": "Create an account, activate a SHEDNESS-... license key, and a 60-second signed download link with its reference SHA-256 hash will appear in your account.",
    "faq.q2": "Which loaders and Minecraft versions are supported",
    "faq.a2": "Vanilla, Fabric, Quilt, NeoForge, and Forge from 1.7.10 to the latest releases and snapshots, plus direct search and installation from Modrinth and CurseForge.",
    "faq.q3": "How can I verify the downloaded installer",
    "faq.a3": "The reference SHA-256 hash from the database is shown next to the download button. You can compare it locally with Get-FileHash ShednessLauncherSetup.exe in PowerShell.",

    "footer.account": "Account",
    "footer.terms": "Terms",
    "footer.privacy": "Privacy",

    "prof.authTitle": "Sign in to Shedness",
    "prof.authSub": "Minimal profile: nickname and license only.",
    "prof.tabLogin": "Sign in",
    "prof.tabRegister": "Register",
    "prof.nick": "Nickname",
    "prof.password": "Password",
    "prof.submitLogin": "Sign in",
    "prof.forgot": "Forgot password?",
    "prof.logout": "Sign out",
    "prof.licStatus": "License status",
    "prof.hwidBind": "HWID binding",
    "prof.hwidHint": "Bound automatically on launch",
    "prof.dlGuard": "Download protection",
    "prof.redeemTitle": "Activate license key",
    "prof.redeemBtn": "Apply key",
    "prof.profileTitle": "Profile",
    "prof.saveNick": "Save nickname",
    "prof.dlTitle": "Download Shedness Launcher",
    "prof.dlSub": "Temporary signed download link expires in 60 seconds.",
    "prof.dlLocked": "An active license is required to download the launcher. Activate a key above.",
    "prof.version": "Version",
    "prof.copySha": "Copy SHA-256",
    "prof.dlBtn": "Download Shedness Launcher",
    "prof.consoleReady": "[Shedness] Profile {loader} 1.21.11 ready to launch",

    "terms.kicker": "Legal",
    "terms.title": "Terms of Service",
    "terms.sub": "Rules for using Shedness Launcher and license keys.",
    "terms.r1t": "Personal license",
    "terms.r1d": "A Shedness Launcher license key is issued for personal use on a single device bound via HWID.",
    "terms.r2t": "Restrictions",
    "terms.r2d": "Sharing or reselling keys, attempting to bypass protection, chat spam, and automated scraping of infrastructure are prohibited.",
    "terms.r3t": "Enforcement",
    "terms.r3d": "Violating these terms may result in suspension of online features and release downloads.",

    "privacy.kicker": "Legal",
    "privacy.title": "Privacy Policy",
    "privacy.sub": "What data Shedness Launcher stores and why.",
    "privacy.r1t": "Minimal profile",
    "privacy.r1d": "We store only the essentials: sign-in email, chosen nickname, license status, avatar, and HWID binding.",
    "privacy.r2t": "Security and audit",
    "privacy.r2d": "Technical security audit events are used solely to protect accounts, verify build delivery, and prevent abuse.",
    "privacy.r3t": "Third-party accounts",
    "privacy.r3d": "Microsoft OAuth tokens are stored locally using Windows DPAPI encryption and are never sent to our servers.",
  },
};

function detectInitialLang(): SiteLang {
  try {
    const saved = localStorage.getItem(STORAGE_KEY);
    if (saved === "ru" || saved === "en") return saved;
  } catch {
    // ignore storage errors
  }
  const navLang = (navigator.language || "ru").toLowerCase();
  return navLang.startsWith("ru") || navLang.startsWith("uk") || navLang.startsWith("be") ? "ru" : "en";
}

let currentLang: SiteLang = detectInitialLang();

function t(key: string, vars?: Record<string, string>): string {
  let val = DICT[currentLang][key] ?? DICT.ru[key] ?? key;
  if (vars) {
    Object.entries(vars).forEach(([k, v]) => {
      val = val.replaceAll(`{${k}}`, v);
    });
  }
  return val;
}

function apply(): void {
  document.documentElement.lang = currentLang;
  const pageTitleKey = document.body?.dataset?.i18nTitle;
  if (pageTitleKey) {
    document.title = t(pageTitleKey);
  }
  document.querySelectorAll<HTMLElement>("[data-i18n]").forEach((el) => {
    const key = el.dataset.i18n;
    if (key) el.textContent = t(key);
  });
  document.querySelectorAll<HTMLInputElement>("[data-i18n-placeholder]").forEach((el) => {
    const key = el.dataset.i18nPlaceholder;
    if (key) el.placeholder = t(key);
  });
  document.querySelectorAll<HTMLButtonElement>("[data-lang-choice]").forEach((btn) => {
    btn.classList.toggle("active", btn.dataset.langChoice === currentLang);
  });
}

function setLang(lang: SiteLang): void {
  if (lang !== "ru" && lang !== "en") return;
  currentLang = lang;
  try {
    localStorage.setItem(STORAGE_KEY, lang);
  } catch {
    // ignore
  }
  apply();
  window.dispatchEvent(new CustomEvent("shedness:lang-change", { detail: { lang } }));
}

declare global {
  interface Window {
    ShednessSiteI18n?: {
      getLang: () => SiteLang;
      setLang: (lang: SiteLang) => void;
      t: (key: string, vars?: Record<string, string>) => string;
      apply: () => void;
    };
  }
}

window.ShednessSiteI18n = {
  getLang: () => currentLang,
  setLang,
  t,
  apply,
};

document.addEventListener("DOMContentLoaded", () => {
  apply();
  document.querySelectorAll<HTMLButtonElement>("[data-lang-choice]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const target = btn.dataset.langChoice;
      if (target === "ru" || target === "en") {
        setLang(target);
      }
    });
  });
});
