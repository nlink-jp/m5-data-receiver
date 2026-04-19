#!/usr/bin/env bash
# deploy.sh — Deploy m5-data-receiver stack to AWS
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
STACK_NAME="${1:-m5-data-receiver}"
REGION="${AWS_DEFAULT_REGION:-ap-northeast-1}"
RETENTION_DAYS="${RETENTION_DAYS:-90}"
BUCKET_NAME="${BUCKET_NAME:-}"

# --- Prerequisites ---
command -v aws >/dev/null 2>&1 || { echo "ERROR: aws CLI is required. Install: https://aws.amazon.com/cli/"; exit 1; }
aws sts get-caller-identity >/dev/null 2>&1 || { echo "ERROR: AWS credentials not configured. Run: aws configure"; exit 1; }

# --- API Key ---
if [[ -z "${API_KEY:-}" ]]; then
  API_KEY=$(openssl rand -hex 16)
  GENERATED=true
else
  GENERATED=false
fi

echo "Stack    : $STACK_NAME"
echo "Region   : $REGION"
echo "Retention: ${RETENTION_DAYS} days"
if [[ -n "$BUCKET_NAME" ]]; then
  echo "Bucket   : $BUCKET_NAME"
fi
echo ""

# --- Deploy ---
echo "Deploying CloudFormation stack..."
aws cloudformation deploy \
  --template-file "${SCRIPT_DIR}/template.yaml" \
  --stack-name "$STACK_NAME" \
  --parameter-overrides \
    "ApiKey=${API_KEY}" \
    "BucketName=${BUCKET_NAME}" \
    "RetentionDays=${RETENTION_DAYS}" \
  --capabilities CAPABILITY_IAM \
  --region "$REGION" \
  --no-fail-on-empty-changeset

# --- Outputs ---
ENDPOINT=$(aws cloudformation describe-stacks \
  --stack-name "$STACK_NAME" \
  --region "$REGION" \
  --query 'Stacks[0].Outputs[?OutputKey==`DataEndpoint`].OutputValue' \
  --output text)

BUCKET=$(aws cloudformation describe-stacks \
  --stack-name "$STACK_NAME" \
  --region "$REGION" \
  --query 'Stacks[0].Outputs[?OutputKey==`BucketName`].OutputValue' \
  --output text)

echo ""
echo "========================================="
echo "  Deployment Complete"
echo "========================================="
echo ""
echo "  Endpoint : $ENDPOINT"
echo "  Bucket   : $BUCKET"
echo "  API Key  : $API_KEY"
echo "  Region   : $REGION"
if [[ "$GENERATED" == "true" ]]; then
  echo ""
  echo "  NOTE: API Key was auto-generated."
  echo "  Save it now — it cannot be retrieved later."
fi
echo ""
echo "  --- M5Stack config.json ---"
echo "  {"
echo "    \"endpoint\": \"${ENDPOINT}\","
echo "    \"api_key\": \"${API_KEY}\""
echo "  }"
echo ""
echo "  --- Test with curl ---"
echo "  curl -X POST ${ENDPOINT} \\"
echo "    -H 'Content-Type: application/json' \\"
echo "    -H 'X-API-Key: ${API_KEY}' \\"
echo "    -d '{\"ts\":\"2026-04-19T00:00:00Z\",\"gps\":{\"lat\":35.68,\"lng\":139.77}}'"
echo "========================================="
