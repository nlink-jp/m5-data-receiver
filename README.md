# m5-data-receiver

Serverless AWS backend for [m5-vehicle-logger](https://github.com/nlink-jp/m5-vehicle-logger).
Receives vehicle sensor data via HTTPS POST, validates the API key, and stores
JSON files in S3 with date-partitioned keys.

## Architecture

```
M5Stack ──POST /data──▶ API Gateway (HTTP API) ──▶ Lambda ──▶ S3
                         X-API-Key auth              │
                                               CloudWatch Logs
```

All resources are defined in a single CloudFormation template (`template.yaml`).
No additional tools (CDK, SAM CLI, Terraform) are required — just the AWS CLI.

## Prerequisites

- [AWS CLI v2](https://aws.amazon.com/cli/) installed and configured (`aws configure`)
- An AWS account with permissions to create CloudFormation stacks, Lambda functions,
  API Gateway, S3 buckets, IAM roles, and CloudWatch log groups

## Quick Start

```bash
# Deploy (generates a random API key)
./deploy.sh

# Deploy with a specific API key
API_KEY=my-secret-key ./deploy.sh

# Deploy with a specific S3 bucket name
BUCKET_NAME=my-vehicle-data ./deploy.sh

# Deploy with a custom stack name
./deploy.sh my-receiver
```

The script outputs the endpoint URL and API key.
Copy them into the M5Stack's TF card `config.json`:

```json
{
  "endpoint": "https://xxxxxxxxxx.execute-api.ap-northeast-1.amazonaws.com/data",
  "api_key": "your-api-key"
}
```

## Commands

| Command | Description |
|---------|-------------|
| `./deploy.sh [STACK]` | Deploy or update the stack |
| `./destroy.sh [STACK]` | Delete the stack and all data |
| `./download.sh [OPTIONS]` | Download data from S3 |
| `./test.sh [STACK]` | Validate template and run E2E tests |
| `make status` | Show current stack status |

### Download Options

```bash
./download.sh                          # all data
./download.sh --date 2026-04-19        # specific date
./download.sh --output /tmp/vehicle    # custom output dir
./download.sh --stack my-receiver      # custom stack name
```

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `AWS_DEFAULT_REGION` | `ap-northeast-1` | AWS region |
| `API_KEY` | (auto-generated) | API key for deploy/test |
| `BUCKET_NAME` | (auto-generated) | S3 bucket name |
| `RETENTION_DAYS` | `90` | S3 data expiration (days) |

## S3 Key Structure

```
data/
  2026/
    04/
      19/
        15/
          20260419T153000Z-a1b2c3d4.json
          20260419T153001Z-e5f6g7h8.json
```

Date-partitioned layout enables efficient queries with Amazon Athena or S3 Select.

## Data Format

Each JSON file contains one batch from the M5Stack (up to 10 records per POST):

```json
[
  {
    "ts": "2026-04-14T15:30:00Z",
    "gps": {
      "lat": 35.6812, "lng": 139.7671,
      "alt": 40.0, "speed": 45.2,
      "course": 180.0, "satellites": 8
    },
    "imu": [
      { "t": 0, "ax": 0.01, "ay": -0.02, "az": 9.81, "gx": 0.5, "gy": -0.3, "gz": 0.1, "mx": 25.0, "my": -15.0, "mz": 40.0 }
    ],
    "env": { "temperature": 25.3, "pressure": 1013.2, "altitude": 40.5 }
  }
]
```

## Teardown

```bash
# Interactive confirmation (stack + data separately)
./destroy.sh

# Skip stack confirmation only
./destroy.sh --yes

# Skip all confirmation including data deletion
./destroy.sh --yes --force-delete
```

If the bucket contains data, you will be asked separately whether to delete it.
Use `./download.sh` to save data before teardown.

## Cost Estimate

With one M5Stack sending ~1 req/s during driving (assume 2 hours/day):

| Service | Monthly | Notes |
|---------|---------|-------|
| API Gateway | ~$0.01 | 216K requests |
| Lambda | ~$0.01 | 128 MB, <100ms |
| S3 | ~$0.05 | ~50 MB storage |
| CloudWatch | ~$0.00 | 14-day retention |
| **Total** | **~$0.10** | |

## License

MIT
