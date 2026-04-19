# Changelog

## [0.1.0] — 2026-04-19

### Added

- CloudFormation template for API Gateway + Lambda + S3
- `deploy.sh` — one-command stack deployment with API key generation
- `destroy.sh` — stack teardown with S3 cleanup
- `download.sh` — data download with date filtering
- `test.sh` — template validation and E2E endpoint tests
- API key authentication via `X-API-Key` header
- Date-partitioned S3 keys (`data/YYYY/MM/DD/HH/`)
- Configurable data retention (default 90 days)
