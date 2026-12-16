# Test-Skript

In diesem File wird beschrieben, wie `test.sh` verwendet wird und wie man das Projekt testen kann.

## Abhängigkeiten

- Laufende Learner-Lab-Session mit ausreichend Restbudget (jedes analysierte Bild verursacht minimale Kosten)
- AWS CLI mit aktuellen Zugangsdaten (Access Key, Secret Key und Session Token)
- Die Tools `aws` und `jq` sind installiert ([`jq` installieren](https://jqlang.org/download/))
- Die 4 Testbilder (### Bildnamen einfügen ###) liegen im Ordner `test_images`. Es können auch mehr sein, aber alle zusätzlichen werden hier nicht dokumentiert.
- Ausführungsrechte für den aktuellen User für `test.sh`.

## Ablauf

Bevor `test.sh` erfolgreich ausgeführt werden kann, muss das Skript `init.sh` ausgeführt werden, damit die nötigen Buckets und die Lambda-Funktion erstellt werden. [So wird es ausgeführt](./Initskript_Documentation.md).

Wenn `init.sh` ausgeführt wurde und die Abhängigkeiten geprüft wurden, kann `test.sh` gestartet werden. Navigiere dafür in das Verzeichnis, in dem die Datei liegt, und führe folgenden Befehl aus:

```bash
./test.sh
```

Ohne Argument werden alle Bilder im Ordner `test_images` getestet. Optional können ein oder mehrere Bilder angegeben werden:

```bash
./test.sh test_images/<Bildname1>.jpg test_images/<Bildname2>.png
```
 > **Hinweis zu Dateinamen:** Das Ergebnis wird unter dem Namen des Bildes gespeichert (`<Bildname>.json`). Bilder mit gleichem Dateinamen, z. B. aus verschiedenen Ordnern, überschreiben sich deshalb im Bucket gegenseitig. Verwende bei mehreren angegebenen Bildern eindeutige Dateinamen. Im Ordner `test_images` ist das automatisch gegeben, da ein Ordner keine zwei Dateien mit gleichem Namen enthalten kann.

### Ablauf im Überblick

```mermaid
flowchart TD
    A(["./test.sh starten"]) --> B["Bild in In-Bucket hochladen"]
    B --> C{"Ergebnis innert ca. 100 s vorhanden?"}
    C -->|Ja| D["JSON nach output/ herunterladen"]
    D --> E["Namen und MatchConfidence anzeigen"]
    C -->|Nein| F["FAILED melden"]
    E --> G{"Weitere Bilder?"}
    F --> G
    G -->|Ja| B
    G -->|Nein| H(["Zusammenfassung ausgeben"])
```

*Jedes Bild durchläuft diese Schritte einzeln. Ein Fehler bricht die übrigen Tests nicht ab.*

### Fehlerhafte Ausgabe prüfen und Verbessern

#### Fehlerhafte Abhängigkeiten

Wenn die Konsole `Missing tool: ...`, `No valid AWS credentials. Update them from the Learner Lab.` oder eine Art von `Permission denied` ausgibt, bricht das Skript ab/startet nie. Installiere das fehlende Tool, hole neue Zugangsdaten im Learner-Lab oder aktiviere Ausführungsrechte, je nachdem welche Meldung angezeigt wird.

#### Fehlerhafte Eingabe

Wenn die Konsole `File not found: ...` ausgibt, wurde ein angegebener Pfad nicht gefunden und das Bild übersprungen. Bei `No images found ...` gibt es kein Bild zum Testen, und das Skript bricht ab. Lege ein JPG oder PNG in `test_images` ab oder gib einen gültigen Pfad an.

#### Fehlerhafte Abfragen

Wenn die Konsole `FAILED: no result for ...` ausgibt, lag nach ca. 100 Sekunden kein Ergebnis im Out-Bucket. Der Test für dieses Bild gilt dann als fehlgeschlagen, und das Skript läuft mit dem nächsten Bild weiter. Mögliche Ursachen sind ein nicht ausgelöster Trigger, ein Fehler in der Lambda-Funktion oder falsche Bucket-Namen. Die Logs der Lambda in CloudWatch zeigen die genaue Ursache.

### Positive Ausgaben

Pro Bild gibt das Skript die Zeile `Testing <Pfad>` aus, danach die Ergebnisse. Am Ende steht eine Zusammenfassung wie `Tests passed: 4 of 4`. Die vollständigen Ergebnisse liegen zusätzlich als JSON im Ordner `output/`.

#### Person erkannt

Wird eine bekannte Person erkannt, erscheint eine Zeile mit dem Namen und der Erkennungssicherheit (MatchConfidence) in Prozent:

```
Testing <Pfad>/<Bildname>.jpg
  <Name>                    <xx.xx>%
```

#### Mehrere Personen erkannt

Bei mehreren erkannten Personen erscheint pro Person eine Zeile:

```
Testing <Pfad>/<Bildname>.jpg
  <Name 1>                  <xx.xx>%
  <Name 2>                  <xx.xx>%
```

#### Keine Person erkannt

Wird keine bekannte Person erkannt, ist das kein Fehler. Das Bild wurde analysiert, es zeigt nur niemanden, den Rekognition als bekannt einstuft:

```
Testing <Pfad>/<Bildname>.jpg
  No celebrity recognized
```

### Erwartete Ausgaben

| Bild | Erwartete Ausgabe | Fall |
|-|-|-|
| `<Bildname1>.jpg` | `<Name>` | Person erkannt |
| `<Bildname2>.png` | `<Name>`| Person erkannt |
| `<Bildname3>.jpg` | `No celebrity recognized` | Keine Person erkannt |
| `<Bildname4>.jpg` | `<Name 1>`, `<Name 2>` | Mehrere Personen erkannt |
