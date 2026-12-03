// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Robert Boettcher
//
// Playable shell: the left tool column, the language of the chrome,
// the sound switch, and the F9 report. Game text stays in Ada.
const STAMP = "v0.31.0 b20261203-1131 3a961d1";
const T0 = performance.now();
const hostLog = [];
const errors = [];
const hostEvents = [];
let eventsDropped = 0;
let uiLang = "en-GB";

function redact(value) {
  return String(value)
    .replace(/Robert\s+Boettcher/gi, "")
    .replace(/RobertBoettcherSF/gi, "owner")
    .replace(/Boettcher/gi, "")
    .replace(/Boetcher/gi, "");
}

function hlog(kind, msg) {
  hostLog.push({
    t: Math.round(performance.now() - T0),
    kind,
    msg: redact(msg).slice(0, 300)
  });
  if (hostLog.length > 2000) {
    hostLog.splice(0, hostLog.length - 2000);
  }
  hostEvents.push({
    t: Math.round(performance.now() - T0),
    kind,
    msg: redact(msg).slice(0, 180)
  });
  if (hostEvents.length > 200) {
    hostEvents.shift();
    eventsDropped += 1;
  }
}

window.addEventListener("error", (event) => {
  errors.push({
    kind: "js",
    file: redact(event.filename || ""),
    line: event.lineno || 0,
    detail: redact(event.message || "")
  });
  hlog("error", event.message || "");
});
window.addEventListener("unhandledrejection", (event) => {
  errors.push({ kind: "promise", file: "", line: 0, detail: redact(event.reason) });
  hlog("error", event.reason);
});
hlog("open", location.href);

const TEXT = {
  "en-GB": {
    sound_on: "Sound: on", sound_off: "Sound: off", debug: "Debug",
    report_title: "Feedback report", expected_help: "What did you expect?",
    download_report: "Download report", copy_json: "Copy JSON", cancel: "Cancel",
    show_tools: "Show tools", hide_tools: "Hide tools",
    copied: "Copied the report.", copy_failed: "Copy failed. The report was downloaded instead.",
    pause: "Pause", menu: "Menu", strategic: "Strategic",
    classic_load: "Load classic data…", classic_forget: "Forget classic data",
    classic_empty: "No classic data is loaded. This page uses our own setting.",
    classic_miss: "Not a recognised classic data zip",
    classic_base: "Classic base data found",
    classic_full: "Classic data found",
    classic_extra: "Classic extra data found"
  },
  de: {
    sound_on: "Ton: an", sound_off: "Ton: aus", debug: "Debug",
    report_title: "Rückmeldung", expected_help: "Was hattest du erwartet?",
    download_report: "Bericht laden", copy_json: "JSON kopieren", cancel: "Abbrechen",
    show_tools: "Werkzeuge", hide_tools: "Werkzeuge zu",
    copied: "Bericht kopiert.", copy_failed: "Kopieren fehlgeschlagen. Der Bericht wurde heruntergeladen.",
    pause: "Pause", menu: "Menü", strategic: "Strategie",
    classic_load: "Klassische Daten laden…", classic_forget: "Klassische Daten vergessen",
    classic_empty: "Keine klassischen Daten geladen. Diese Seite nutzt unsere eigene Kulisse.",
    classic_miss: "Keine bekannten klassischen Daten",
    classic_base: "Klassische Grunddaten gefunden",
    classic_full: "Klassische Daten gefunden",
    classic_extra: "Klassische Zusatzdaten gefunden"
  },
  es: {
    sound_on: "Sonido: sí", sound_off: "Sonido: no", debug: "Depurar",
    report_title: "Informe", expected_help: "¿Qué esperabas?",
    download_report: "Descargar informe", copy_json: "Copiar JSON", cancel: "Cancelar",
    show_tools: "Herramientas", hide_tools: "Ocultar",
    copied: "Informe copiado.", copy_failed: "No se pudo copiar. El informe se descargó.",
    pause: "Pausa", menu: "Menú", strategic: "Estrategia",
    classic_load: "Cargar datos clásicos…", classic_forget: "Olvidar datos clásicos",
    classic_empty: "No hay datos clásicos. Esta página usa nuestro propio escenario.",
    classic_miss: "No es un archivo de datos clásicos conocido",
    classic_base: "Datos clásicos de base encontrados",
    classic_full: "Datos clásicos encontrados",
    classic_extra: "Datos clásicos extra encontrados"
  },
  fr: {
    sound_on: "Son : oui", sound_off: "Son : non", debug: "Debug",
    report_title: "Rapport", expected_help: "Qu'attendiez-vous ?",
    download_report: "Télécharger", copy_json: "Copier JSON", cancel: "Annuler",
    show_tools: "Outils", hide_tools: "Masquer",
    copied: "Rapport copié.", copy_failed: "Copie impossible. Le rapport a été téléchargé.",
    pause: "Pause", menu: "Menu", strategic: "Stratégie",
    classic_load: "Charger des données classiques…", classic_forget: "Oublier les données classiques",
    classic_empty: "Aucune donnée classique. Cette page utilise notre propre décor.",
    classic_miss: "Archive de données classiques non reconnue",
    classic_base: "Données classiques de base trouvées",
    classic_full: "Données classiques trouvées",
    classic_extra: "Données classiques supplémentaires trouvées"
  }
};

