# Projekt-Notizen: Workshop- & Performance-Anmeldung

Kontext für künftige Sitzungen. Die Nutzerin bzw. der Nutzer schreibt Deutsch; bitte auf Deutsch antworten und einfache Sprache verwenden, da kein Programmier-Profi.

## Was die App ist
Unverbindliche Anmeldung zu Workshops und Performances, z. B. für einen Projekttag an einer Schule.
- Besucher melden sich ohne persönliche Daten an und ab.
- Doppel-Anmeldungen werden über eine anonyme Geräte-Kennung verhindert (32 Hex-Zeichen in `localStorage`).
- Überbuchung ist erlaubt.
- Belegung = Anmeldungen ÷ Kapazität. Farben: grün < 70 %, gelb 70–99 %, rot ≥ 100 %.
- Kapazität ist optional (NULL = ohne Begrenzung, neutral/grau, `belegung` = NULL).
- Angebote haben ein Datum. Ein Angebot ist „vorbei“ ab Datum + Endzeit (ohne Endzeit: Datum + Beginn), gerechnet in Europe/Berlin (`ist_vorbei()`).
  - Vorbei-Angebote sind auf Besucherseite und Dashboard ausgeblendet, `anmelden()` lehnt sie ab.
  - Im Admin-Bereich bleiben sie grau mit dem Vermerk „vorbei“ sichtbar (`p_alle = true`).
  - Laufende Angebote (Beginn erreicht, noch nicht vorbei) tragen das Kennzeichen „läuft“.
- Alle Seiten aktualisieren sich jede Minute, aber nur, solange sie sichtbar sind (`regelmaessig()` in app.js). Wird die Seite wieder sichtbar, lädt sie sofort neu. Das spart Last bei vielen Nutzern (erwartet: über 500 am Festtag).
- Dashboard-Seitenwechsel (umgesetzt): Passen nicht alle Angebote auf den Bildschirm, werden sie nach gemessener Zeilenhöhe auf Seiten verteilt, die alle 10 s wechseln (`dashboard.html?sekunden=N`, mind. 3). Mit Seitenanzeige „Seite x / y“ und Fortschrittsbalken. Nach dem minütlichen Neuladen und bei Größenänderung wird neu aufgeteilt; es geht auf der aktuellen Seite weiter.
- Im Admin-Bereich: Angebote anlegen, bearbeiten und löschen; Anmeldungen einzeln löschen; alles leeren; QR-Code-Aushang drucken.

## Betrieb (live)
- **Website:** GitHub Pages, Branch `main`, Ordner `/ (root)` → https://kkg-usage.github.io/Workshop-Anmeldung/
  - `index.html` (Besucher), `dashboard.html`, `admin.html`
  - Jeder Push auf `main` veröffentlicht neu (ca. 1–2 Min.). Status prüfen mit `gh api repos/KKG-usage/Workshop-Anmeldung/actions/runs`.
- **Backend:** Supabase-Projekt `https://hmpjgsgxbhhrnsirvaov.supabase.co`
  - Der Publishable Key steht in `config.js`; er darf öffentlich sein.
  - Admin-Login per E-Mail und Passwort über Supabase Auth.
  - Admin ist, wer in der Tabelle `public.admins` steht. Die Registrierung neuer Konten ist in Supabase abgeschaltet.
  - Gratis-Tarif: Das Projekt pausiert nach ca. 7 Tagen ohne Nutzung und wird im Dashboard mit „Restore“ reaktiviert. Die Daten bleiben erhalten. Die Wiederherstellung im Dashboard ist nur ca. 90 Tage lang möglich; danach muss ein neues Projekt mit `schema.sql` angelegt und `config.js` angepasst werden. Die Checkliste steht in der README unter „Vor dem Festtag“.
- In Cloud-Sitzungen sind `*.supabase.co` und `*.github.io` per Netzwerk-Proxy gesperrt. Live-Tests macht die Nutzerin bzw. der Nutzer selbst im Browser.
- GitHub Pages kann aus der Sitzung nicht per API konfiguriert werden; ein Push funktioniert.

