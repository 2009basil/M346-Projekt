# Init-Skript

> **Wichtig**: Berechtigung für Computer geben mit `chmod +x init.sh`

![alt text](<Screenshot 2026-12-09 112959.png>)

## Nutzen

- Richtet alle benötigten AWS-Komponenten für den Face Recognition Service automatisch im AWS Learner-Lab ein
- Erstellt oder prüft In-Bucket und Out-Bucket in S3
- Verpackt und erstellt oder aktualisiert die Lambda-Funktion inkl. Umgebungsvariable `OUT_BUCKET`
- Konfiguriert Berechtigungen und den S3-Event-Trigger auf dem In-Bucket und gibt eine Übersicht aller verwendeten Ressourcen aus

## Funktionsweise

### Allgemeines

- Idempotent aufgebaut (kann mehrfach ausgeführt werden, ohne bestehende Ressourcen zu zerstören)
- Nutzt die AWS CLI (`aws sts`, `aws s3api`, `aws lambda`) für Setup und Konfiguration
- Verwendet einen zentralen `PREFIX` mit aktuellem Jahr (`$(date +%Y)`), damit Namen einfach anpassbar bleiben

### Vorbereitung & Prüfung

- Ermittelt über `aws sts get-caller-identity` die AWS Account-ID und leitet daraus die `LabRole` ab
- Bricht mit einer Fehlermeldung ab, falls keine gültige AWS-Verbindung besteht oder `./lambda/index.js` fehlt
- Erstellt `IN_BUCKET` und `OUT_BUCKET` in der konfigurierten Region (`us-east-1`), falls sie noch nicht existieren

### Lambda-Deployment & Trigger

- Packt den Inhalt von `./lambda` temporär in ein ZIP-Archiv (`/tmp/lambda_function.zip`) und räumt die Datei danach wieder auf
- Erstellt die Lambda-Funktion (`nodejs20.x`, Handler `index.handler`, Timeout `15s`) oder aktualisiert Code und Umgebungsvariable (`OUT_BUCKET`), falls sie schon existiert
- Wartet mit `aws lambda wait`, bis Code-Update oder Funktion bereit sind
- Entfernt ggf. eine bestehende `s3-trigger-permission`, setzt die `lambda:InvokeFunction`-Berechtigung neu und aktiviert die Benachrichtigung (`s3:ObjectCreated:*`) ausschliesslich auf dem In-Bucket
- Gibt am Ende Region, Buckets, Lambda-Namen und IAM-Rolle übersichtlich aus

