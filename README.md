# Workshop- & Performance-Anmeldung (Online-Version)

Mit dieser Web-App melden sich Besucher unverbindlich für Workshops und Performances an. Sie funktioniert von überall, im WLAN genauso wie im mobilen Internet.

- **Oberfläche:** GitHub Pages (kostenlos)
- **Datenbank und Admin-Login:** Supabase (kostenloser Tarif)

| Seite | Für wen | Inhalt |
|---|---|---|
| `index.html` | Besucher | Angebote ansehen, mit einem Klick an- und abmelden, ohne persönliche Daten |
| `dashboard.html` | Beamer/Bildschirm | Uhrzeit, Name, Ort, Belegung mit Farben, aktualisiert sich jede Minute |
| `admin.html` | Organisatoren | Angebote anlegen, bearbeiten und löschen; Anmeldungen löschen; Datenbank leeren; QR-Code-Aushang drucken |

Farben: **grün** unter 70 %, **gelb** 70–99 %, **rot** ab 100 % (Überbuchung ist erlaubt), **grau** ohne Begrenzung.
Belegung = Anmeldungen ÷ Kapazität. Die Kapazität ist freiwillig; ohne Angabe gilt das Angebot als „ohne Begrenzung“.

**Vergangene Angebote:** Sobald die Endzeit erreicht ist (ohne Endzeit: der Beginn), verschwindet ein Angebot von Besucherseite und Dashboard, und Anmeldungen dafür sind nicht mehr möglich. Im Admin-Bereich bleibt es grau mit dem Vermerk „vorbei“ sichtbar. Gerechnet wird in deutscher Zeit.

---

## Einrichtung (einmalig, ca. 15 Minuten)

### Teil A – Supabase (Datenbank)

1. **Konto und Projekt anlegen**
   - Auf <https://supabase.com> registrieren und **New project** wählen.
   - Einen Namen vergeben, z. B. `workshop-anmeldung`.
   - Ein Datenbank-Passwort festlegen. Das brauchst du später nicht mehr, notiere es trotzdem.
   - Als **Region** *Central EU (Frankfurt)* wählen, das ist wichtig für den Datenschutz.

2. **Datenbank einrichten**
   - Links auf **SQL Editor** und dann **New query** klicken.
   - Den kompletten Inhalt der Datei [`supabase/schema.sql`](supabase/schema.sql) einfügen und **Run** klicken.
   - Am Ende sollte „Success“ erscheinen.

3. **Fremde Registrierungen abschalten**
   - Unter **Authentication → Sign In / Providers** (je nach Version auch *Settings*) die Option **„Allow new users to sign up“** ausschalten.
   - So kann niemand selbst ein Konto anlegen.

4. **Admin-Konto anlegen**
   - Unter **Authentication → Users → Add user → Create new user** E-Mail und Passwort eingeben.
   - Den Haken bei **„Auto Confirm User“** setzen.

5. **Admin freischalten**
   - Im **SQL Editor** folgende Zeile ausführen und dabei deine E-Mail-Adresse einsetzen:
     ```sql
     insert into public.admins (user_id)
     select id from auth.users where email = 'deine@email.de';
     ```
   - Für weitere Admins wiederholst du die Schritte 4 und 5.

6. **Zugangsdaten kopieren**
   - Unter **Project Settings → API** (bzw. **Connect** oben im Projekt) kopierst du:
     - die **Project URL**, z. B. `https://abcdefgh.supabase.co`
     - den **anon public** bzw. **publishable** Key
   - Beides trägst du in die Datei **`config.js`** ein.
   - Dort kannst du auch den **Titel** ändern, `{jahr}` steht dabei für das aktuelle Jahr.
   - Ebenfalls in `config.js` legst du die **Bezeichnungen der Angebotsarten** fest, z. B. „Mitmachangebot“ und „Präsentation“.
   - ⚠️ **Niemals** den `service_role`- bzw. `secret`-Key verwenden! Der anon-/publishable-Key darf öffentlich sein. Die Daten sind durch die Regeln in `schema.sql` geschützt.

### Teil B – GitHub Pages (Webseite)

7. **Repository anlegen**
   - Auf <https://github.com> registrieren und **New repository** wählen.
   - Name z. B. `workshop-anmeldung`, Sichtbarkeit **Public**. Für GitHub Pages mit einem kostenlosen Konto ist das nötig.

8. **Dateien hochladen**
   - Im neuen Repository auf **„uploading an existing file“** klicken.
   - Den **Inhalt** des Projektordners hineinziehen: `index.html`, `dashboard.html`, `admin.html`, `config.js` und den Ordner `assets` (den Ordner `supabase` musst du nicht hochladen).
   - Mit **Commit changes** bestätigen.

9. **Pages einschalten**
   - Unter **Settings → Pages → Source** *Deploy from a branch* wählen, dann Branch `main` und Ordner `/ (root)`, und auf **Save** klicken.
   - Nach 1–2 Minuten ist die App erreichbar unter
     **`https://DEIN-GITHUB-NAME.github.io/workshop-anmeldung/`**

