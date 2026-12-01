# Projekt-Notizen: Workshop- & Performance-Anmeldung

Kontext für künftige Sitzungen. Die Nutzerin bzw. der Nutzer schreibt Deutsch; bitte auf Deutsch antworten und einfache Sprache verwenden, da kein Programmier-Profi.

## Was die App ist
Unverbindliche Anmeldung zu Workshops und Performances, z. B. für einen Projekttag an einer Schule.
- Besucher melden sich ohne persönliche Daten an und ab.
- Doppel-Anmeldungen werden über eine anonyme Geräte-Kennung verhindert (32 Hex-Zeichen in `localStorage`).
- Überbuchung ist erlaubt.
- Belegung = Anmeldungen ÷ Kapazität. Farben: grün < 70 %, gelb 70–99 %, rot ≥ 100 %.
- Das Dashboard aktualisiert sich jede Minute.
- Im Admin-Bereich: Angebote anlegen, bearbeiten und löschen; Anmeldungen einzeln löschen; alles leeren; QR-Code-Aushang drucken.

## Betrieb (live)
- **Website:** GitHub Pages, Branch `main`, Ordner `/ (root)` → https://kkg-usage.github.io/Workshop-Anmeldung/
  - `index.html` (Besucher), `dashboard.html`, `admin.html`
  - Jeder Push auf `main` veröffentlicht neu (ca. 1–2 Min.). Status prüfen mit `gh api repos/KKG-usage/Workshop-Anmeldung/actions/runs`.
- **Backend:** Supabase-Projekt `https://hmpjgsgxbhhrnsirvaov.supabase.co`
  - Der Publishable Key steht in `config.js`; er darf öffentlich sein.
  - Admin-Login per E-Mail und Passwort über Supabase Auth.
  - Admin ist, wer in der Tabelle `public.admins` steht. Die Registrierung neuer Konten ist in Supabase abgeschaltet.
  - Gratis-Tarif: Das Projekt pausiert nach ca. 7 Tagen ohne Nutzung und wird im Dashboard mit „Restore“ reaktiviert.
- In Cloud-Sitzungen sind `*.supabase.co` und `*.github.io` per Netzwerk-Proxy gesperrt. Live-Tests macht die Nutzerin bzw. der Nutzer selbst im Browser.
- GitHub Pages kann aus der Sitzung nicht per API konfiguriert werden; ein Push funktioniert.

## Aufbau
- Statische Seiten ohne Build-Schritt.
- `assets/app.js`: gemeinsame Logik (Supabase-Client `db`, `GERAET`, `rpc()`, `status()`, `esc()`, `toast()`).
- `assets/vendor/`: supabase-js 2.49.4 (UMD) und qrcode-generator 1.4.4, lokal eingebunden, kein CDN.
- `supabase/schema.sql`: Tabellen `angebote`, `anmeldungen`, `admins`, dazu RLS-Policies und Funktionen.
  - Besucher-Funktionen: `angebote_mit_belegung(p_geraet)`, `anmelden(p_angebot, p_geraet)`, `abmelden(...)`.
  - Admin-Funktionen: `zuruecksetzen(p_alles)`, `ist_admin()`.
  - Besucher dürfen `anmeldungen` nicht direkt lesen, nur über die Funktionen.
  - Das Skript ist idempotent.
- Änderungen an `schema.sql` muss die Nutzerin bzw. der Nutzer selbst im Supabase SQL Editor ausführen. In dem Fall immer ein separates, kurzes Migrations-SQL mitliefern.

## Testen ohne Supabase-Zugang
Bewährt hat sich:
1. Lokales Postgres 16 (`/usr/lib/postgresql/16/bin`) mit Stubs für die Rollen `anon` und `authenticated`, das Schema `auth.users` und `auth.uid()` (liest `request.jwt.claim.sub`).
2. Darüber ein kleiner Node-Mock-Server, der `/rest/v1/...` (RPC, select, insert, update, delete) und `/auth/v1/token` nachbildet, mit `set local role`.
3. Darauf Playwright-Tests mit dem echten supabase-js. PostgREST herunterzuladen wurde in der Sitzung blockiert.

## Vorgemerkte Änderungen (nur auf Anweisung umsetzen!)
- **„Performance“ → „Vorstellung“, nur in der Anzeige (Variante 1):**
  - Der DB-Wert bleibt `Performance`.
  - Eine zentrale Label-Funktion in `assets/app.js` einbauen, z. B. `typLabel(t)`, und überall dort verwenden, wo `e.typ` angezeigt wird: `index.html`, `dashboard.html`, `admin.html`.
  - Zusätzlich anpassen: die Option im Admin-Formular (`value="Performance"`, Text „Vorstellung“), den Filter-Button „Performances“, die Titel in `index.html` und `config.js` (`TITEL`) sowie den Druck-Aushang in `admin.html`.
  - Kein SQL nötig.
- Weitere mögliche Ideen, die besprochen, aber nicht beauftragt wurden: weitere Typen (dafür wäre zusätzlich eine SQL-Änderung am CHECK-Constraint nötig), mehrere Veranstaltungstage, CSV-Export.

## Commits
Commit-Autor: `Workshop-Anmeldung <noreply@anthropic.com>`. Kein Modellname in Commits oder Code.
