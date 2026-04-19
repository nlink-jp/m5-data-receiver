# AGENTS.md — m5-data-receiver

## Summary

Serverless AWS backend for m5-vehicle-logger. Receives vehicle sensor data
(GPS, IMU, environment) via HTTPS POST, validates API key, stores in S3.

## Stack

- **IaC**: CloudFormation (no CDK/SAM CLI/Terraform dependency)
- **Runtime**: Python 3.12 (Lambda, inline code)
- **API**: API Gateway HTTP API v2
- **Storage**: S3 with date-partitioned keys

## Project Structure

```
m5-data-receiver/
├── template.yaml    CloudFormation template (all resources)
├── deploy.sh        Deploy/update stack
├── destroy.sh       Delete stack + data
├── download.sh      Download data from S3
├── test.sh          Template validation + E2E tests
├── Makefile         make deploy/destroy/download/status/test
├── README.md        English documentation
├── README.ja.md     Japanese documentation
└── CHANGELOG.md
```

## Key Commands

```bash
make deploy          # deploy stack
make destroy         # delete stack
make download        # download data
make status          # check stack status
make test            # validate + test
```

## Architecture Decisions

- **Inline Lambda code**: Avoids S3 upload step and build tooling. The handler
  is small enough (~30 lines) to fit in CloudFormation's ZipFile limit.
- **HTTP API v2 (not REST API)**: Lower latency, lower cost. API key validation
  is done in Lambda (HTTP API doesn't support Usage Plans natively).
- **No external dependencies**: Lambda uses only boto3 (included in runtime).
- **Date-partitioned S3 keys**: Enables Athena queries without ETL.

## Gotchas

- API key is stored as a Lambda environment variable (encrypted at rest by AWS).
  For production use, consider AWS Secrets Manager.
- `destroy.sh` empties the S3 bucket before stack deletion (CloudFormation cannot
  delete non-empty buckets).
- API Gateway HTTP API v2 lowercases all header names. The Lambda checks
  `x-api-key` (lowercase).