function classicLabel(code) {
  const keys = ["classic_miss", "classic_base", "classic_full", "classic_extra"];
  return t(keys[code] || "classic_miss");
}
window.classicLabel = classicLabel;
window.classicEmpty = () => t("classic_empty");

function t(key) {
  const pack = TEXT[uiLang] || TEXT["en-GB"];
  return pack[key] || TEXT["en-GB"][key] || key;
}

function applyLang() {
  document.documentElement.lang = uiLang;
  document.querySelectorAll("[data-i18n]").forEach((node) => {
    const key = node.dataset.i18n;
    if (key === "sound") {
      node.textContent = window.__soundUserOff ? t("sound_off") : t("sound_on");
      return;
    }
    node.textContent = t(key);
  });
  document.querySelectorAll("#flags button").forEach((button) => {
    button.setAttribute("aria-pressed", String(button.dataset.lang === uiLang));
  });
  const classic = document.getElementById("classic-status");
  if (classic) {
    if (classic.dataset.verdict === "") {
      classic.textContent = t("classic_empty");
    } else if (classic.dataset.verdict) {
      classic.textContent = classicLabel(Number(classic.dataset.verdict));
    }
  }
  const tools = document.getElementById("showTools");
  const drawer = document.getElementById("debug-tools");
  if (tools && drawer) {
    tools.textContent = drawer.hidden ? t("show_tools") : t("hide_tools");
  }
}

let soundOn = localStorage.getItem("megacorp-sound") === "on";
window.__soundUserOff = !soundOn;
window.__soundMuted = window.__soundUserOff || document.hidden;

function setSound(on) {
  soundOn = on;
  window.__soundUserOff = !on;
  window.__soundMuted = !on || document.hidden;
  localStorage.setItem("megacorp-sound", on ? "on" : "off");
  const button = document.getElementById("soundBtn");
  if (button) {
    button.setAttribute("aria-pressed", on ? "true" : "false");
  }
  if (window.MegacorpSound && window.MegacorpSound.applyMute) {
    window.MegacorpSound.applyMute();
  }
  hlog("ui", "sound " + (on ? "on" : "off"));
  applyLang();
}

function digestText() {
  const wasm = window.wasmExports;
  if (!wasm || !wasm.megacorp_digest) {
    return "";
  }
  const ptr = wasm.megacorp_digest();
  const mem = new Uint8Array(wasm.memory.buffer, ptr, 16);
  let text = "";
  for (let i = 0; i < mem.length; i += 1) {
    text += String.fromCharCode(mem[i]);
  }
  return text;
}

function actionLog() {
  const wasm = window.wasmExports;
  const rows = [];
  if (!wasm || !wasm.megacorp_act_count) {
    return rows;
  }
  const count = wasm.megacorp_act_count();
  for (let i = 0; i < count; i += 1) {
    rows.push({
      day: wasm.megacorp_act_field(i, 0),
      code: wasm.megacorp_act_field(i, 1),
      a: wasm.megacorp_act_field(i, 2),
      b: wasm.megacorp_act_field(i, 3),
      c: wasm.megacorp_act_field(i, 4)
    });
  }
  return rows;
}

