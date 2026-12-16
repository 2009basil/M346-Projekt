# Lambda-Funktion

## Nutzen

- Nimmt hochgeladene Bilder aus dem In-Bucket (Quell-Bucket) entgegen
- Übergibt die Bilder an Amazon Rekognition (`RecognizeCelebrities`) zur Erkennung bekannter Persönlichkeiten
- Gibt erkannte Namen und `MatchConfidence` übersichtlich in den CloudWatch Logs aus
- Speichert die vollständigen Analyseergebnisse als JSON-Datei im Out-Bucket

## Ablauf im Überblick

```mermaid
flowchart TD
    A(["S3-Event: neues Bild"]) --> B{"OUT_BUCKET gesetzt?"}
    B -->|Nein| F(["Abbruch mit Fehler"])
    B -->|Ja| C["Dateiname dekodieren"]
    C --> D["RecognizeCelebrities aufrufen"]
    D --> E["Namen und MatchConfidence ausgeben"]
    E --> G(["JSON im Out-Bucket speichern"])
```

*Rechtecke sind Aktionen, Rauten sind Prüfungen. Ablauf innerhalb des Handlers bei einem Aufruf.*

## Funktionsweise

### Allgemeines

- Event-driven (ES-Modul auf Node.js 20)
- Startet automatisch, wenn ein Bild in den In-Bucket hochgeladen wird
- Arbeitet asynchron (`export const handler = async (event) => ...`)

### Ausserhalb Handler

- **SDK-Clients:** Erstellt über `RekognitionClient` und `S3Client` die Verbindung zu Amazon Rekognition & S3
- **Umgebungsvariable `OUT_BUCKET`:** Ist flexibel was den Namen des Buckets angeht dank `process.env.OUT_BUCKET`

### Ablauf bei Aufruf

- Wenn ein Bild in den In-Bucket hochgeladen wird, wird der `handler` aufgerufen
- Wenn `OUT_BUCKET` fehlt, wird ein Fehler ausgeworfen
- Durchläuft alle S3-Records in `event.Records` (ungültige Einträge ohne Bucket oder Key werden übersprungen)
- S3 liefert Daten im Event URL-kodiert (inkl. `+` für Leerzeichen); das Skript ersetzt `+` durch Leerzeichen und stellt mit `decodeURIComponent()` den Dateinamen wieder her

### Bildanalyse

- Skript schickt Amazon Rekognition den Hinweis, welches Bild aus dem In-Bucket analysiert werden soll
- Rekognition analysiert das Bild auf bekannte Persönlichkeiten
- Die erkannten Namen sowie `MatchConfidence` (auf 2 Nachkommastellen gerundet) werden formatiert in CloudWatch geloggt (oder ein Hinweis, falls niemand erkannt wurde)
- Skript baut ein JSON-Objekt mit Metadaten, den erkannten Personen (inkl. `MatchConfidence`) sowie der vollständigen Antwort (`fullRekognitionResponse`) und speichert es als `*-celebrities.json` im `OUT_BUCKET`