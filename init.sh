#!/bin/bash
# Projekt: M346 - Face Recognition Service (AWS Rekognition)
# Datei: init.sh
# Autor: Yven Keller
# Datum: 2026-12-09
# Quelle: Lehrmittel M346

# Konfiguration (Namen der Komponenten können hier einfach angepasst werden)
PREFIX="m346-facerec-$(date +%Y)"

IN_BUCKET="${PREFIX}-in-bucket"
OUT_BUCKET="${PREFIX}-out-bucket"
LAMBDA_NAME="${PREFIX}-function"
REGION="us-east-1"

LAMBDA_DIR="./lambda"
ZIP_FILE="/tmp/lambda_function.zip"

echo "Starte Setup für Face Recognition Service"

# AWS Account-ID und LabRole ermitteln
ACCOUNT_ID=$(aws sts get-caller-identity --query "Account" --output text)
ROLE_ARN="arn:aws:iam::${ACCOUNT_ID}:role/LabRole"

if [ -z "$ACCOUNT_ID" ]; then
    echo "FEHLER: Keine Verbindung zu AWS. Bitte ~/.aws/credentials prüfen!"
    exit 1
fi

# S3-Buckets erstellen
echo "-> Prüfe und erstelle S3-Buckets..."

if aws s3api head-bucket --bucket "$IN_BUCKET" 2>/dev/null; then
    echo "   In-Bucket '$IN_BUCKET' existiert bereits."
else
    aws s3api create-bucket --bucket "$IN_BUCKET" --region "$REGION" >/dev/null
    echo "   In-Bucket '$IN_BUCKET' erstellt."
fi

if aws s3api head-bucket --bucket "$OUT_BUCKET" 2>/dev/null; then
    echo "   Out-Bucket '$OUT_BUCKET' existiert bereits."
else
    aws s3api create-bucket --bucket "$OUT_BUCKET" --region "$REGION" >/dev/null
    echo "   Out-Bucket '$OUT_BUCKET' erstellt."
fi

# Lambda-Code als ZIP-Archiv verpacken
echo "-> Verpacke Lambda-Code..."
if [ ! -f "${LAMBDA_DIR}/index.js" ]; then
    echo "FEHLER: ${LAMBDA_DIR}/index.js wurde nicht gefunden!"
    exit 1
fi

rm -f "$ZIP_FILE"
(cd "$LAMBDA_DIR" && zip -r "$ZIP_FILE" . >/dev/null)

# Lambda-Funktion erstellen oder aktualisieren (Node.js Runtime)
# Idempotent: Aktualisiert den Code, falls die Funktion schon existiert.
echo "-> Erstelle oder aktualisiere Lambda-Funktion..."

if aws lambda get-function --function-name "$LAMBDA_NAME" >/dev/null 2>&1; then
    echo "   Lambda-Funktion existiert bereits. Aktualisiere Code und Konfiguration..."
    aws lambda update-function-code \
        --function-name "$LAMBDA_NAME" \
        --zip-file "fileb://${ZIP_FILE}" >/dev/null
    
    # Kurz warten, bis das Code-Update abgeschlossen ist
    aws lambda wait function-updated --function-name "$LAMBDA_NAME"
    
    aws lambda update-function-configuration \
        --function-name "$LAMBDA_NAME" \
        --environment "Variables={OUT_BUCKET=${OUT_BUCKET}}" >/dev/null
else
    aws lambda create-function \
        --function-name "$LAMBDA_NAME" \
        --runtime nodejs20.x \
        --role "$ROLE_ARN" \
        --handler index.handler \
        --zip-file "fileb://${ZIP_FILE}" \
        --timeout 15 \
        --environment "Variables={OUT_BUCKET=${OUT_BUCKET}}" >/dev/null
    
    # Warten, bis die Funktion aktiv und bereit ist
    aws lambda wait function-active-v2 --function-name "$LAMBDA_NAME"
    echo "   Lambda-Funktion '$LAMBDA_NAME' erstellt."
fi

# Temporäre ZIP-Datei wieder aufräumen (kein unnötiger Ballast)
rm -f "$ZIP_FILE"

# Berechtigung und S3-Trigger einrichten
# Erlaubt dem In-Bucket, die Lambda-Funktion bei einem Upload aufzurufen.
echo "-> Konfiguriere Berechtigungen und S3-Trigger..."

# Alte Berechtigung (falls vorhanden) entfernen, damit mehrfache Ausführung klappt
aws lambda remove-permission \
    --function-name "$LAMBDA_NAME" \
    --statement-id "s3-trigger-permission" >/dev/null 2>&1

aws lambda add-permission \
    --function-name "$LAMBDA_NAME" \
    --statement-id "s3-trigger-permission" \
    --action "lambda:InvokeFunction" \
    --principal s3.amazonaws.com \
    --source-arn "arn:aws:s3:::${IN_BUCKET}" \
    --source-account "$ACCOUNT_ID" >/dev/null

LAMBDA_ARN=$(aws lambda get-function --function-name "$LAMBDA_NAME" --query "Configuration.FunctionArn" --output text)

# S3-Event-Notification auf dem In-Bucket aktivieren (für alle neuen Objekte)
aws s3api put-bucket-notification-configuration \
    --bucket "$IN_BUCKET" \
    --notification-configuration "{
        \"LambdaFunctionConfigurations\": [
            {
                \"LambdaFunctionArn\": \"${LAMBDA_ARN}\",
                \"Events\": [\"s3:ObjectCreated:*\"]
            }
        ]
    }" >/dev/null

# Übersicht der erstellten Komponenten ausgeben (Bewertungskriterium A4)

echo ""
echo " Setup erfolgreich abgeschlossen! Verwendete Komponenten:"
echo " Region:          $REGION"
echo " In-Bucket:       $IN_BUCKET"
echo " Out-Bucket:      $OUT_BUCKET"
echo " Lambda-Funktion: $LAMBDA_NAME"
echo " IAM-Rolle:       $ROLE_ARN"