function newsLines() {
  const news = document.getElementById("news");
  if (!news) {
    return [];
  }
  return news.textContent.split("\n").map((line) => line.trim()).filter(Boolean).slice(0, 40);
}

function buildReport(expected, reason) {
  const menu = window.readMenu ? window.readMenu() : null;
  let world = null;
  let office = null;
  try {
    world = window.readWasmWorld ? window.readWasmWorld() : null;
  } catch (err) {
    world = null;
  }
  try {
    office = window.readOffice ? window.readOffice() : null;
  } catch (err) {
    office = null;
  }
  const city = window.__city || null;
  const synd = document.getElementById("classic-status");
  const actions = actionLog();
  const hash = digestText();
  const day = world && Number.isFinite(world.day) ? world.day : 0;
  const seed = menu && Number.isFinite(menu.typed) ? menu.typed : 0;
  const screen = menu ? menu.screen : -1;
  const summary = [
    "BUILD " + STAMP,
    "TEST KEY " + (reason || "manual"),
    "SUMMARY seed=" + seed + " day=" + day + " screen=" + screen
      + " hash=" + hash + " actions=" + actions.length
      + " funds=" + (office ? office.funds : "")
      + " agents=" + (office ? office.count : "")
  ];
  return {
    schema: "poncelet-report",
    schema_version: "v1",
    stamp: STAMP,
    seeds: { map: seed, ai: seed },
    test_key: reason || "manual",
    expected: expected || "",
    action_log: actions,
    state_hash: hash,
    events: hostEvents.slice(-200),
    events_dropped: eventsDropped + (window.wasmExports && window.wasmExports.megacorp_act_dropped
      ? window.wasmExports.megacorp_act_dropped() : 0),
    errors: errors.slice(-50),
    environment: {
      user_agent: redact(navigator.userAgent),
      url: redact(location.href),
      viewport: innerWidth + "x" + innerHeight,
      language: navigator.language,
      ui_language: uiLang,
      reduced_motion: matchMedia("(prefers-reduced-motion: reduce)").matches,
      sound: soundOn,
      storage: (document.getElementById("store") || {}).textContent || "",
      indexeddb: typeof indexedDB !== "undefined",
      abi: window.wasmExports ? 1 : 0,
      page_ms: Math.round(performance.now() - T0)
    },
    custom: {
      summary,
      day,
      screen,
      funds: office ? office.funds : null,
      regions: world && world.regions ? world.regions.length : 0,
      agents: office ? office.count : 0,
      mission: city && city.mission ? {
        mode: city.mission.mode,
        region: city.mission.region,
        text: redact(city.mission.text || "")
      } : null,
      settings: menu ? {
        speed: menu.speed,
        volume: menu.volume,
        effects: menu.effects,
        music: menu.music
      } : null,
      log: newsLines(),
      classic: synd ? {
        verdict: synd.dataset.verdict || "",
        label: redact(synd.textContent || "")
      } : { verdict: "", label: "" },
      host_log: hostLog.slice(-400)
    }
  };
}

function reportName(report) {
  const seed = report.seeds.map;
  const day = report.custom.day;
  const stamp = STAMP.replace(/[^0-9a-zA-Z.+-]+/g, "_");
  return "megacorp-report-" + stamp + "-seed" + seed + "-d" + day + ".json";
}

function downloadReport(expected, reason) {
  const report = buildReport(expected, reason);
  const blob = new Blob([JSON.stringify(report, null, 2)], { type: "application/json" });
  const link = document.createElement("a");
  link.href = URL.createObjectURL(blob);
  link.download = reportName(report);
  document.body.appendChild(link);
  link.click();
  setTimeout(() => {
    URL.revokeObjectURL(link.href);
    link.remove();
  }, 2000);
  hlog("report", "downloaded " + link.download);
  return report;
}

function pauseForReport() {
  const menu = window.readMenu ? window.readMenu() : null;
  if (menu && (menu.screen === 4 || menu.screen === 6) && window.menuSetSpeed) {
    window.menuSetSpeed(0, true);
  }
  hlog("ui", "report opened");
}

