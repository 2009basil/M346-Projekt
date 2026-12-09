# Lambda-Funktion

![alt text](<Screenshot 2026-12-09 112823.png>)

## Nutzen

- Nimmt hochgeladene Bilder aus dem In-Bucket (Quell-Bucket) entgegen
- Übergibt die Bilder an Amazon Rekognition (`RecognizeCelebrities`) zur Erkennung bekannter Persönlichkeiten
- Gibt erkannte Namen und `MatchConfidence` übersichtlich auf der Konsole aus
- Speichert die vollständigen Analyseergebnisse als JSON-Datei im Out-Bucket

## Funktionsweise

### Allgemeines

- event-driven
- startet wenn Bild in In-Bucket hochgeladen wird
- asynchron

### Ausserhalb Handler

- SDK-CLients:
   Erstellen Verbindung zu AWS-Recognition & S3
- Umgebungsvariable `OUT_BUCKET`:
   Ist felxibel was den Namen des Buckets angeht dank `process.env.OUT_BUCKET`

### Ablauf bei Aufruf

- Wenn Bild in In-Bucket kommt wird `handler`

- Wenn `OUT_BUCKET` fehlt wird Fehler ausgeworfen

- S3 liefert Daten in Event-URL codert
- `decodeURLCOmponent()` stellt Dateiname wieder her für Recognition

### Bildanalyse

- Skript schickt  AWS-Recognition Hinweis welches Bild aus Bucket analysiert werden soll
- Recognition analysiert das Bild
- Die Namen, sowie `Matchconfidence` werden formatiert auf Konsole ausgegeben, sowie in CloudWatch geloggt
- Skript baut JSON-Objekt mit Metadaten, den erkannten Personen, sowie `MatchConfidence` und speicehrt es als *-celebrities.json im `OUT_BUCKET`
