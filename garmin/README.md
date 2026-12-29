# Haushalt auf der Garmin-Uhr

Connect-IQ-App für Forerunner 965, 165 / 165 Music und 170 / 170 Music. Sie zeigt dieselben Aufgaben wie der Haushaltsplaner auf dem Handy und schreibt in dieselbe Datenbank. Die Verbindung läuft über die Garmin-Connect-App auf dem Handy (iPhone und Android).

## Bedienung
- Eine Aufgabe pro Bildschirm. Wischen hoch/runter (oder Tasten hoch/runter) blättert.
- Antippen (oder Start-Taste) hakt ab, nochmal antippen nimmt es zurück.
- Erste Seite: wie viel heute offen ist. Antippen springt zur ersten offenen Aufgabe.
- Reihenfolge: Querlüften (Oktober bis April), fällige Haushaltsaufgaben, Katzen, danach „Demnächst“ (fragt vor dem Abhaken nach).
- Lüften: Antippen startet den Timer (5 Minuten unter 5 °C laut Garmin-Wetter, sonst 10). Am Ende vibriert und piept die Uhr. Wird die App vorher verlassen, meldet sich die Uhr zum Ende trotzdem und bietet an, die App zu öffnen.
- Beim ersten Start fragt die Uhr, wer sie trägt. Neu wählen: Menütaste (hoch lang drücken).

## Bauen
Der GitHub-Workflow `.github/workflows/garmin.yml` baut bei jeder Änderung im Ordner `garmin/`. Er braucht die Secrets `GARMIN_USERNAME` und `GARMIN_PASSWORD` (Garmin-Konto, für SDK und Gerätedateien). Ergebnis unter Actions → letzter Lauf → Artifacts:
- `garmin-usb`: `HAUSHALT-fr965.prg`, `HAUSHALT-fr165.prg`, `HAUSHALT-fr165m.prg`, `HAUSHALT-fr170.prg`, `HAUSHALT-fr170m.prg` zum Aufspielen per Kabel. Mit dem Secret `HAUSHALT_CODE` ist der Haushalts-Code schon eingebaut (wird nach einem Tag gelöscht).
- `garmin-store`: `Haushalt.iq` zum Hochladen in den Connect-IQ-Store. Für Updates im Store muss immer derselbe Schlüssel signieren: Secret `GARMIN_DEV_KEY` (base64 eines DER-Schlüssels).

## Installieren
**Per Kabel:** Uhr per USB an den Computer, die passende `.prg` in den Ordner `GARMIN/APPS` kopieren, Uhr trennen. Am Mac braucht es dafür „OpenMTP“. Forerunner 170 nimmt `HAUSHALT-fr170.prg`, 170 Music `HAUSHALT-fr170m.prg`.

**Über den Store:** `Haushalt.iq` unter apps.garmin.com/developer hochladen. Danach in der Connect-IQ-App auf dem Handy installieren und unter Einstellungen den Haushalts-Code eintragen (steht in der Handy-App unter Einstellungen).

## Daten
Die Handy-App legt unter `watch/` eine kompakte Kopie der Aufgaben mit Fälligkeit und Zuständigkeit an. Die Uhr lädt nur diese Kopie und die Einträge von heute (`checks`, `air`, `kloOwner`) und schreibt beim Abhaken dieselben Felder wie die Handy-App.