## Aufbau
- Statische Seiten ohne Build-Schritt.
- **Cache:** GitHub Pages lässt Dateien ca. 10 Min. zwischenspeichern. `style.css`, `config.js` und `app.js` werden deshalb mit `?v=N` eingebunden, derzeit `v=6`. Bei JEDER Änderung an diesen Dateien `N` in allen drei HTML-Dateien erhöhen, z. B. mit `sed -i 's/?v=6/?v=7/g' index.html dashboard.html admin.html`. Sonst sehen Nutzer kurzzeitig Fehler wie „typLabel is not defined“, weil neues HTML auf alte JS-Dateien trifft.
- `assets/app.js`: gemeinsame Logik (Supabase-Client `db`, `GERAET`, `rpc()`, `status()`, `esc()`, `toast()`, `titel()`, `typLabel()`, `regelmaessig()`).
- `config.js`:
  - `TITEL` lautet aktuell „Karlsfest {jahr}“; `{jahr}` = aktuelles Jahr.
  - `TYPEN` legt die angezeigten Bezeichnungen fest. Intern bleibt in der DB `Workshop`/`Performance`. Angezeigt wird derzeit „Mitmachangebot(e)“ bzw. „Präsentation(en)“. Die Nutzerin bzw. der Nutzer will den Begriff „Mitmachangebot“ evtl. später noch ändern; dann nur `config.js` anpassen.
  - In HTML werden die Bezeichnungen über `data-typ-einzahl`/`data-typ-mehrzahl` und `data-titel` gesetzt, im JS über `typLabel(e.typ)`.
- `assets/vendor/`: supabase-js 2.49.4 (UMD) und qrcode-generator 1.4.4, lokal eingebunden, kein CDN.
- `supabase/schema.sql`: Tabellen `angebote`, `anmeldungen`, `admins`, dazu RLS-Policies und Funktionen.
  - Besucher-Funktionen: `angebote_mit_belegung(p_geraet, p_alle default false)`, `anmelden(p_angebot, p_geraet)`, `abmelden(...)`, `ist_vorbei(datum, start, ende)`.
  - Admin-Funktionen: `zuruecksetzen(p_alles)`, `ist_admin()`.
  - Schutz: Tabelle `einstellungen` (Höchstzahl, Admins dürfen ändern), Tabelle `klicks` + `bremse()` (intern, kein direkter Zugriff).
  - Besucher dürfen `anmeldungen` nicht direkt lesen, nur über die Funktionen.
  - Das Skript ist idempotent.
- Änderungen an `schema.sql` muss die Nutzerin bzw. der Nutzer selbst im Supabase SQL Editor ausführen. In dem Fall immer ein separates, kurzes Migrations-SQL mitliefern: `supabase/update-N-....sql`, idempotent, und in der README-Tabelle eintragen. `schema.sql` enthält immer den Gesamtstand.
- Reihenfolge bei DB-Änderungen: Das Update-SQL so schreiben, dass die alte Webseite damit weiterläuft. Die neue Webseite erst auf einem Branch pushen und erst nach der Bestätigung „SQL ausgeführt“ nach `main` mergen.
- Stand der Updates: `update-1-datum-kapazitaet.sql` wurde in Supabase ausgeführt (bestätigt am 2026-12-09) und ist nach `main` gemergt.
- `update-2-missbrauchsschutz.sql` (Höchstzahl pro Gerät, Bremse, Geräte-Übersicht im Admin): in Supabase ausgeführt (bestätigt am 2026-12-09) und nach `main` gemergt.

## Testen ohne Supabase-Zugang
Bewährt hat sich:
1. Lokales Postgres 16 (`/usr/lib/postgresql/16/bin`) mit Stubs für die Rollen `anon` und `authenticated`, das Schema `auth.users` und `auth.uid()` (liest `request.jwt.claim.sub`).
2. Darüber ein kleiner Node-Mock-Server, der `/rest/v1/...` (RPC, select, insert, update, delete) und `/auth/v1/token` nachbildet, mit `set local role`.
3. Darauf Playwright-Tests mit dem echten supabase-js. PostgREST herunterzuladen wurde in der Sitzung blockiert.

## Vorgemerkte Änderungen (nur auf Anweisung umsetzen!)
- **Missbrauchsschutz:** (1) Höchstzahl, (2) Bremse und (5) Geräte-Übersicht sind umgesetzt (update-2). Noch offen: (3) Zugangscode im QR-Link; ein Captcha (Turnstile) nur bei echtem Missbrauch.
  - Umsetzung: Tabelle `einstellungen` (eine Zeile, `max_pro_geraet`, NULL = unbegrenzt, Start 5), Tabelle `klicks` + Funktion `bremse()` (10 Aktionen pro Gerät und Minute). Gezählt werden nur Anmeldungen zu Angeboten, die nicht vorbei sind.