function openReport() {
  const dialog = document.getElementById("reportDlg");
  if (!dialog) {
    return;
  }
  pauseForReport();
  if (dialog.showModal) {
    if (!dialog.open) {
      dialog.showModal();
    }
  } else {
    dialog.setAttribute("open", "");
  }
  const box = document.getElementById("expected");
  if (box) {
    box.focus();
  }
}

function closeReport() {
  const dialog = document.getElementById("reportDlg");
  if (!dialog) {
    return;
  }
  if (dialog.close) {
    dialog.close();
  } else {
    dialog.removeAttribute("open");
  }
}

let lastPlay = "map";
function applyShell(screen) {
  if (screen === 4) {
    lastPlay = "map";
  } else if (screen === 6) {
    lastPlay = "city";
  }
  let view = "menu";
  if (screen === 4 || screen === 5 || screen === 7) {
    view = "map";
  } else if (screen === 6) {
    view = "city";
  } else if (screen === 8) {
    view = lastPlay;
  }
  document.body.dataset.view = view;
  document.body.dataset.screen = String(screen);
  hlog("screen", String(screen));
}

window.applyShell = applyShell;
window.megacorpReport = buildReport;
window.hlog = hlog;

function bootShell() {
  const stamp = document.getElementById("stamp");
  if (stamp) {
    stamp.textContent = STAMP;
  }
  const saved = localStorage.getItem("megacorp-lang");
  if (saved && TEXT[saved]) {
    uiLang = saved;
  }
  const flags = document.getElementById("flags");
  if (flags && !flags.dataset.ready) {
    flags.dataset.ready = "yes";
    [
      ["en-GB", "EN"],
      ["de", "DE"],
      ["es", "ES"],
      ["fr", "FR"]
    ].forEach((pair) => {
      const button = document.createElement("button");
      button.type = "button";
      button.dataset.lang = pair[0];
      button.textContent = pair[1];
      button.title = pair[0];
      button.addEventListener("click", () => {
        uiLang = pair[0];
        localStorage.setItem("megacorp-lang", uiLang);
        hlog("ui", "lang " + uiLang);
        applyLang();
      });
      flags.appendChild(button);
    });
  }
  const sound = document.getElementById("soundBtn");
  if (sound && !sound.dataset.bound) {
    sound.dataset.bound = "yes";
    sound.addEventListener("click", () => setSound(!soundOn));
  }
  setSound(soundOn);
  const debug = document.getElementById("debugBtn");
  if (debug && !debug.dataset.bound) {
    debug.dataset.bound = "yes";
    debug.addEventListener("click", openReport);
  }
  document.addEventListener("keydown", (event) => {
    if (event.key === "F9" || event.code === "F9") {
      event.preventDefault();
      openReport();
    }
  });
  const cancel = document.getElementById("reportCancel");
  if (cancel) {
    cancel.addEventListener("click", closeReport);
  }
  const go = document.getElementById("reportGo");
  if (go) {
    go.addEventListener("click", () => {
      const box = document.getElementById("expected");
      downloadReport(box ? box.value.trim() : "", "manual");
      closeReport();
    });
  }
  const copy = document.getElementById("reportCopy");
  if (copy) {
    copy.addEventListener("click", async () => {
      const box = document.getElementById("expected");
      const note = document.getElementById("reportNote");
      const report = buildReport(box ? box.value.trim() : "", "manual");
      const text = JSON.stringify(report, null, 2);
      try {
        await navigator.clipboard.writeText(text);
        if (note) {
          note.textContent = t("copied");
        }
        hlog("report", "copied");
      } catch (err) {
        downloadReport(box ? box.value.trim() : "", "manual");
        if (note) {
          note.textContent = t("copy_failed");
        }
        hlog("report", "copy failed");
      }
    });
  }
  const show = document.getElementById("showTools");
  const drawer = document.getElementById("debug-tools");
  if (show && drawer && !show.dataset.bound) {
    show.dataset.bound = "yes";
    show.addEventListener("click", () => {
      drawer.hidden = !drawer.hidden;
      applyLang();
      hlog("ui", drawer.hidden ? "tools hidden" : "tools shown");
    });
  }
  applyLang();
}

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", bootShell);
} else {
  bootShell();
}
