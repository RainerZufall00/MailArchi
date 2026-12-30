# Plan: MailArchi, iOS-Client für Mail-Archiver

Stand: 23. Dezember 2026

**Status:** Vom Nutzer bestätigt, samt Oberfläche und Überblick. Die Umsetzung läuft, der Stand steht bei den [Etappen](#etappen).

## Ziel

Eine kostenlose, quelloffene App für iPhone und iPad, mit der man eine alte Mail aus [Mail-Archiver](https://github.com/s1t5/mail-archiver) unterwegs schnell findet und im Archiv stöbert. Sie liest nur. Gelöscht und wiederhergestellt wird in der Weboberfläche.

Sie soll sich anfühlen wie eine App von Apple, nicht wie eine verpackte Webseite: schnell, hübsch und mit Vorteilen, die der Browser nicht bietet.

## Entscheidungen

### Vom Nutzer entschieden

| Thema | Entscheidung |
| --- | --- |
| Name | MailArchi, Untertitel „Client für Mail-Archiver“ (höchstens 30 Zeichen); „inoffiziell“ steht in der Beschreibung |
| Zielgruppe | App Store, TestFlight als Zwischenschritt |
| Schwerpunkt | Alte Mails schnell finden, dazu im Archiv stöbern |
| Anmutung | Nativ und hübsch, mit echten Vorteilen gegenüber der Weboberfläche; keine umgebaute PWA. Der Entwurf mit Briefmarken-Kürzeln und Petrol gefällt |
| Schreibfunktionen | Keine in der App, dauerhaft über die Weboberfläche; kein Fork |
| Zugriff unterwegs | Kein Thema der App: Sie bekommt eine Server-Adresse, das VPN regelt der Nutzer |
| Quellcode | Öffentlich, MIT |
| Entwicklung | Ohne eigenen Mac, nur über GitHub Actions |
| TestFlight | Upload auf Knopfdruck; jeder Push baut, testet und macht Screenshots |
| iOS-Version | iOS und iPadOS ab 27 |
| Server | Einer in der Oberfläche, Datenmodell für mehrere vorbereitet |
| HTTP | Nur für lokale Adressen und mit Warnung, sonst HTTPS |
| Offline | Zuletzt geöffnete Mails |
| Hauptseiten | Überblick und neueste Mails, auf dem iPhone als zwei Tabs, jeweils mit farbigem Suchfeld unten und Hinweis auf die Satzsuche. Die App startet mit dem Überblick |
| Postfächer | Liegen auf jedem Gerät ganz links, mit den Ordnern je Konto. Konten lassen sich einklappen, die App merkt es sich. Auf dem iPhone schieben sie sich nur bei Bedarf über die Hauptseite: mit einem Wisch nach rechts oder dem Knopf oben links |
| Erster Start | Kurze Tour mit allen Funktionen, überspringbar und in den Einstellungen wieder aufrufbar |
| Überblick | Zahlen und Verlauf des Archivs wie im Dashboard der Weboberfläche, soweit die API sie hergibt |
| Eingebettete Bilder | Automatisch bis etwa 5 MB, darüber auf Knopfdruck |
| Externe Bilder | Werden immer geladen |
| Sperre | Face ID ab Werk an, abschaltbar |
| iPad | Drei Spalten: Ordner, Liste, Mail. Der Überblick füllt den Platz von Liste und Mail |
| iOS-Extras | Nur Teilen und „In Dateien sichern“ |
| KI | Suche in Alltagssprache ab Version 1, komplett auf dem Gerät |

### Gesetzt, falls kein Widerspruch kommt

- **Oberfläche:** SwiftUI mit den Bedienelementen des Systems. Nur der Inhalt von HTML-Mails läuft über WebKit; Kopfzeile, Anhänge und reine Textmails sind nativ.
- **Suchfeld:** Auf dem iPhone sitzt es überall unten, auch beim Tippen und in Mail-Listen. Auf dem iPad steht es oben in der Seitenleiste.
- **Entwurf zuerst:** Die Hauptansichten wurden als Bilder abgestimmt, bevor sie gebaut wurden.
- **API-Key:** einfügen und Verbindung testen, QR-Code später. Der Key gehört einem eigenen Nutzer ohne Admin-Rechte. In der App heißt er „API-Schlüssel“ wie in der Weboberfläche.
- **Suchwörter nach der Suche:** Sie wandern aus dem Suchfeld in die Chips. Das Feld ist danach leer für die nächste Suche, und jeder Teil lässt sich einzeln entfernen.
- **Suche:** startet erst nach Bestätigung, damit Limit und Zugriffsprotokoll des Servers geschont werden.
- **Filter:** Chips für Konto, Ordner, Zeitraum und Richtung. `from:`, `to:`, `subject:` und `body:` funktionieren im Suchfeld.
- **5-MB-Grenze:** gilt für die ganze Mail samt Anhängen, weil der Server eingebettete Bilder nur zusammen mit ihnen liefert.
- **Sperre ohne Face ID:** Dann gilt der Gerätecode. Hat das Gerät keinen Code, bleibt die Sperre aus.
- **iPhone Duo:** kein eigenes Layout. Aufgeklappt stehen Liste und Mail nebeneinander und die Ordner in der Seitenleiste, zugeklappt gilt die iPhone-Ansicht. Beim Auf- und Zuklappen bleibt offen, was offen war, ebenso beim Drehen großer iPhones.
- **Sprachen:** Deutsch und Englisch.
- **Apple-Review:** Demo-Modus mit erfundenen Mails, kein Server nötig.

### Noch offen

| Thema | Empfehlung | Muss feststehen bis |
| --- | --- | --- |
| Anfrage an Mail-Archiver | Fünf kleine Erweiterungen der API erbitten, drei davon als Kommentar zu bestehenden Vorschlägen; die Texte liegen in [docs/upstream-request.md](docs/upstream-request.md) | Jederzeit, die App wartet nicht darauf |
| Bundle-ID | `de.mailarchi.app`, änderbar in `Config/Base.xcconfig` | Erster TestFlight-Upload, danach ist sie fest |

Die Nähe des Namens zu Mail-Archiver ist gewollt, der Nutzer hat ihn geprüft. Ob er im App Store frei ist, zeigt erst die Reservierung in App Store Connect.

### Folgen von „externe Bilder immer laden“

- Archiviert ist nur der Link zum Bild. Beim Öffnen einer Mail sieht der Server des Absenders Zeitpunkt und IP-Adresse. Der Nutzer hat das in Kenntnis dieser Folge so entschieden.
- Alte Mails verlinken Bilder oft über `http://`. Dafür bekommt nur die Mail-Ansicht eine Ausnahme (`NSAllowsArbitraryLoadsInWebContent`). Verbindungen zum Mail-Archiver bleiben bei HTTPS, außer lokal.
- Offline fehlen externe Bilder, eingebettete sind da.
- Der Datenschutztext der App nennt das Verhalten.

## Geprüfte Fakten

Stand 23. Dezember 2026, Mail-Archiver bei Commit `852a78f`. Das Verhalten der API ist an einem laufenden Server mit erfundenen Mails gemessen, nicht nur aus der Anleitung übernommen.

- **Kein bestehender iOS-Client** gefunden. In Diskussion 369 sind iOS-Apps nur ein Beispiel für die gewünschte API.
- **iOS:** Aktuell ist 27.3. Ab April 2027 verlangt Apple für Uploads das iOS-27-SDK.
- **iPhone Duo:** Ab April 2027 sind Screenshots dafür Pflicht, wenn die App mit dem SDK 27.1 oder neuer gebaut ist.
- **Runner:** `xcode-27` ist bei GitHub regulär verfügbar und in öffentlichen Repos kostenlos. Das Image enthält Simulatoren für iOS 27, auch für das iPhone Duo. Per Test aufklappen lässt es sich erst mit iOS 27.3, das der Lauf für die Store-Bilder nachlädt.
- **KI-Modell:** Apples Foundation Models gibt es ab iOS 26, aber nur auf Geräten mit aktivierter Apple Intelligence. Deutsch wird unterstützt.
- **Vorlage im eigenen Repo:** recipe2mealie hat bereits CI, TestFlight-Upload mit eigenen Zertifikaten, Demo-API und Anbindung an das lokale KI-Modell. Das wird übernommen. Automatische Screenshots und Tests auf zwei iOS-Versionen gibt es dort nicht, die sind neu.
- **Repo:** `RainerZufall00/MailArchi` ist angelegt und öffentlich.

## Die API und ihre Fallen

Alle Aufrufe liegen unter `/api/v1`, Anmeldung mit `Authorization: Bearer ma_…`.

| Zweck | Aufruf |
| --- | --- |
| Verbindungstest, Konten | `GET /accounts` |
| Ordner | `GET /accounts/{id}/folders` |
| Suche | `GET /emails` |
| Summen für den Überblick | `GET /stats` |
| Mail | `GET /emails/{id}` |
| Anhang | `GET /emails/{id}/attachments/{attachmentId}` |
| Eingebettete Bilder | `GET /emails/{id}/eml` |
| Mail als Datei | `GET /emails/{id}/raw`, wenn `hasRawMessage` wahr ist, sonst `/eml` |

### Suche

- **`from` und `to` sind Datumsfilter**, keine Adressen. Absender und Empfänger stehen als `from:` und `to:` im Parameter `q`. Beide Daten sind einschließlich.
- **Alle Wörter müssen vorkommen**, auch „von“ und „der“. Ein ganzer Satz findet deshalb fast nichts. Genau das löst die Suche in Alltagssprache.
- **Wörter gelten als Wortanfang:** „Rechnung“ findet auch „Rechnungen“, umgekehrt nicht.
- **Sonderzeichen im Wort zerstören die Suche.** Der Server liest `AW:Rechnung` als unbekanntes Feld und liefert alle Mails. Aus `R&D` macht er `RD` und findet nichts. Anführungszeichen helfen nicht. Deshalb gelten beim Bauen der Anfrage diese Regeln:

| Eingabe | Die App sendet | Regel |
| --- | --- | --- |
| `AW:Rechnung`, `R&D`, `Foo(Bar)`, `<labor@example.com>` | `AW Rechnung`, `R D`, `Foo Bar`, `labor@example.com` | `& \| ! ( ) : * < > ' \` im Wort werden zu Leerzeichen |
| `"Termin 10:30"` | `Termin 10 30` | Steckt so ein Zeichen in einem Wort, fallen die Anführungszeichen weg |
| `subject:AW:Rechnung` | `subject:"AW:Rechnung"` | Werte der vier Felder stehen immer in Anführungszeichen und bleiben unverändert |
| `https://example.org` | `example.org` | Das `https://` entfällt |
| `???` | nichts | Bleibt kein Wort übrig, fragt die App den Server nicht. Er würde alle Mails liefern |

- **Absendernamen fehlen.** Die API liefert und durchsucht nur Adressen: `from:Mustermann` findet „Petra Mustermann“ mit der Adresse `pm77@example.org` nicht. „Telekom“ klappt nur, weil es in der Adresse steht. Die Trefferliste zeigt deshalb Adressen. Bei null Treffern bietet die App an, den Namen als normales Wort zu suchen, denn oft steht er in der Grußformel.
- **E-Rechnungen:** Aus einer XRechnung (XML) macht der Server mit `…/attachments/{id}/invoice-pdf` ein PDF. Die App zeigt es beim Antippen und fällt bei 404 auf die XML-Datei zurück. Das Original lässt sich weiterhin teilen.
- **Sortierung:** `sortBy` und `sortOrder`. Die App bietet neben „neueste zuerst“ auch älteste zuerst, Absender und Betreff an.
- **Kein Filter für Anhänge.** Version 1 zeigt eine Büroklammer, filtert aber nicht danach. Sie erscheint auch bei Mails, die nur ein eingebettetes Logo enthalten.
- **Ordner:** Der Filter schließt Unterordner immer ein, die Zahl eines Ordners in `/folders` zählt sie nicht mit. Die App addiert sie, damit Ordner und Trefferliste dieselbe Zahl zeigen.
- **Limits:** 120 Anfragen pro Minute, höchstens 100 Treffer pro Seite. Die App lädt 50 pro Seite. Bei 429 sagt `Retry-After`, wie lange zu warten ist; die Antwort ist reiner Text, kein JSON.

### Zeiten

- **`sentDate` kommt ohne Zeitzone**, etwa `2025-07-01T00:30:00`. Es ist die Ortszeit des Servers (`TimeZone__DisplayTimeZoneId`), nicht UTC, wie die Anleitung sagt. Die App zeigt den Wert unverändert an und rechnet nichts um. Der ISO-8601-Leser von Swift lehnt das Format ab, es braucht einen eigenen.
- **`receivedDate` ist der Zeitpunkt der Archivierung**, nicht des Empfangs. Die App nutzt nur `sentDate`.
- **`lastSync` ist UTC**, ebenfalls ohne Kennzeichnung. Der 1. Januar 1970 heißt „noch nie“.

### Bilder, Anhänge und Fehler

- **Eingebettete Bilder:** Der Anhangsliste fehlt die Content-ID, die Zuordnung steht nur in der `.eml`. Diese enthält immer alle Anhänge: Zwei winzige Bilder neben einem PDF von 3 MB ergaben 4,1 MB.
  - Geladen wird nur, wenn im HTML `cid:` vorkommt.
  - Die Größe schätzt die App vorab: Summe der Anhänge mal 1,37.
  - Dafür dient immer `/eml`, nicht `/raw`. Der Server baut sie stets gleich auf, der MIME-Leser bleibt dadurch klein.
  - Jeder Abruf erzeugt einen Eintrag „Download“ im Protokoll.
- **404 ist mehrdeutig:** API ausgeschaltet, Mail gelöscht oder kein Zugriff. Bei jedem 404 fragt die App `/accounts` ab. Kommt dort 200, ist nur die Mail weg. Kommt auch dort 404, weist die App auf `Api__Enabled=true` hin.
- **Leere Kontenliste:** Der Verbindungstest meldet Erfolg, aber dem Nutzer ist kein Postfach zugewiesen. Die App sagt das ausdrücklich.
- **HTML statt JSON:** Vor dem Server steht eine Anmeldeseite, zum Beispiel vom Reverse Proxy. Die App erkennt das und erklärt es.
- **Zusätzliche Anmeldung:** Nimmt der Dienst vor dem Server Zugangsdaten in Kopfzeilen an, wie Cloudflare Access mit seinen Service-Tokens, schickt die App sie bei jeder Anfrage mit. Sie liegen im Schlüsselbund. `Authorization` geht nicht, darin steht der Key.
- **Gesprächsverläufe:** Die API sagt nicht, welche Mail auf welche antwortet. „Gleicher Betreff“ ersetzt das, so gut es geht: `subject:"…"` nimmt den Betreff wörtlich, ohne „Re:“ und „AW:“ davor.
- **403 bei Downloads:** Der Server kann Anhänge und komplette Mails sperren. Dann erscheint ein Platzhalter mit Erklärung.

### Überblick

Einen Aufruf für das ganze Dashboard gibt es nicht. Die App setzt es zusammen, gemessen am laufenden Server:

| Angabe | Woher |
| --- | --- |
| Mails, Anhänge, Zahl der Konten | `GET /stats`, bezogen auf die Postfächer des Nutzers |
| Empfangen und gesendet | `GET /emails?direction=outgoing&pageSize=1`, Feld `totalItems`; der Rest ist empfangen |
| Mails pro Monat oder Jahr | je Balken zwei `GET /emails` mit `from`, `to`, `direction` und `pageSize=1` |
| Älteste Mail | `GET /emails?sortBy=sentDate&sortOrder=asc&pageSize=1` ab 1990, weil kaputte Mails oft das Datum 1970 tragen |
| Häufigste Absender | aus den neuesten 1.000 empfangenen Mails gezählt, das sind höchstens zehn Seiten der Trefferliste |
| Mails je Konto | je Konto ein `GET /emails` mit `accountId` und `pageSize=1` |
| Name, Adresse und Stand je Konto | `GET /accounts` |

- **Abgleich überfällig:** Ist ein aktives Konto länger als 24 Stunden nicht abgeglichen, warnt die App. Importierte Konten sind ausgenommen.
- **Nicht verfügbar:** Absender aus dem ganzen Archiv, Speicher je Konto und Anhänge getrennt nach Richtung. Die Diagrammdaten der Weboberfläche (`/Home/ChartData`) verlangen deren Anmeldung, der Key reicht nicht. Die Größe der Datenbank sehen nur Admins.
- **Jede Zählung steht als Suche im Zugriffsprotokoll.** Beim ersten Öffnen sind das mit zwei Konten bis zu 38 Einträge. Der Überblick ist die Hauptseite und wird oft geöffnet. Deshalb merkt sich die App vergangene Zeiträume und die Absender einen Tag lang, alles andere eine Stunde. Ziehen zum Aktualisieren lädt alles neu.
- **Antippen:** Die Kachel „Mails“ führt zu den neuesten Mails. Ein Balken zeigt seine Zahlen, „Mails zeigen“ öffnet die Trefferliste mit diesem Zeitraum. Absender und Konten führen ebenfalls zu ihren Mails.

### Anfrage an Mail-Archiver

Fünf kleine Erweiterungen würden die App deutlich vereinfachen. Die Texte liegen in [docs/upstream-request.md](docs/upstream-request.md), gepostet werden sie vom Nutzer.

| Wunsch | Nutzen |
| --- | --- |
| `contentId` in der Anhangsliste | Bilder einzeln laden, der MIME-Leser entfällt |
| Anzeigename des Absenders in Liste und Mail | Trefferliste zeigt „Petra Mustermann“ statt der Adresse |
| `from:` durchsucht auch den Anzeigenamen | Suche nach Personen funktioniert, auch per KI |
| Diagrammdaten des Dashboards über die API | Häufigste Absender aus dem ganzen Archiv, ein Aufruf statt vieler Zählungen |
| Filter `hasAttachments` | Nur Mails mit Anhang suchen |

Die App wartet nicht darauf. Der MIME-Leser ist gebaut und könnte mit `contentId` später entfallen.

## Natives Gefühl

### Was die App besser kann als der Browser

| Vorteil | Etappe |
| --- | --- |
| Startet sofort mit der zuletzt geladenen Liste und aktualisiert sie im Hintergrund | 2 |
| Anhänge in der Vorschau von iOS, von dort teilen oder in Dateien sichern | 3 |
| Suche in Alltagssprache, komplett auf dem Gerät | 4 |
| Zuletzt geöffnete Mails ohne Netz lesen | 5 |
| Drei Spalten und Tastaturkürzel auf dem iPad | 5 |
| Vom Balken im Überblick direkt zu den Mails des Monats | 5 |
| Aus einer Mail zu allen Mails desselben Absenders oder mit demselben Betreff | 3 |
| Mail als PDF teilen oder drucken, Wörter im Text finden | 3 |
| Suchen merken, sie stehen über den Postfächern | 2 |
| Suche über Siri, Kurzbefehle und ein Widget starten | 6 |
| Face ID statt Anmeldung, Inhalte im App-Umschalter verdeckt | 6 |

### Woran man es merkt

- **Navigation:** Seitenleiste, Titel, Suchfeld und Menüs kommen vom System und übernehmen damit das aktuelle iOS-Design. Zurückwischen funktioniert überall, die Liste bleibt an ihrer Stelle.
- **Gesten:** Zum Aktualisieren ziehen, langes Drücken auf eine Mail zeigt ein Menü mit Teilen und „Im Web öffnen“.
- **Suchen:** Beim Tippen erscheinen die letzten Suchen vom Gerät. Der Server wird erst nach der Bestätigung gefragt.
- **Warten:** Platzhalter in Form der Liste statt eines leeren Bildschirms. Leere Ergebnisse und Fehler haben eigene Ansichten mit einem nächsten Schritt.
- **Mail-Ansicht:** Newsletter passen sich der Breite an und lassen sich zoomen. Im Dunkelmodus werden schlichte Mails dunkel, gestaltete behalten ihren hellen Hintergrund.
- **Rückmeldung:** Kurze Übergänge und sparsame Haptik. „Bewegung reduzieren“ wird beachtet.
- **Lesbarkeit:** Hell- und Dunkelmodus, große Schrift und VoiceOver gelten für jede Ansicht.
- **Eigener Charakter:** eine Akzentfarbe, ein App-Icon in heller, dunkler und getönter Fassung, farbige Kürzel für Absender. Keine Logos aus dem Netz, das würde Absender an Dritte verraten.

Mails werden nicht auf Verdacht vorgeladen: Jeder Abruf stünde als „geöffnet“ im Zugriffsprotokoll.

Widget, Siri und Kurzbefehle führen nur in die App, hinter die Face-ID-Sperre. Das Widget zeigt dazu die Zahl der Mails und Anhänge, Siri bekommt keine Mails. Spotlight bleibt draußen, weil es Mail-Inhalte außerhalb der Sperre zeigen würde.

### Wie es geprüft wird

- Die CI macht jedes Bild hell, dunkel und mit großer Schrift.
- Bilder zeigen keine Bewegung. Gesten, Übergänge und Tempo prüft der Nutzer in jeder Etappe per TestFlight auf dem iPhone.
- Eine Etappe ist erst fertig, wenn ihre Ansichten diese Punkte erfüllen. Es gibt keine Etappe „hübsch machen“ am Ende.

## Aufbau der App

Ein Xcode-Projekt nach dem Muster von recipe2mealie: eine dünne App und ein Swift-Paket mit der Logik, das für sich getestet wird.

| Baustein | Aufgabe |
| --- | --- |
| API-Client | Aufrufe, Zeiten, Fehler, Limits; dazu eine Demo-Variante mit denselben Schnittstellen |
| Suchanfrage | Wandelt Text, Chips und KI-Ergebnis nach den Regeln oben in genau eine Server-Anfrage um |
| KI-Suche | Macht aus einem Satz Absender, Stichwörter und Zeitraum |
| MIME-Leser | Holt eingebettete Bilder aus der `.eml` |
| Speicher | Key in der Keychain, zuletzt geöffnete Mails, letzte Liste und letzte Suchen verschlüsselt als Dateien |
| Mail-Ansicht | Kopf, Anhänge und Textmails nativ; HTML in WebKit ohne JavaScript, externe Bilder werden geladen, Links öffnen in Safari |

### Suche in Alltagssprache

1. Der Nutzer tippt „Rechnung von der Telekom letzten Sommer“ und wählt „Als Satz verstehen“.
2. Das Modell liefert Felder: Stichwort „Rechnung“, Absender „Telekom“, Zeitraum „letzter Sommer“. Stichwörter kommen in der Grundform, weil „Rechnungen“ keine einzelne „Rechnung“ findet.
3. Die Datumsgrenzen berechnet Swift-Code, nicht das Modell.
4. Das Ergebnis erscheint als Chips. Jeder Chip lässt sich ändern oder entfernen.
5. Ein Name gilt nur dann als Absender, wenn der Satz das sagt, etwa mit „von“, „bei“ oder „geschrieben“. „Kicker im Jahr 2026“ sucht deshalb das Wort „Kicker“.
6. Danach fragt die App den Server, ob es Mails von diesem Absender gibt. Gibt es keine, sucht sie den Namen als normales Wort.
7. Über den Treffern steht immer der andere Weg: „Petra“ im Text oder als Absender suchen. Der Server vergleicht Absender mit jedem Teil der Adresse, normale Wörter aber nur mit ihrem Anfang. Deshalb findet keine der beiden Suchen alles.

Ohne Apple Intelligence fehlt nur dieser Knopf, die normale Suche bleibt gleich. Mail-Inhalte bekommt das Modell nie zu sehen, nur den Suchsatz.

### Offline-Speicher

- Gespeichert werden Text, HTML und eingebettete Bilder der zuletzt geöffneten Mails, Anhänge nur, wenn sie geöffnet wurden.
- Ist der Server nicht erreichbar oder antwortet er nicht innerhalb von 30 Sekunden, steht unter „Neueste Mails“ die Liste „Zuletzt geöffnet“. Der Überblick zeigt die letzten Zahlen und einen Knopf dorthin.
- Kommt die App nach vorn, versucht sie nur das erneut, was zuvor keine Verbindung bekam.
- Grenze: 200 Mails oder 250 MB, die ältesten fallen heraus.
- Dazu kommen die zuletzt geladene Liste und die letzten Suchen.
- Alles ist vom iCloud-Backup ausgenommen, in den Einstellungen löschbar, beim Abmelden automatisch gelöscht.
- Eine gespeicherte Mail verschwindet nur, wenn der Server für sie 404 meldet **und** `/accounts` gleichzeitig 200 liefert. Sonst würde eine ausgeschaltete API den Speicher leeren.

### Verwalten über die Weboberfläche

Der Knopf „Im Web öffnen“ führt zu `<Server>/Emails/Details/{id}` in Safari. Nach der Anmeldung landet der Nutzer wieder bei der Mail und kann sie wiederherstellen. Löschen dürfen nur Admins und Self-Manager, also nicht der Nutzer, dem der API-Key gehört.

Auch Konten lassen sich über die API nur lesen. „Konto hinzufügen“ im Überblick und in den Einstellungen führt deshalb zu `<Server>/MailAccounts/Create`, „Konten verwalten“ zu `<Server>/MailAccounts`, langes Drücken auf ein Konto zu `<Server>/MailAccounts/Details/{id}`. Dafür braucht der Nutzer im Browser die Rechte eines Admins oder Self-Managers. Gehört der API-Key einem anderen Nutzer, muss diesem das neue Konto zugewiesen werden, sonst erscheint es nicht in der App.

## CI und Testdaten

- **Ein Mac pro Push:** `xcode-27` baut die App, testet sie auf iOS 27 und macht Screenshots von iPhone und iPad, das iPhone Duo kommt nur beim Lauf für die Store-Bilder dazu. Macs sind bei GitHub zeitweise knapp, deshalb gibt es nur diesen einen Job dafür. Die Tests des Pakets laufen dort und vorab auf Linux.
- **Testdaten:** Das Repo ist öffentlich, echte Mails dürfen nicht hinein. Ein lokaler Mail-Archiver bekommt über `--import-mbox` erfundene Mails, seine Antworten werden als Testdaten gespeichert. Beispiele aus der Anleitung reichen nicht, weil dort die Zeiten falsch stehen. Wie das geht, steht in [tools/fixtures](tools/fixtures/README.md).
- **Lizenz:** Mail-Archiver steht unter GPL-3, die App unter MIT. Aus dem Server wird kein Code übernommen.

## Etappen

**Stand 24. Dezember 2026:** Etappe 0 ist fertig. Etappe 1 bis 6 sind geschrieben, und ein Test tippt sich auf iPhone und iPad durch alle Ansichten der Demo. Es fehlen die Prüfungen mit dem echten Server und auf dem Gerät: Verbindung, Satzsuche, Flugmodus und Face ID. Aus Etappe 7 gibt es App-Icon, Datenschutztext, [Store-Texte](docs/APP_STORE.md), Demo-Modus und ein Werkzeug für die Store-Bilder.

| Nr. | Etappe | Fertig, wenn |
| --- | --- | --- |
| 0 | **Gerüst und Entwurf:** Workflows, Testdaten, Demo-API, Screenshots aus dem Simulator; Entwurf für Start, Trefferliste, Mail, Ordner und Überblick | Ein Push liefert grüne Tests und Bilder der leeren App; der Nutzer hat den Entwurf freigegeben |
| 1 | **Verbindung:** Adresse und Key eingeben, testen, in der Keychain speichern; Meldungen für 401, 404, leere Kontenliste und HTML statt JSON | Die Kontenliste vom echten Server erscheint auf dem iPhone, und jeder Fehlerfall sagt, was zu tun ist |
| 2 | **Suche und Ordner:** Trefferliste, Chips, Nachladen, letzte Suchen, Postfachliste, Meldung für 429 | Eine bekannte alte Mail wird über die Adresse des Absenders und den Zeitraum gefunden; alle Eingaben aus der Regeltabelle liefern das Erwartete; beim zweiten Start steht die Liste sofort da |
| 3 | **Mail-Ansicht:** HTML, Bilder, Anhänge mit Vorschau, Teilen, „Im Web öffnen“, Platzhalter für 403 | Newsletter, reine Textmail, Mail mit Logo und Mail mit PDF werden richtig angezeigt, hell und dunkel |
| 4 | **Suche in Alltagssprache** | 21 deutsche und 10 englische Beispielsätze ergeben auf dem iPhone 15 Pro die erwarteten Chips |
| 5 | **iPad, Offline und Überblick:** drei Spalten, Tastaturkürzel, gespeicherte Mails, „Zuletzt geöffnet“, Überblick mit Verlauf und Konten | Eine geöffnete Mail ist im Flugmodus zu finden und lesbar; eine ausgeschaltete API löscht nichts; die Zahlen im Überblick stimmen mit der Weboberfläche überein |
| 6 | **Schutz:** Face ID, verdeckter App-Umschalter | Ohne Entsperren ist kein Mail-Inhalt zu sehen, auch nicht im App-Umschalter |
| 7 | **Veröffentlichung:** App-Icon, Datenschutztext, Store-Texte, Screenshots samt iPhone Duo, Demo-Modus, Review | Die App ist im App Store |

TestFlight läuft ab Etappe 1 mit. Dafür müssen der Name reserviert und die Bundle-ID angelegt sein.

Für Etappe 4 bekommt die TestFlight-Version eine Testseite, die alle Beispielsätze nacheinander ausführt und das Ergebnis zum Teilen anbietet. Sonst wären bei jeder Änderung 30 Sätze von Hand zu tippen.

## Risiken

- **Kein Simulator zum Anfassen:** Jede Korrektur braucht einen Build. Deshalb liegt möglichst viel Logik im getesteten Paket, die Screenshots kommen automatisch, und das Aussehen wird vorab am Entwurf geklärt.
- **HTML-Mails sind der heikelste Teil:** Alte Newsletter haben feste Breiten und eigene Farben. Etappe 3 testet deshalb mit einer Sammlung erfundener Mails in typischen Bauarten.
- **KI nicht in der CI prüfbar:** Tests decken nur die Umwandlung in Chips ab. Die Beispielsätze laufen auf dem echten Gerät. Hält die Qualität nicht, kommt die Funktion erst in Version 1.1.
- **Suche nach Personen bleibt schwach**, solange die API keine Namen kennt. Das betrifft normale und KI-Suche gleichermaßen.
- **Überblick bei großen Archiven:** Gemessen ist nur mit wenigen Mails. Dauert das Zählen auf dem echten Server zu lange, zeigt die App sechs statt zwölf Monate und zählt weniger Absender.
- **Lokales HTTP:** Für IP-Adressen und `.local` gibt es eine Ausnahme (`NSAllowsLocalNetworking`). Namen wie `nas.fritz.box` blockiert iOS vermutlich trotzdem. Das wird in Etappe 1 auf dem Gerät geprüft; bleibt es dabei, nennt die App die IP-Adresse oder HTTPS als Ausweg.
- **API ändert sich:** Unbekannte Felder werden ignoriert. Die gespeicherten Testdaten zeigen, von welchem Stand die App ausgeht, und lassen sich mit einer neuen Server-Version neu erzeugen.

## Zu erledigen

- [x] Nutzer: Plan bestätigen
- [ ] Nutzer: `Api__Enabled=true` setzen und eigenen Nutzer ohne Admin-Rechte anlegen
- [ ] Nutzer: diesem Nutzer die Postfächer zuweisen, sonst bleibt die Kontenliste leer
- [ ] Nutzer: als dieser Nutzer anmelden und den Key erstellen
- [ ] Nutzer: `/api/v1/accounts` mit dem Key über die eigene Domain aufrufen; es muss JSON mit den Konten kommen, keine Anmeldeseite und keine leere Liste
- [ ] Nutzer: Name MailArchi in App Store Connect reservieren und die Bundle-ID anlegen (vor dem ersten TestFlight-Upload)
- [x] Entwurf von Start, Trefferliste, Mail und Ordner: gefällt dem Nutzer
- [x] Nutzer: Entwurf des Überblicks freigeben
- [x] Agent: Text für die Anfrage an Mail-Archiver schreiben
- [ ] Nutzer: Anfrage stellen
- [x] Agent: Workflows aus recipe2mealie übernehmen
- [ ] Nutzer: Zertifikate und Zugangsdaten als Secrets hinterlegen, die Liste steht oben in `.github/workflows/testflight.yml`

Der Key gehört nicht in den Chat und nicht ins Repo.

## Nicht in Version 1

Schreibfunktionen, Push, Threads, Spotlight, mehrere Server in der Oberfläche, QR-Code, Filter nach Anhängen.

## Quellen

- [API-Anleitung von Mail-Archiver](https://github.com/s1t5/mail-archiver/blob/main/doc/API.md)
- [Suchsyntax von Mail-Archiver](https://github.com/s1t5/mail-archiver/blob/main/doc/Search.md)
- [Einstellungen von Mail-Archiver](https://github.com/s1t5/mail-archiver/blob/main/doc/Setup.md)
- [Diskussion 369 zur API](https://github.com/s1t5/mail-archiver/discussions/369)
- [recipe2mealie](https://github.com/RainerZufall00/recipe2mealie)
- [Apple: Anforderungen ab April 2027](https://developer.apple.com/news?id=k1mtkt1k)
- [Apple: Screenshot-Größen, auch iPhone Duo](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)
- [Apple: Foundation Models](https://developer.apple.com/documentation/foundationmodels.md)
- [iOS-Versionen im Überblick](https://www.macworld.com/article/1659017/ios-versions-list.html)
- [GitHub: Xcode-27-Runner](https://github.blog/changelog/2026-10-16-xcode-27-runner-image-generally-available/)
- [GitHub: Inhalt des Images `xcode-27`](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md)
- [GitHub: Abrechnung von Actions](https://docs.github.com/en/billing/concepts/product-billing/github-actions)
