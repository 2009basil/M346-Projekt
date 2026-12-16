# Projekt M346 – Face-Recognition-Service

![Screenshot zum Projekt](<Screenshot 2026-12-09 110306.png>)

## Ausgangslage

Im Modul 346 (Cloudlösungen konzipieren und realisieren) entwickeln wir als Dreiergruppe einen Cloud-Service, der bekannte Persönlichkeiten auf Fotos erkennt. Wird ein Foto in den In-Bucket hochgeladen, analysiert eine AWS-Lambda-Funktion (Node.js) das Bild mit Amazon Rekognition und speichert das Ergebnis als JSON-Datei im Out-Bucket.

## Architektur

```mermaid
flowchart LR
    U["Benutzer / test.sh"] -->|"1. Bild hochladen"| IN[("S3 In-Bucket")]
    IN -->|"2. Trigger"| L["Lambda-Funktion"]
    L -->|"3. Analyse anfragen"| R["Amazon Rekognition"]
    R -->|"4. Namen und MatchConfidence"| L
    L -->|"5. JSON speichern"| OUT[("S3 Out-Bucket")]
    L -.->|"Logs"| CW["CloudWatch"]
    OUT -->|"6. JSON herunterladen"| U
```

*Die Zahlen zeigen den Weg vom Upload bis zum Ergebnis. Die gestrichelte Linie steht für die Protokollierung.*

## Inbetriebnahme

### Voraussetzungen

- Gestartete Session im AWS Learner-Lab
- Linux-Client mit `git`, AWS CLI, `zip` und [`jq`](https://jqlang.org/download/)

### Schritte

1. Repository klonen und in den Projektordner wechseln.
2. Zugangsdaten aus dem Learner-Lab (*AWS Details*) in `~/.aws/credentials` einfügen.
3. Region setzen und Skripte ausführbar machen:

   ```bash
   aws configure set region us-east-1
   chmod +x init.sh test.sh
   ```

4. AWS-Komponenten erstellen:

   ```bash
   ./init.sh
   ```

5. Service testen:

   ```bash
   ./test.sh
   ```

`init.sh` gibt am Ende die Namen der verwendeten Komponenten aus. Bucket-Namen sind weltweit eindeutig. Ist ein Name bereits vergeben, muss `PREFIX` in den Skripten angepasst werden.

## Verwendung

Ohne Argument testet `test.sh` alle Bilder im Ordner `test_images`. Einzelne Bilder können auch direkt angegeben werden:

```bash
./test.sh test_images/<Bildname>.jpg
```

Die erkannten Namen und die Erkennungssicherheit (MatchConfidence) erscheinen auf der Konsole. Die vollständigen Ergebnisse liegen als JSON-Dateien im Ordner `output/`.

## Dokumentation

| Dokument | Inhalt |
|-|-|
| [Init-Skript](docs/Initskript_Documentation.md) | Installation der AWS-Komponenten |
| [Lambda-Funktion](docs/Lambda_Documentation.md) | Funktionsweise der Bildanalyse |
| [Test-Skript](docs/Testskript_Documentation.md) | Testen und erwartete Ausgaben |
| [Arbeitsteilung](docs/Arbeitsteilung_Documentation.md) | Wer was wann gemacht hat |
| [KI-Nutzung](docs/KI_Documentation.md) | Eingesetzte KI-Tools |

## Quellen

- [Amazon Rekognition: Erkennen von Prominenten](https://docs.aws.amazon.com/rekognition/latest/dg/celebrities.html)
- [AWS Lambda mit Amazon S3](https://docs.aws.amazon.com/lambda/latest/dg/with-s3.html)
