# Test-Skript

In diesem File wird beschrieben, wie `test.sh` verwendet wird und wie man das Projekt testen kann.

## Abhängigkeiten

- Laufende Learner-Lab-Session mit ausreichend Restbudget (jedes analysierte Bild verursacht minimale Kosten)
- AWS CLI mit aktuellen Zugangsdaten (Access Key, Secret Key und Session Token)
- Region United States (N. Virginia), `us-east-1`. Die Skripte setzen sie automatisch. Wer Ressourcen in der AWS-Console prüft, wählt dort dieselbe Region.
- Die Tools `aws` und `jq` sind installiert ([`jq` installieren](https://jqlang.org/download/))
- Die 4 Testbilder (ArnoldSchwarzenegger.jpeg, ChrisHemsworth&TomHiddleston.jpeg, DwayneJohnson.jpeg, NotExistingPerson.jpeg) liegen im Ordner `test_images`. Es können auch mehr sein, aber alle zusätzlichen werden hier nicht dokumentiert.
- Ausführungsrechte für den aktuellen User für `test.sh`.

## Ablauf

Bevor `test.sh` erfolgreich ausgeführt werden kann, muss das Skript `init.sh` ausgeführt werden, damit die nötigen Buckets und die Lambda-Funktion erstellt werden. [So wird es ausgeführt](./initskript_Dokumentation.md).

Die Namen der Buckets und der Lambda-Funktion enthalten die AWS-Account-ID (`m346-facerec-<Account-ID>-in-bucket`, `m346-facerec-<Account-ID>-out-bucket` und `m346-facerec-<Account-ID>-function`). `init.sh` gibt die verwendeten Namen am Ende aus. `init.sh` und `test.sh` müssen im selben AWS-Account ausgeführt werden, sonst stimmen die Namen nicht überein.

Wenn `init.sh` ausgeführt wurde und die Abhängigkeiten geprüft wurden, kann `test.sh` gestartet werden. Navigiere dafür in das Verzeichnis, in dem die Datei liegt, und führe folgenden Befehl aus:

```bash
./test.sh
```

Ohne Argument werden alle Bilder im Ordner `test_images` getestet. Optional können ein oder mehrere Bilder angegeben werden:

```bash
./test.sh test_images/<Bildname1>.jpg test_images/<Bildname2>.png
```

> **Hinweis zu Dateinamen:** Das Ergebnis wird unter dem Bildnamen ohne Dateiendung gespeichert (`<Bildname>-celebrities.json`). Bilder, die sich nur in der Endung unterscheiden (z. B. `foto.jpg` und `foto.png`) oder aus verschiedenen Ordnern stammen, überschreiben sich deshalb im Bucket gegenseitig. Im Ordner `test_images` sollten die Bildnamen auch ohne Endung eindeutig sein.

### Fehlerhafte Ausgabe prüfen und verbessern

#### Fehlerhafte Abhängigkeiten

Wenn die Konsole `Missing tool: ...`, `No valid AWS credentials. Update them from the Learner Lab.` oder eine Art von `Permission denied` ausgibt, bricht das Skript ab/startet nie. Installiere das fehlende Tool, hole neue Zugangsdaten im Learner-Lab oder aktiviere Ausführungsrechte, je nachdem welche Meldung angezeigt wird.

#### Fehlerhafte Eingabe

Wenn die Konsole `File not found: ...` ausgibt, wurde ein angegebener Pfad nicht gefunden und das Bild übersprungen. Bei `No images found ...` gibt es kein Bild zum Testen, und das Skript bricht ab. Lege ein JPG oder PNG in `test_images` ab oder gib einen gültigen Pfad an.

#### Fehlerhafte Abfragen

Wenn die Konsole `FAILED: no result for ...` ausgibt, lag nach ca. 100 Sekunden kein Ergebnis im Out-Bucket. Der Test für dieses Bild gilt dann als fehlgeschlagen, und das Skript läuft mit dem nächsten Bild weiter. Mögliche Ursachen sind ein nicht ausgelöster Trigger, ein Fehler in der Lambda-Funktion oder falsche Bucket-Namen (z. B. weil `init.sh` in einem anderen AWS-Account ausgeführt wurde). Die Logs der Lambda in CloudWatch (Log group `/aws/lambda/m346-facerec-<Account-ID>-function`, Region `us-east-1`) zeigen die genaue Ursache.

### Positive Ausgaben

Pro Bild gibt das Skript die Zeile `Testing <Pfad>` aus, danach die Ergebnisse. `<Projektordner>` steht in den folgenden Beispielen für den absoluten Pfad des Projektordners auf dem jeweiligen Rechner. Am Ende steht eine Zusammenfassung wie `Tests passed: 4 of 4`. Die vollständigen Ergebnisse liegen zusätzlich als JSON im Ordner `output/`.

Die Beispiele stammen aus einem Testlauf vom 16.12.2026. Die Erkennungssicherheit (MatchConfidence) wird auf zwei Nachkommastellen gerundet. Ein Wert von `100.00%` bedeutet deshalb einen Wert knapp unter 100 (z. B. 99.999).

#### Person erkannt

Wird eine bekannte Person erkannt, erscheint eine Zeile mit dem Namen und der Erkennungssicherheit (MatchConfidence) in Prozent:

```
Testing <Projektordner>/test_images/ArnoldSchwarzenegger.jpeg
  Arnold Schwarzenegger     100.00%
```

#### Mehrere Personen erkannt

Bei mehreren erkannten Personen erscheint pro Person eine Zeile:

```
Testing <Projektordner>/test_images/ChrisHemsworth&TomHiddleston.jpeg
  Tom Hiddleston            100.00%
  Chris Hemsworth           100.00%
```

Rekognition analysiert alle Gesichter eines Bildes, auch sehr kleine im Hintergrund. Beim Bild `DwayneJohnson.jpeg` erscheinen deshalb zusätzlich zu Dwayne Johnson weitere Namen mit deutlich tieferer Erkennungssicherheit:

```
Testing <Projektordner>/test_images/DwayneJohnson.jpeg
  Dwayne Johnson             99.95%
  Elizabeth Gilbert          76.55%
  Moyoco Anno                91.57%
  Walter Jones               80.61%
```

Das Foto zeigt neben Dwayne Johnson eine Menschenmenge. In der Ergebnisdatei sind die zusätzlichen Treffer sehr kleine, unscharfe Gesichter (Sharpness-Werte unter 5), bei denen es sich vermutlich um falsche Zuordnungen handelt. Das ist kein Fehler des Skripts, sondern das Ergebnis von Amazon Rekognition. Die Erkennungssicherheit ist ein Hinweis, wie verlässlich ein Treffer ist: Bei der Hauptperson liegt sie bei 99.95 %, bei den kleinen Gesichtern zwischen 76 % und 92 %.

#### Keine Person erkannt

Wird keine bekannte Person erkannt, ist das kein Fehler. Das Bild wurde analysiert, es zeigt nur niemanden, den Rekognition als bekannt einstuft:

```
Testing <Projektordner>/test_images/NotExistingPerson.jpeg
  No celebrity recognized
```

Gesichter, die nicht als bekannte Person erkannt werden, stehen nur in der Ergebnisdatei (`UnrecognizedFaces`) und nicht auf der Konsole.

### Ergebnisdatei

Pro Bild liegt im Ordner `output/` die Datei `<Bildname>-celebrities.json`. Wichtige Felder:

| Feld | Inhalt |
|-|-|
| `sourceBucket`, `sourceKey` | Bucket und Name des analysierten Bildes |
| `analyzedAt` | Zeitpunkt der Analyse (UTC) |
| `celebrityCount` | Anzahl der erkannten bekannten Personen |
| `recognizedCelebrities` | Zusammenfassung mit `name`, `matchConfidence`, `id` und `urls` pro Person. Diese Liste gibt `test.sh` aus. |
| `fullRekognitionResponse` | Vollständige Antwort von Rekognition mit `CelebrityFaces` (Details pro erkannter Person) und `UnrecognizedFaces` (nicht erkannte Gesichter) |

### Erwartete Ausgaben

| Bild | Erwartete Ausgabe | Fall |
|-|-|-|
| `ArnoldSchwarzenegger.jpeg` | `Arnold Schwarzenegger` | Person erkannt |
| `ChrisHemsworth&TomHiddleston.jpeg` | `Chris Hemsworth`, `Tom Hiddleston` | Mehrere Personen erkannt |
| `DwayneJohnson.jpeg` | `Dwayne Johnson` mit ca. 99.95 %, zusätzlich weitere Treffer mit tieferer Erkennungssicherheit (Menschenmenge im Hintergrund) | Mehrere Personen erkannt |
| `NotExistingPerson.jpeg` | `No celebrity recognized` | Keine Person erkannt |