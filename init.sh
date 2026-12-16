#!/bin/bash
# Project: M346 - Face Recognition Service (AWS Rekognition)
# File: init.sh
# Author: Yven Keller
# Date: 2026-12-09
# Source: M346 course material

set -e
trap 'echo "ERROR: Setup failed at line $LINENO." >&2' ERR

# Configuration
REGION="us-east-1"
export AWS_DEFAULT_REGION="$REGION"

# Work from the script directory and use relative paths (also works in Git Bash on Windows)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"
LAMBDA_DIR="lambda"
ZIP_FILE="lambda_function.zip"

echo "Starting setup for Face Recognition Service"

# Check required tools
for tool in aws zip
do
    if ! command -v "$tool" >/dev/null; then
        echo "ERROR: Missing tool: $tool"
        exit 1
    fi
done

# Determine AWS account ID (used for unique names) and LabRole
ACCOUNT_ID=$(aws sts get-caller-identity --query "Account" --output text) || ACCOUNT_ID=""

if [ -z "$ACCOUNT_ID" ]; then
    echo "ERROR: No connection to AWS. Please check ~/.aws/credentials!"
    exit 1
fi

# Names must match the ones used in test.sh
PREFIX="m346-facerec-${ACCOUNT_ID}"
IN_BUCKET="${PREFIX}-in-bucket"
OUT_BUCKET="${PREFIX}-out-bucket"
LAMBDA_NAME="${PREFIX}-function"
ROLE_ARN="arn:aws:iam::${ACCOUNT_ID}:role/LabRole"

# Create S3 buckets
echo "-> Checking and creating S3 buckets..."

if aws s3api head-bucket --bucket "$IN_BUCKET" 2>/dev/null; then
    echo "   In-bucket '$IN_BUCKET' already exists."
else
    aws s3api create-bucket --bucket "$IN_BUCKET" --region "$REGION" >/dev/null
    echo "   In-bucket '$IN_BUCKET' created."
fi

if aws s3api head-bucket --bucket "$OUT_BUCKET" 2>/dev/null; then
    echo "   Out-bucket '$OUT_BUCKET' already exists."
else
    aws s3api create-bucket --bucket "$OUT_BUCKET" --region "$REGION" >/dev/null
    echo "   Out-bucket '$OUT_BUCKET' created."
fi

# Package Lambda code as ZIP archive
echo "-> Packaging Lambda code..."
if [ ! -f "${LAMBDA_DIR}/index.js" ]; then
    echo "ERROR: ${LAMBDA_DIR}/index.js not found!"
    exit 1
fi

# Enable ES modules for Node.js 20
if [ ! -f "${LAMBDA_DIR}/package.json" ]; then
    printf '{"type":"module"}\n' > "${LAMBDA_DIR}/package.json"
fi

rm -f "$ZIP_FILE"
(cd "$LAMBDA_DIR" && zip -r "../$ZIP_FILE" . >/dev/null)

# Create or update Lambda function
echo "-> Creating or updating Lambda function..."

if aws lambda get-function --function-name "$LAMBDA_NAME" >/dev/null 2>&1; then
    echo "   Lambda function already exists. Updating code and configuration..."
    aws lambda update-function-code \
        --function-name "$LAMBDA_NAME" \
        --zip-file "fileb://${ZIP_FILE}" >/dev/null

    # Wait until the code update is finished
    aws lambda wait function-updated --function-name "$LAMBDA_NAME"

    aws lambda update-function-configuration \
        --function-name "$LAMBDA_NAME" \
        --timeout 15 \
        --environment "Variables={OUT_BUCKET=${OUT_BUCKET}}" >/dev/null

    # Wait until the configuration update is finished
    aws lambda wait function-updated --function-name "$LAMBDA_NAME"
else
    aws lambda create-function \
        --function-name "$LAMBDA_NAME" \
        --runtime nodejs20.x \
        --role "$ROLE_ARN" \
        --handler index.handler \
        --zip-file "fileb://${ZIP_FILE}" \
        --timeout 15 \
        --environment "Variables={OUT_BUCKET=${OUT_BUCKET}}" >/dev/null

    # Wait until the function is active and ready
    aws lambda wait function-active-v2 --function-name "$LAMBDA_NAME"
    echo "   Lambda function '$LAMBDA_NAME' created."
fi

# Clean up temporary ZIP file
rm -f "$ZIP_FILE"

# Set up permission and S3 trigger
# Allows the in-bucket to invoke the Lambda function on upload.
echo "-> Configuring permissions and S3 trigger..."

# Remove old permission so the script can be run multiple times
aws lambda remove-permission \
    --function-name "$LAMBDA_NAME" \
    --statement-id "s3-trigger-permission" >/dev/null 2>&1 || true

aws lambda add-permission \
    --function-name "$LAMBDA_NAME" \
    --statement-id "s3-trigger-permission" \
    --action "lambda:InvokeFunction" \
    --principal s3.amazonaws.com \
    --source-arn "arn:aws:s3:::${IN_BUCKET}" \
    --source-account "$ACCOUNT_ID" >/dev/null

LAMBDA_ARN=$(aws lambda get-function --function-name "$LAMBDA_NAME" --query "Configuration.FunctionArn" --output text)

# Enable S3 event notification on the in-bucket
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

# Print overview of the created components

echo ""
echo " Setup completed successfully! Components used:"
echo " Region:          $REGION"
echo " In-bucket:       $IN_BUCKET"
echo " Out-bucket:      $OUT_BUCKET"
echo " Lambda function: $LAMBDA_NAME"
echo " IAM role:        $ROLE_ARN"