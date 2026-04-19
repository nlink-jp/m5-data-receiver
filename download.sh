#!/usr/bin/env bash
# download.sh — Download vehicle data from S3
set -euo pipefail

usage() {
  cat <<EOF
Usage: $0 [OPTIONS]

Options:
  --stack NAME    Stack name (default: m5-data-receiver)
  --output DIR    Output directory (default: ./data)
  --date DATE     Download specific date only (YYYY-MM-DD)
  --help          Show this help

Examples:
  $0                              # download all data
  $0 --date 2026-04-19            # download one day
  $0 --stack my-stack --output /tmp/vehicle
EOF
  exit 0
}

STACK_NAME="m5-data-receiver"
OUTPUT_DIR="./data"
DATE_FILTER=""
REGION="${AWS_DEFAULT_REGION:-ap-northeast-1}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --stack)  STACK_NAME="$2"; shift 2 ;;
    --output) OUTPUT_DIR="$2"; shift 2 ;;
    --date)   DATE_FILTER="$2"; shift 2 ;;
    --help)   usage ;;
    *)        echo "Unknown option: $1"; usage ;;
  esac
done

# --- Prerequisites ---
command -v aws >/dev/null 2>&1 || { echo "ERROR: aws CLI is required."; exit 1; }

# --- Get bucket name ---
BUCKET=$(aws cloudformation describe-stacks \
  --stack-name "$STACK_NAME" \
  --region "$REGION" \
  --query 'Stacks[0].Outputs[?OutputKey==`BucketName`].OutputValue' \
  --output text 2>/dev/null)

if [[ -z "$BUCKET" || "$BUCKET" == "None" ]]; then
  echo "ERROR: Stack '$STACK_NAME' not found or has no bucket."
  exit 1
fi

# --- Build S3 path ---
S3_PATH="s3://${BUCKET}/data/"
if [[ -n "$DATE_FILTER" ]]; then
  # Convert YYYY-MM-DD to YYYY/MM/DD/
  S3_PATH="s3://${BUCKET}/data/${DATE_FILTER//-//}/"
fi

echo "Source : $S3_PATH"
echo "Output : $OUTPUT_DIR"
echo ""

mkdir -p "$OUTPUT_DIR"
aws s3 sync "$S3_PATH" "$OUTPUT_DIR" --region "$REGION"

COUNT=$(find "$OUTPUT_DIR" -name "*.json" 2>/dev/null | wc -l | tr -d ' ')
echo ""
echo "Done. $COUNT JSON files in $OUTPUT_DIR"
