#!/usr/bin/env bash
# destroy.sh — Delete m5-data-receiver stack and all data
set -euo pipefail

STACK_NAME="m5-data-receiver"
REGION="${AWS_DEFAULT_REGION:-ap-northeast-1}"
SKIP_CONFIRM=false
FORCE_DELETE=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --yes)          SKIP_CONFIRM=true; shift ;;
    --force-delete) FORCE_DELETE=true; shift ;;
    --help)
      echo "Usage: $0 [STACK_NAME] [--yes] [--force-delete]"
      echo "  --yes           Skip stack deletion confirmation"
      echo "  --force-delete  Also delete S3 data without confirmation"
      exit 0 ;;
    -*) echo "Unknown option: $1"; exit 1 ;;
    *)  STACK_NAME="$1"; shift ;;
  esac
done

# --- Prerequisites ---
command -v aws >/dev/null 2>&1 || { echo "ERROR: aws CLI is required."; exit 1; }

# --- Check stack exists ---
if ! aws cloudformation describe-stacks --stack-name "$STACK_NAME" --region "$REGION" >/dev/null 2>&1; then
  echo "Stack '$STACK_NAME' does not exist in $REGION."
  exit 0
fi

# --- Get bucket info ---
BUCKET=$(aws cloudformation describe-stacks \
  --stack-name "$STACK_NAME" \
  --region "$REGION" \
  --query 'Stacks[0].Outputs[?OutputKey==`BucketName`].OutputValue' \
  --output text 2>/dev/null || true)

OBJECT_COUNT=0
if [[ -n "$BUCKET" && "$BUCKET" != "None" ]]; then
  OBJECT_COUNT=$(aws s3 ls "s3://${BUCKET}/data/" --recursive --region "$REGION" 2>/dev/null | wc -l | tr -d ' ')
fi

# --- Confirm stack deletion ---
echo "Stack  : $STACK_NAME"
echo "Bucket : ${BUCKET:-none}"
echo "Objects: $OBJECT_COUNT"
echo ""

if [[ "$SKIP_CONFIRM" != "true" ]]; then
  read -r -p "Delete stack? [y/N] " confirm
  if [[ "$confirm" != [yY] ]]; then
    echo "Aborted."
    exit 1
  fi
fi

# --- Handle S3 data ---
if [[ -n "$BUCKET" && "$BUCKET" != "None" && "$OBJECT_COUNT" -gt 0 ]]; then
  if [[ "$FORCE_DELETE" == "true" ]]; then
    echo "Emptying bucket: $BUCKET ($OBJECT_COUNT files) ..."
    aws s3 rm "s3://${BUCKET}" --recursive --region "$REGION" --quiet
  else
    echo "WARNING: Bucket contains $OBJECT_COUNT data file(s)."
    read -r -p "Delete all data? [y/N] " confirm
    if [[ "$confirm" != [yY] ]]; then
      echo "Aborted. Use ./download.sh to save data first, then re-run with --force-delete."
      exit 1
    fi
    echo "Emptying bucket: $BUCKET ($OBJECT_COUNT files) ..."
    aws s3 rm "s3://${BUCKET}" --recursive --region "$REGION" --quiet
  fi
fi

# --- Delete stack ---
echo "Deleting stack: $STACK_NAME ..."
aws cloudformation delete-stack --stack-name "$STACK_NAME" --region "$REGION"
echo "Waiting for deletion to complete..."
aws cloudformation wait stack-delete-complete --stack-name "$STACK_NAME" --region "$REGION"
echo "Stack '$STACK_NAME' deleted successfully."