- **Überschneidungen verhindern** (angefragt, Entscheidung offen): Anmeldung ablehnen, wenn sich die Zeit mit einer bestehenden Anmeldung desselben Geräts überschneidet. Offene Fragen: Wie werden Angebote ohne Endzeit behandelt? Gilt das für beide Typen? Soll es im Admin-Bereich ein- und ausschaltbar sein?
- **DSGVO:** Angeboten wurden eine Seite mit Datenschutzhinweisen und eine Beschreibung für den Datenschutzbeauftragten. Offene Punkte: AVV mit Supabase; GitHub Pages ist der schwächste Punkt (Alternative: Schulserver oder EU-Hoster).
  - **Datenschutzseite** (Entwurf besprochen am 2026-12-13, für später vorgemerkt): neue Seite `datenschutz.html` im hellen Design, Link „Datenschutz“ unten auf der Anmeldeseite (optional auf dem QR-Aushang). Kein DB-Update nötig.
    - Abschnitte: 1. Verantwortlicher (Schule, Schulleitung, Kontakt Datenschutzbeauftragte/r); 2. gespeicherte Daten (keine Namen/E-Mails; zufällige Geräte-Kennung im Browser; Anmeldungen mit Zeitpunkt; Klick-Protokoll, nach 10 Min gelöscht); 3. Zweck (Planung, Doppel-Anmeldungen und Missbrauch verhindern); 4. Dienstleister (Supabase mit Serverstandort, GitHub Pages; beide verarbeiten technisch bedingt IP-Adressen); 5. Speicherdauer (Löschung bis X nach dem Fest); 6. kein Tracking, Kennung technisch notwendig; 7. Rechte (selbst abmelden, Browserdaten löschen, keine Zuordnung zu Personen möglich, Beschwerderecht bei Aufsichtsbehörde); 8. Admins (E-Mail und Passwort bei Supabase).
    - Noch benötigt: Name und Adresse der Schule, Kontakt Datenschutzbeauftragte/r, Löschfrist. (Bundesland: NRW; Supabase-Serverstandort: Stockholm, Schweden, eu-north-1, also EU – bestätigt am 2026-12-15.)
    - Hinweis an die Nutzerin bzw. den Nutzer: Text von Schulleitung oder Datenschutzbeauftragten absegnen lassen (Rechtsgrundlage je nach Bundesland).
  - **Supabase-Serverregion:** Stockholm (eu-north-1, EU), im Steckbrief eingetragen am 2026-12-15.
  - **Steckbrief für die Datenschutzbeauftragte bzw. den Datenschutzbeauftragten** (erstellt am 2026-12-13, Claude Doc): https://claude.ai/artifact/6wzbBqDdXewEGgK27GwWBM. Die Schule liegt im Regierungsbezirk Köln (NRW); maßgeblich sind SchulG NRW §§ 120–122, VO-DV I/II und die DSGVO. Verantwortlich ist die Schulleitung; den zuständigen schulischen DSB benennt die Bezirksregierung über das Schulamt. Die Seiten von bezreg-koeln.nrw.de und schulministerium.nrw sind aus der Cloud-Sitzung gesperrt. Ergänzt am 2026-12-13: DSG NRW (Fassung ab 01.04.2026; Schulen in inneren Schulangelegenheiten = öffentliche Stellen; nur ergänzend zum SchulG). Schule in Aachen: Datenschutz für Schulen über StädteRegion Aachen (datenschutz-schulen@staedteregion-aachen.de); Schulträger Stadt Aachen (datenschutz@mail.aachen.de) evtl. für Hosting statt GitHub Pages fragen. Eigene Aachener Vorgaben zu Online-Diensten wurden nicht gefunden. Offener Punkt (2026-12-13): Das Supabase-Projekt läuft über ein privates Konto. Empfohlen: Supabase-Organisation der Schule mit dienstlicher E-Mail anlegen, Projekt per „Transfer project“ übertragen (URL/Key bleiben gleich), danach das DPA für diese Organisation anfordern (Organization Settings → Legal Documents) und von der Schulleitung unterschreiben lassen. supabase.com ist aus der Cloud-Sitzung gesperrt; das DPA-PDF kann die Nutzerin bzw. der Nutzer hochladen, damit ich es erkläre.
- **Umzug der Webseite auf den Schulserver** (für später vorgemerkt am 2026-12-15; erst auf Anweisung umsetzen): Claude Doc vom 2026-12-15, https://claude.ai/artifact/NFz2MWaa3xGXHqeiAjzPJh. Kernpunkte: nur die Webseite zieht um (index/dashboard/admin.html, config.js, assets/), Supabase bleibt; alle Pfade sind relativ, keine Code-Änderung nötig. Server muss aus dem Internet per HTTPS erreichbar sein, Verbindungen zu supabase.co erlauben (CSP connect-src, WLAN-Filter). Updates danach als ZIP für die Schul-IT. GitHub Pages erst als Weiterleitung, dann abschalten; als Notfall-Reserve wieder einschaltbar.
- Weitere mögliche Ideen, die besprochen, aber nicht beauftragt wurden: weitere Typen (dafür wäre zusätzlich eine SQL-Änderung am CHECK-Constraint nötig), CSV-Export.

## Commits
Commit-Autor: `Workshop-Anmeldung <noreply@anthropic.com>`. Kein Modellname in Commits oder Code.
