# Haushaltsplaner

Gemeinsamer Haushaltsplaner für zwei Personen als Web-App fürs Handy (iOS: in Safari öffnen → Teilen → „Zum Home-Bildschirm“).

- **Heute:** Katzenklo (feste Wochentage, pro Tag tauschbar), Tablette, Futter, fällige Haushaltsaufgaben
- **Haushalt:** wiederkehrende Aufgaben (Bad, Katzen, Wohnung) mit Intervall, wechselnder Zuständigkeit und Verlauf
- **Essen:** Wochenplan mit Uhrzeit, Koch und Zutaten → Einkaufsliste
- **Einkauf:** gemeinsame Einkaufsliste nach Supermarkt-Bereichen
- **Geld:** gemeinsame Ausgaben und Saldo (Ersatz für Splitwise)
- **Essen:** Gerichte-Sammlung (automatisch aus dem Plan) mit Vorschlag-Knopf

## Technik
- Alles steckt in `index.html` (kein Build). Gehostet über GitHub Pages.
- Daten: Firebase Realtime Database unter `households/<Haushalts-Code>`. Der Code steht nicht im Repo, sondern wird per Einladungslink (`…/#CODE`) pro Gerät gespeichert.
- Datenbank-Regeln:
  ```json
  {"rules":{"households":{"$code":{".read":"$code.length >= 20",".write":"$code.length >= 20"}}}}
  ```

## Änderungen veröffentlichen
Vor jedem Commit `./bump.sh` ausführen. Das setzt die Version in `index.html` und `version.txt`; installierte Apps laden dann beim nächsten Öffnen automatisch neu.