10. **Fertig**
    - Öffne `…/admin.html`, melde dich an und lege die Angebote an.
    - Mit „Aushang mit QR-Code drucken“ bekommst du einen Aushang für Besucher.

---

## Updates der Datenbank

Manche Neuerungen brauchen eine Änderung an der Datenbank. Dafür liegt im Ordner `supabase/` ein Update-Skript, das du **einmalig** im Supabase **SQL Editor** ausführst (Inhalt einfügen und auf **Run** klicken). Bestehende Angebote und Anmeldungen bleiben erhalten.

| Skript | Inhalt |
|---|---|
| `update-1-datum-kapazitaet.sql` | Datum für Angebote, Kapazität freiwillig, vergangene Angebote ausblenden und Anmeldung sperren |
| `update-2-missbrauchsschutz.sql` | Schutz gegen Missbrauch: Höchstzahl an Anmeldungen pro Gerät (im Admin-Bereich einstellbar, Start: 5), Bremse von 10 An-/Abmeldungen pro Minute, Übersicht auffälliger Geräte |

Bei einer **Neueinrichtung** genügt `schema.sql`, denn es enthält bereits alle Updates.

## Gut zu wissen

- **Pausierung (Gratis-Tarif):** Supabase pausiert kostenlose Projekte nach etwa **7 Tagen ohne Nutzung** (siehe unten).
- **Doppel-Anmeldungen** werden über eine zufällige, anonyme Geräte-Kennung im Browser verhindert. Wer ein privates Fenster nutzt oder die Browserdaten löscht, kann sich erneut anmelden. Für unverbindliche Anmeldungen reicht das in der Regel.
- **Datenschutz:** Es werden keine personenbezogenen Daten der Besucher gespeichert, nur die anonyme Kennung und der Zeitpunkt. Supabase speichert Admin-E-Mail-Adressen. Kläre den Einsatz trotzdem kurz mit der Schulleitung bzw. dem Datenschutzbeauftragten ab.
- **Dashboard:** Passen nicht alle Angebote auf den Bildschirm, wechselt das Dashboard automatisch alle 10 Sekunden die Seite. Eine andere Dauer stellst du über die Adresse ein, z. B. `dashboard.html?sekunden=15`.
- **Nach dem Event:** Im Admin-Bereich unter „Datenbank leeren“ kannst du alle Anmeldungen oder alles löschen.
- **Änderungen** an `config.js` usw. lädst du einfach erneut auf GitHub hoch. Nach etwa einer Minute ist die Seite aktualisiert.

## Vor dem Festtag: Supabase-Pausierung

Im Gratis-Tarif pausiert Supabase ein Projekt nach etwa **7 Tagen ohne Nutzung**. Solange es pausiert, funktioniert die Anmeldung nicht.

**Die Daten bleiben dabei erhalten.** Angebote, Anmeldungen, Einstellungen (z. B. Höchstzahl pro Gerät) und das Admin-Konto werden aufbewahrt. Supabase schaltet nur den Server ab.

**Aufwecken:** Im Supabase-Dashboard das Projekt öffnen und auf *Restore project* klicken. Nach ein paar Minuten läuft alles wieder wie vorher.

**Checkliste:**
1. **1–2 Tage vor dem Fest** die Besucherseite und den Admin-Bereich öffnen. Falls nötig, das Projekt aufwecken.
2. **Am Morgen des Festtags** den Admin-Bereich noch einmal kurz öffnen.

**Frist von 90 Tagen:** Über das Dashboard lässt sich ein pausiertes Projekt nur etwa **90 Tage** lang wiederherstellen. Danach gibt es die Daten nur noch als Sicherungsdatei zum Herunterladen. Wird die App nur einmal im Jahr genutzt, ist das wahrscheinlich der Fall. Das ist aber kein großes Problem:

- Die Webseite liegt weiterhin auf GitHub.
- Ein neues Supabase-Projekt ist in wenigen Minuten eingerichtet: Teil A oben mit `supabase/schema.sql`, das schon alle Updates enthält.
- Danach in `config.js` die neue Projekt-Adresse und den neuen Publishable Key eintragen.
- Die Angebote müssen neu angelegt werden. Die alten Anmeldungen braucht man ohnehin nicht mehr.

## Projektstruktur

```
index.html          Besucherseite
dashboard.html      Belegungs-Dashboard
admin.html          Admin-Bereich
config.js           ← Supabase-Zugangsdaten eintragen
assets/style.css    Gestaltung
assets/app.js       gemeinsame Logik
assets/vendor/      supabase-js 2.49.4 und qrcode-generator 1.4.4 (MIT-Lizenz), lokal eingebunden
supabase/schema.sql Datenbank-Setup inkl. Zugriffsregeln
```
