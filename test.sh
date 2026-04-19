#!/usr/bin/env bash
# test.sh — Validate template and optionally test deployed endpoint
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
STACK_NAME="${1:-m5-data-receiver}"
REGION="${AWS_DEFAULT_REGION:-ap-northeast-1}"
ERRORS=0

echo "=== m5-data-receiver tests ==="
echo ""

# --- Test 1: Template validation ---
echo -n "Template validation ... "
if aws cloudformation validate-template \
  --template-body "file://${SCRIPT_DIR}/template.yaml" \
  --region "$REGION" >/dev/null 2>&1; then
  echo "OK"
else
  echo "FAIL"
  ERRORS=$((ERRORS + 1))
fi

# --- Test 2: Scripts are executable ---
echo -n "Scripts executable   ... "
SCRIPTS_OK=true
for f in deploy.sh destroy.sh download.sh test.sh; do
  if [[ ! -x "${SCRIPT_DIR}/${f}" ]]; then
    SCRIPTS_OK=false
  fi
done
if [[ "$SCRIPTS_OK" == "true" ]]; then
  echo "OK"
else
  echo "FAIL (run: chmod +x *.sh)"
  ERRORS=$((ERRORS + 1))
fi

# --- Test 3: E2E test (only if stack is deployed and API_KEY is set) ---
if aws cloudformation describe-stacks --stack-name "$STACK_NAME" --region "$REGION" >/dev/null 2>&1; then
  ENDPOINT=$(aws cloudformation describe-stacks \
    --stack-name "$STACK_NAME" \
    --region "$REGION" \
    --query 'Stacks[0].Outputs[?OutputKey==`DataEndpoint`].OutputValue' \
    --output text)

  if [[ -n "${API_KEY:-}" ]]; then
    echo -n "POST with valid key   ... "
    HTTP_CODE=$(curl -s -o /dev/null -w '%{http_code}' \
      -X POST "$ENDPOINT" \
      -H 'Content-Type: application/json' \
      -H "X-API-Key: ${API_KEY}" \
      -d '{"ts":"2026-01-01T00:00:00Z","gps":{"lat":0,"lng":0},"test":true}')
    if [[ "$HTTP_CODE" == "200" ]]; then
      echo "OK (HTTP $HTTP_CODE)"
    else
      echo "FAIL (HTTP $HTTP_CODE)"
      ERRORS=$((ERRORS + 1))
    fi

    echo -n "POST with bad key     ... "
    HTTP_CODE=$(curl -s -o /dev/null -w '%{http_code}' \
      -X POST "$ENDPOINT" \
      -H 'Content-Type: application/json' \
      -H 'X-API-Key: invalid-key' \
      -d '{"test":true}')
    if [[ "$HTTP_CODE" == "401" ]]; then
      echo "OK (HTTP $HTTP_CODE)"
    else
      echo "FAIL (HTTP $HTTP_CODE, expected 401)"
      ERRORS=$((ERRORS + 1))
    fi

    echo -n "POST invalid JSON     ... "
    HTTP_CODE=$(curl -s -o /dev/null -w '%{http_code}' \
      -X POST "$ENDPOINT" \
      -H 'Content-Type: application/json' \
      -H "X-API-Key: ${API_KEY}" \
      -d 'not-json')
    if [[ "$HTTP_CODE" == "400" ]]; then
      echo "OK (HTTP $HTTP_CODE)"
    else
      echo "FAIL (HTTP $HTTP_CODE, expected 400)"
      ERRORS=$((ERRORS + 1))
    fi
  else
    echo "E2E tests skipped (set API_KEY env var to enable)"
  fi
else
  echo "E2E tests skipped (stack '$STACK_NAME' not deployed)"
fi

echo ""
if [[ $ERRORS -eq 0 ]]; then
  echo "All tests passed."
else
  echo "$ERRORS test(s) failed."
  exit 1
fi
