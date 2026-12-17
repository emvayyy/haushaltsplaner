# Haushaltsplaner

Gemeinsamer Haushaltsplaner für zwei Personen als Web-App fürs Handy (iOS: in Safari öffnen → Teilen → „Zum Home-Bildschirm“).

- **Heute:** Katzenklo (feste Wochentage), Tablette, Futter – abhaken mit Name und Uhrzeit
- **Bad:** Waschbecken, Klo, Dusche – wöchentlich im Wechsel
- **Essen:** Wochenplan mit Koch und Zutaten → Einkaufsliste
- **Einkauf:** gemeinsame Einkaufsliste

## Technik
- Alles steckt in `index.html` (kein Build). Gehostet über GitHub Pages.
- Daten: Firebase Realtime Database unter `households/<Haushalts-Code>`. Der Code steht nicht im Repo, sondern wird per Einladungslink (`…/#CODE`) pro Gerät gespeichert.
- Datenbank-Regeln:
  ```json
  {"rules":{"households":{"$code":{".read":"$code.length >= 20",".write":"$code.length >= 20"}}}}
  ```
