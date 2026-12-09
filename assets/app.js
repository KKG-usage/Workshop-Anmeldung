// Gemeinsame Hilfsfunktionen für alle Seiten
const CFG = window.APP_CONFIG || {};

function configOk() {
  return CFG.SUPABASE_URL && CFG.SUPABASE_KEY &&
    !CFG.SUPABASE_URL.includes("DEIN-PROJEKT") && !CFG.SUPABASE_KEY.startsWith("DEIN-");
}

const db = configOk()
  ? window.supabase.createClient(CFG.SUPABASE_URL, CFG.SUPABASE_KEY)
  : null;

function setupHinweis(el) {
  el.innerHTML = `<div class="card"><strong>Noch nicht eingerichtet.</strong>
    <p class="muted" style="margin-bottom:0">Bitte in <code>config.js</code> die Supabase-Adresse und den
    Schlüssel eintragen (siehe README).</p></div>`;
}

// Anonyme Geräte-Kennung (verhindert Doppel-Anmeldungen)
const GERAET = (() => {
  const KEY = "anmeldung-geraet";
  try {
    const v = localStorage.getItem(KEY);
    if (v && /^[a-f0-9]{32}$/.test(v)) return v;
  } catch (_) {}
  const b = new Uint8Array(16);
  crypto.getRandomValues(b);
  const id = Array.from(b, x => x.toString(16).padStart(2, "0")).join("");
  try { localStorage.setItem(KEY, id); } catch (_) {}
  return id;
})();

// Fehler aus Supabase in verständliche Meldungen übersetzen
function meldung(err) {
  const m = (err && err.message) || String(err);
  if (/fetch|network|Load failed/i.test(m)) return "Keine Verbindung. Bitte Internet prüfen.";
  if (/JWT|row-level security|permission denied/i.test(m)) return "Keine Berechtigung – bitte neu anmelden.";
  return m;
}

// Ruft eine Datenbankfunktion auf und wirft bei Fehlern
async function rpc(name, args) {
  const { data, error } = await db.rpc(name, args);
  if (error) throw error;
  return data;
}

function esc(s) {
  return String(s ?? "").replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
}

// Farbcodierung: grün < 70 %, gelb 70–99 %, rot ab 100 %; ohne Kapazität neutral
function status(pct) {
  if (pct === null || pct === undefined) return { k: "offen", t: "Ohne Begrenzung" };
  if (pct > 100) return { k: "voll", t: "Überbucht" };
  if (pct >= 100) return { k: "voll", t: "Voll" };
  if (pct >= 70) return { k: "knapp", t: "Fast voll" };
  return { k: "frei", t: "Plätze frei" };
}

function zeit(e) {
  return e.ende ? `${e.start}–${e.ende} Uhr` : `${e.start} Uhr`;
}

// "2026-12-12" -> "Sa, 12.12.2026" (bzw. "Heute"/"Morgen", wenn kurz = true)
function datumText(iso, kurz) {
  if (!iso) return "";
  const [y, m, d] = iso.split("-").map(Number);
  const dt = new Date(y, m - 1, d);
  if (kurz) {
    const heute = new Date(); heute.setHours(0, 0, 0, 0);
    const diff = Math.round((dt - heute) / 86400000);
    if (diff === 0) return "Heute";
    if (diff === 1) return "Morgen";
  }
  return dt.toLocaleDateString("de-DE", { weekday: "short", day: "2-digit", month: "2-digit", year: "numeric" });
}

// Heutiges Datum als "YYYY-MM-DD" (für Formularfelder)
function heuteISO() {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
}

// "3 / 20 angemeldet" bzw. "3 angemeldet" ohne Begrenzung
function belegungText(e) {
  return e.kapazitaet ? `${e.angemeldet} / ${e.kapazitaet} angemeldet` : `${e.angemeldet} angemeldet`;
}

// Titel aus config.js, {jahr} = aktuelles Jahr
function titel() {
  return (CFG.TITEL || "Anmeldung").replace(/\{jahr\}/g, new Date().getFullYear());
}

// Angezeigte Bezeichnung einer Angebotsart (intern "Workshop" / "Performance")
function typLabel(typ, mehrzahl) {
  const t = (CFG.TYPEN || {})[typ];
  if (!t) return typ;
  return mehrzahl ? t.mehrzahl : t.einzahl;
}

// Ruft fn regelmäßig auf (Standard: jede Minute), aber nur, solange die Seite sichtbar ist.
// Kommt die Seite wieder nach vorne (z. B. Handy entsperrt), wird sofort neu geladen.
function regelmaessig(fn, ms = 60000) {
  let zuletzt = Date.now();
  const lauf = () => { zuletzt = Date.now(); fn(); };
  setInterval(() => { if (!document.hidden) lauf(); }, ms);
  document.addEventListener("visibilitychange", () => {
    if (!document.hidden && Date.now() - zuletzt > 10000) lauf();
  });
}

let toastTimer;
function toast(msg) {
  let el = document.querySelector(".toast");
  if (!el) {
    el = document.createElement("div");
    el.className = "toast";
    el.setAttribute("role", "status");
    document.body.appendChild(el);
  }
  el.textContent = msg;
  el.classList.add("show");
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => el.classList.remove("show"), Math.max(2600, msg.length * 60));
}

document.addEventListener("DOMContentLoaded", () => {
  document.querySelectorAll("[data-titel]").forEach(el => el.textContent = titel());
  document.querySelectorAll("[data-typ-mehrzahl]").forEach(el => el.textContent = typLabel(el.dataset.typMehrzahl, true));
  document.querySelectorAll("[data-typ-einzahl]").forEach(el => el.textContent = typLabel(el.dataset.typEinzahl));
  if (document.querySelector("[data-titel]")) document.title = titel();
});
