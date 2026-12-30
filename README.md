# AccessAnalyzer – Landingpage

Statische Präsentations- und Vermarktungsseite für AccessAnalyzer. Sie ist
**vollständig unabhängig von der Django-Anwendung**: kein Framework, keine
Template-Tags, keine externen Schriften, keine Tracking-Skripte, keine Cookies.
Änderungen hier wirken sich nicht auf die Anwendung aus – und umgekehrt.

## Wichtige Links

* **Live (Cloudflare Pages):** <https://accessklar-landingpage.pages.dev>
* **Letztes verifiziertes Deployment:** <https://dbd25def.accessklar-landingpage.pages.dev>
* **Cloudflare-Dashboard:** <https://dash.cloudflare.com/0b9e8a190f33369af7e911a421e40110/pages/view/accessklar-landingpage>
* **GitHub-Repository (Sicherung):** <https://github.com/JohannKern/AccessKlarLandingpage> – enthält alle Landingpage-Dateien als vollständige Datensicherung; GitHub Pages ist deaktiviert.
* **Lokale Seiten:** [Startseite](./index.html) · [Impressum](./impressum.html) · [Datenschutz](./datenschutz.html)
* **Anleitung:** [Cloudflare-Pages-Deployment](#cloudflare-pages-empfohlen-wiederholbares-deploy-skript) · [Lokal starten und testen](#lokal-starten-und-testen)

---

## Inhalt des Ordners

| Datei | Zweck |
|-------|-------|
| `index.html` | Die Landingpage inkl. Demo-Anfrage-Formular |
| `impressum.html` | Impressum (Betreiberdaten und Kontakt eingetragen) |
| `datenschutz.html` | Datenschutzhinweise zur Webseite (rechtlich prüfen lassen) |
| `style.css` | Gesamte Gestaltung (von allen drei Seiten genutzt); dunkles Erscheinungsbild als Standard, helle Farben unter `:root[data-thema="hell"]` |
| `thema.js` | Umschalter Hell/Dunkel: merkt sich die Wahl im localStorage und setzt das Thema, bevor die Seite aufgebaut wird |
| `demo.js` | Logik des Demo-Formulars (erzeugt eine vorausgefüllte E-Mail) |
| `wrangler.toml` | Cloudflare-Pages-Konfiguration (Projektname, Zielordner) |
| `deploy.ps1` | Wiederholbares Deploy-Skript für Windows/PowerShell |
| `deploy.sh` | Wiederholbares Deploy-Skript für Linux/macOS/Git Bash |
| `cloudflare-deploy.bat` | Deploy-Skript für die Windows-Eingabeaufforderung (CMD) mit optionalem GitHub-Push |
| `github-push.bat` | Sichert die Landingpage im GitHub-Repo (commit + push; Commit-Name automatisch `yyyyMMdd HH:mm`, optional als Argument) |
| `_headers` | Sicherheits-Header für Cloudflare Pages |
| `_redirects` | Liefert `/impressum.html` und `/datenschutz.html` direkt mit HTTP 200 aus |
| `.gitignore` | Schließt `.deploy/`, `.wrangler/`, `node_modules/` und `.env*` aus |
| `README.md` | Diese Anleitung |

Alle Verweise innerhalb der Seite sind **relativ** (`style.css`, `demo.js`,
`datenschutz.html`) oder Anker (`#demo`). Deshalb läuft die Seite lokal, im
Hauptverzeichnis einer Domain und in einem Unterpfad (z. B. `/landingpage/`)
unverändert.

---

## Lokal starten und testen

Vorgehen im Überblick – wähle eine der drei Varianten.

### Variante 1: Doppelklick (am einfachsten)

`landingpage\index.html` im Explorer doppelklicken oder per Rechtsklick im
Browser öffnen. Es wird kein Server benötigt. Layout, Navigation, FAQ und
Formular funktionieren so.

### Variante 2: lokaler Server mit Node (empfohlen)

Voraussetzung: Node.js (auf dem Entwicklungsrechner vorhanden, getestet mit
v24.14.0).

```powershell
cd c:\Users\Administrator\source\DJANGO\AccessAnalyzer\landingpage
npx serve -l 8080 .
```

* Beim ersten Start fragt `npx` eventuell, ob das Paket `serve`
  installiert werden soll → mit `y` bestätigen.
* Danach im Browser **<http://localhost:8080/>** öffnen.
* Beenden mit `Strg+C`.
* Ist Port 8080 belegt, einfach eine andere Nummer verwenden, z. B. `-l 8090`.

### Variante 3: lokaler Server mit Python

Voraussetzung: eine funktionierende Python-Installation.

```powershell
cd c:\Users\Administrator\source\DJANGO\AccessAnalyzer\landingpage
python -m http.server 8080
```

Danach **<http://localhost:8080/>** öffnen, beenden mit `Strg+C`.

> **Achtung:** Auf dem Entwicklungsrechner zeigt die `.venv` des Projekts
> derzeit auf eine nicht mehr vorhandene Python-Installation. Dann
> scheitern `python` und `py` mit der Meldung
> `did not find executable at '…\pythoncore-3.14-64\python.exe'`.
> Siehe Abschnitt [Fehlerbehebung](#fehlerbehebung). Für die Landingpage
> ist das unkritisch – nutze Variante 1 oder 2.

### Was beim Testen zu prüfen ist

* Alle Navigationspunkte (So funktioniert's, Der Bericht, Für wen, FAQ) springen
  zum richtigen Abschnitt.
* Der Button „Demo anfordern" (Navigation, Hero, Seitenende) springt zum
  Formular.
* Formular: Ohne Name, E-Mail oder Häkchen bei der Einwilligung erscheint eine
  Fehlermeldung. Mit gültigen Angaben öffnet sich das E-Mail-Programm mit einer
  vorbereiteten Nachricht.
* Footer-Links auf Impressum und Datenschutz funktionieren; dort führt der Link
  „Startseite" bzw. das Logo zurück.
* Ansicht in schmaler Fenstergröße (Handy): Der Aufbau wird einspaltig.

---

## Demo-Anfrage

Das Formular „Demo anfordern" arbeitet **ohne Backend**:

1. Der Interessent füllt das Formular aus (Pflicht: Name, E-Mail, Einwilligung).
2. `demo.js` prüft die Eingaben und baut eine `mailto:`-Adresse mit
   Betreff „Demo-Anfrage AccessAnalyzer – <Firma>" und allen Angaben im Text.
3. Das E-Mail-Programm des Interessenten öffnet sich mit dieser Nachricht; er
   schickt sie ab.
4. Unter dem Formular erscheint eine Bestätigung mit Hinweis auf die
   Empfängeradresse, falls sich kein Programm öffnet.

Ohne JavaScript greift der `mailto:`-Fallback über das `action`-Attribut des
Formulars (die Angaben kommen dann als einfacher Text).

Ein verstecktes Feld („Webseite") dient als einfacher Spam-Schutz: Wird es
ausgefüllt, bricht das Skript ab.

**Grenzen dieser Lösung:**

* Ohne eingerichtetes E-Mail-Programm (z. B. nur Webmail) öffnet sich nichts.
  Der Hinweistext nennt dann die Adresse zum direkten Schreiben.
* Anfragen werden nicht zentral gespeichert; sie landen nur im Postfach.

---

## Anpassen

### Empfängeradresse der Demo-Anfragen

Aktuell ist `johann.kern1161@gmail.com` eingetragen. Soll eine andere Adresse
verwendet werden (z. B. eine eigene Domain-Adresse), muss sie an
folgenden Stellen geändert werden:

| Datei | Stelle |
|-------|--------|
| `index.html` | `<form … data-empfaenger="…" action="mailto:…">` (zwei Stellen im selben Tag) |
| `index.html` | Footer-Link „Kontakt" |
| `impressum.html` | Kontakt-Abschnitt |

Suche mit `Strg+Umschalt+F` im Editor nach `johann.kern1161@gmail.com` und ersetze
alle Treffer. Das Skript `demo.js` liest die Adresse aus `data-empfaenger` und
braucht keine Änderung.

### Texte, Farben, Gestaltung

* **Texte:** direkt in `index.html` ändern. Abschnitte sind über `id`
  gekennzeichnet: `so-funktionierts`, `bericht`, `zielgruppe`, `sicherheit`,
  `faq`, `demo`.
* **Farben:** Variablen am Anfang von `style.css` (`:root`), z. B.
  `--brand` (Hauptfarbe), `--accent` (Akzent), `--ink` (dunkle Flächen).
* **Formularfelder:** in `index.html` im Block `id="demo-formular"`. Neue Felder
  müssen zusätzlich in `demo.js` in die Liste `zeilen` aufgenommen werden,
  sonst erscheinen sie nicht in der E-Mail.

### Rechtstexte

* `impressum.html`: Betreiberdaten und E-Mail-Adresse sind eingetragen. Die
  Abschnitte „Vertreten durch" und „Registereintrag und Umsatzsteuer-ID" sind
  vorerst als HTML-Kommentar ausgeblendet. Bei Bedarf den Kommentar entfernen
  und die `[Platzhalter]` ausfüllen.
* `datenschutz.html`: beschreibt die technische Funktionsweise der Seite.
  **Rechtlich prüfen lassen.**
* Beide Seiten tragen `noindex`. Nach der Freigabe die Zeile
  `<meta name="robots" content="noindex">` entfernen, wenn sie in Suchmaschinen
  erscheinen sollen.

---

## Veröffentlichen

Die Seite besteht nur aus statischen Dateien und kann bei jedem Webhoster
liegen. Hochgeladen werden die öffentlichen Dateien
(`index.html`, `impressum.html`, `datenschutz.html`, `style.css`, `demo.js`;
bei Cloudflare Pages zusätzlich `_headers` und `_redirects`).
Deploy-Skripte, Konfiguration und README gehören nicht auf den Webserver.

### Cloudflare Pages (empfohlen, wiederholbares Deploy-Skript)

Die Landingpage wird als Cloudflare-Pages-Projekt **`accessklar-landingpage`**
veröffentlicht. Die Konfiguration steht dauerhaft in `wrangler.toml`
(`name = "accessklar-landingpage"`, `pages_build_output_dir = "."`).

**Voraussetzungen:** Node.js mit `npx` sowie eine gültige Cloudflare-Anmeldung.
Eine der beiden Varianten genügt:

1. **OAuth-Login:** `npx wrangler login`
2. **API-Token** als Umgebungsvariablen (niemals in Dateien oder Git ablegen):
   ```powershell
   $env:CLOUDFLARE_API_TOKEN  = "<API-Token>"
   $env:CLOUDFLARE_ACCOUNT_ID = "<Account-ID>"
   ```
   Unter Linux/macOS entsprechend `export CLOUDFLARE_API_TOKEN=...`.

**Deployment (aus `landingpage\`):**

```powershell
.\deploy.ps1                 # prüfen, hochladen, Smoke-Test
.\deploy.ps1 -DryRun         # nur prüfen, nichts hochladen
.\deploy.ps1 -Help           # Hilfe anzeigen
.\deploy.ps1 -SkipSmokeTest  # Deployment ohne HTTP-Prüfung
```

Unter Linux/macOS/Git Bash:

```bash
./deploy.sh
./deploy.sh --dry-run
./deploy.sh --help
```

Unter Windows in der Eingabeaufforderung (CMD) – `cloudflare-deploy.bat`
(Staging-Ordner in `%TEMP%`, optionaler GitHub-Push vor dem Deploy):

```bat
cloudflare-deploy.bat                  :: Standardwerte (accessklar-landingpage / main)
cloudflare-deploy.bat --push           :: vorher github-push.bat ausführen (Nachricht automatisch: yyyyMMdd HH:mm)
cloudflare-deploy.bat --no-push        :: nur deployen (Standard)
cloudflare-deploy.bat --pause          :: am Ende auf Taste warten
cloudflare-deploy.bat PROJEKT BRANCH   :: Projekt/Branch überschreiben
cloudflare-deploy.bat --help           :: Hilfe anzeigen
```

Das Skript prüft `node`, `npx` und `index.html`, kopiert die öffentlichen
Dateien per `robocopy` in einen temporären Staging-Ordner (ohne `.git`,
`.wrangler`, `node_modules`, `*.bat`, `*.ps1`, `*.sh`, `README.md`,
`wrangler.toml` und `.gitignore`), prüft die Anmeldung mit
`npx wrangler whoami` (bei Bedarf `npx wrangler login`) und führt
`npx wrangler pages deploy <STAGE_DIR> --project-name=… --branch=… --commit-dirty=true`
aus. Der Staging-Ordner wird danach immer gelöscht; Exit-Codes werden
durchgereicht. Bricht `github-push.bat` ab (z. B. Push abgelehnt), wird das
Deployment **nicht** gestartet.

Die Commit-Nachricht für `github-push.bat` wird automatisch als Zeitstempel
`yyyyMMdd HH:mm` vergeben (z. B. `20261230 17:50`) – das gilt auch beim
direkten Aufruf von `github-push.bat`; ein interaktiver Prompt erscheint nicht
mehr. Überschreiben lässt sie sich per `set GIT_PUSH_MESSAGE=...` oder direkt
mit `github-push.bat "Text"`.

Das Skript nutzt `npx wrangler`, liest die Anmeldedaten ausschließlich aus der
Umgebung bzw. dem Wrangler-Login, legt das Projekt bei Bedarf an, kopiert nur
die öffentlichen Dateien in den temporären Ordner `.deploy` (wird nach dem
Upload wieder gelöscht und ist in `.gitignore` ausgeschlossen), deployt gegen
`accessklar-landingpage` und prüft anschließend `/`, `/impressum.html` sowie
`/datenschutz.html` auf HTTP 200. Fehlt eine Anmeldung, bricht es mit einer
klaren Meldung ab.

**Einklang mit `deploy.ps1`, `deploy.sh` und `wrangler.toml`:**
`PROJECT_NAME` und `BRANCH` in `cloudflare-deploy.bat` müssen weiterhin dem
`name` in `wrangler.toml` sowie `ProjectName`/`ProductionBranch` in `deploy.ps1`
entsprechen. Das Batch-Skript warnt, wenn `wrangler.toml` den Projektnamen nicht
enthält. Auch die Ausschlussliste beim Staging muss in allen Deploy-Skripten
gleich gepflegt werden – wird dort eine Datei ausgeschlossen oder neu erfasst,
bitte in den anderen Skripten nachziehen.

* **Produktions-URL:** <https://accessklar-landingpage.pages.dev>
* **Erst-Deployment:** <https://94aff8a1.accessklar-landingpage.pages.dev>
* **Zuletzt verifiziertes Deployment:** <https://dbd25def.accessklar-landingpage.pages.dev>
  (das Skript gibt bei jedem Lauf die aktuelle `*.pages.dev`-URL aus)
* **Wiederholen:** für jedes spätere Update einfach unverändert `.\deploy.ps1`
  bzw. `./deploy.sh` (in der Windows-CMD: `cloudflare-deploy.bat`) erneut
  ausführen. Vorab-Test mit `-DryRun`/`--dry-run`, Hilfe mit `-Help`/`--help`.

**Custom Domain, DNS und SSL/TLS:** Zum Zeitpunkt des Erst-Deployments ist
keine eigene Domain angehängt (`Custom domains: 0`, im Cloudflare-Konto ist
keine DNS-Zone vorhanden). Einrichtung:

1. Domain als Zone ins Cloudflare-Konto aufnehmen (Nameserver umstellen) oder
   beim externen DNS-Anbieter einen **CNAME** auf
   `accessklar-landingpage.pages.dev` setzen.
2. Im Cloudflare-Dashboard unter *Workers & Pages → accessklar-landingpage →
   Custom domains* die gewünschte Domain hinzufügen. Liegt die Zone bei
   Cloudflare, wird der CNAME-Eintrag automatisch angelegt; sonst CNAME
   `<subdomain>` → `accessklar-landingpage.pages.dev` (proxied) eintragen.
3. SSL/TLS der Zone auf **Full (strict)** stellen (*SSL/TLS → Overview*) und
   nach der Zertifikatsausstellung `https://<domain>/`, `/impressum.html` und
   `/datenschutz.html` per HTTPS auf HTTP 200 prüfen.
4. Für die `pages.dev`-Adressen ist HTTPS bereits aktiv (HTTP leitet mit 301
   auf HTTPS um, Zertifikat gültig, HSTS aus `_headers`).

### GitHub-Repository als Datensicherung

Die Landingpage wird **ausschließlich über Cloudflare Pages** veröffentlicht.
GitHub Pages ist für dieses Projekt deaktiviert – es gibt keine GitHub-Pages-URL
mehr. Das GitHub-Repository
[`AccessKlarLandingpage`](https://github.com/JohannKern/AccessKlarLandingpage)
dient nur noch als vollständige Datensicherung (alle Landingpage-Dateien inkl.
Deploy-Skripten und Cloudflare-Konfiguration, ohne `.deploy`/`.wrangler`).

Maßgebliche Quelle bleibt der Ordner `landingpage\`. Sicherung aktualisieren:

1. Repository `AccessKlarLandingpage` lokal klonen oder öffnen.
2. Den Inhalt von `landingpage\` dort hineinkopieren (bestehende Dateien
   überschreiben). Dateien, die es hier nicht mehr gibt, im Ziel-Repository
   löschen.
3. Committen und pushen (GitHub Pages wird dabei **nicht** aktiviert).

```powershell
cd <Pfad zum Repository AccessKlarLandingpage>
Copy-Item c:\Users\Administrator\source\DJANGO\AccessAnalyzer\landingpage\* . -Recurse -Force
git add -A
git commit -m "Landingpage-Datensicherung aktualisiert"
git push
```

### Eigener Webserver

Ordnerinhalt in das Verzeichnis des Webservers kopieren (nginx, Apache, Caddy
o. ä.). Es sind keine besonderen Einstellungen nötig.


---

## Vor der Veröffentlichung – Checkliste

- [ ] Echte Kontakt-E-Mail-Adresse eintragen (siehe oben).
- [ ] Impressum mit Betreiberdaten vervollständigen.
- [ ] Datenschutzhinweise rechtlich prüfen lassen.
- [ ] Gelbe Hinweiskästen in Impressum und Datenschutz entfernen.
- [ ] Demo-Formular einmal mit echter Adresse ausprobieren.
- [ ] Seite lokal in Desktop- und Handy-Breite ansehen.

---

## Fehlerbehebung

| Problem | Ursache / Lösung |
|---------|------------------|
| `py` oder `python` meldet `did not find executable at '…\pythoncore-3.14-64\python.exe'` | Die `.venv` im Projekt verweist auf eine nicht mehr vorhandene Python-Installation. Für die Landingpage `npx serve` oder Doppelklick verwenden. Reparatur siehe unten. |
| `npx` fragt nach Installation von `serve` | Normal beim ersten Start – mit `y` bestätigen. |
| Port 8080 ist belegt | Anderen Port wählen: `npx serve -l 8090 .` |
| Beim Absenden des Formulars passiert nichts | Auf dem Rechner ist kein Standard-E-Mail-Programm eingerichtet. Die Bestätigung unter dem Formular erscheint trotzdem. |
| Änderungen sind im Browser nicht sichtbar | Zwischenspeicher umgehen mit `Strg+F5`. |
| Formular zeigt keine Fehlermeldung bei leeren Feldern | `demo.js` wird nicht geladen: Datei muss im selben Ordner wie `index.html` liegen. |
| Seite ohne Gestaltung | `style.css` fehlt oder liegt nicht im selben Ordner. |

### Python-Umgebung des Projekts reparieren (optional, betrifft nur Django)

Die Landingpage braucht Python nicht. Die Anwendung dagegen schon:

```powershell
deactivate
Remove-Item -Recurse -Force .venv
# Python 3.14 neu installieren (python.org oder: winget install Python.Python.3.14)
py -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
```

Die `.venv` muss gelöscht werden, weil sie fest auf den alten Python-Pfad
verweist. `requirements.txt` bleibt unverändert.

---

## Änderungshistorie (Umstellung von AccessKlar auf AccessAnalyzer)

* Alle Buttons und Links auf `accessklar.de` entfernt (Upload, AGB, Widerruf,
  Impressum, Datenschutz). Die Seite verlinkt nur noch auf eigene Dateien.
* Alte Hinweisdateien `accessklar_landingpage.md` und `README.txt` entfernt.
* Texte und Gestaltung eigenständig neu aufgebaut (Name AccessAnalyzer,
  Petrol/Bernstein, eigenes Logo als eingebettete SVG-Grafik, eigene
  Beispielgrafik der Tabellenbeziehungen).
* Neu: Demo-Anfrage per Formular mit E-Mail-Vorbereitung (`demo.js`).
* Neu: eigene Seiten `impressum.html` und `datenschutz.html`.
* Gestaltung in `style.css` ausgelagert.
* Zugänglichkeit: „Zum Inhalt springen"-Link, sichtbare Fokusrahmen,
  beschriftete Formularfelder, reduzierte Animation bei entsprechender
  Systemeinstellung.
* Lokaler Test: Auslieferung unter dem Unterpfad `/AccessKlarLandingpage/`
  und per `npx serve` jeweils mit Status 200 für alle Dateien geprüft.

