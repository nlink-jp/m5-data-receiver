# m5-data-receiver

[m5-vehicle-logger](https://github.com/nlink-jp/m5-vehicle-logger) 用のサーバーレスAWSバックエンド。
HTTPS POST で車両センサーデータを受信し、APIキーを検証後、
日付パーティション付きのキーでS3にJSONファイルを保存します。

## アーキテクチャ

```
M5Stack ──POST /data──▶ API Gateway (HTTP API) ──▶ Lambda ──▶ S3
                         X-API-Key 認証              │
                                               CloudWatch Logs
```

すべてのリソースは単一の CloudFormation テンプレート (`template.yaml`) で定義されています。
CDK・SAM CLI・Terraform 等の追加ツールは不要で、AWS CLI のみで展開できます。

## 前提条件

- [AWS CLI v2](https://aws.amazon.com/cli/) がインストール・設定済み (`aws configure`)
- CloudFormation スタック、Lambda、API Gateway、S3、IAM ロール、
  CloudWatch ロググループの作成権限を持つ AWS アカウント

## クイックスタート

```bash
# デプロイ（APIキーは自動生成）
./deploy.sh

# APIキーを指定してデプロイ
API_KEY=my-secret-key ./deploy.sh

# S3バケット名を指定してデプロイ
BUCKET_NAME=my-vehicle-data ./deploy.sh

# カスタムスタック名でデプロイ
./deploy.sh my-receiver
```

スクリプトがエンドポイントURLとAPIキーを出力します。
M5Stack の TF カード `config.json` にコピーしてください:

```json
{
  "endpoint": "https://xxxxxxxxxx.execute-api.ap-northeast-1.amazonaws.com/data",
  "api_key": "your-api-key"
}
```

## コマンド一覧

| コマンド | 説明 |
|---------|------|
| `./deploy.sh [STACK]` | スタックのデプロイ・更新 |
| `./destroy.sh [STACK]` | スタックとすべてのデータを削除 |
| `./download.sh [OPTIONS]` | S3からデータをダウンロード |
| `./test.sh [STACK]` | テンプレート検証とE2Eテスト |
| `make status` | スタックの現在の状態を表示 |

### ダウンロードオプション

```bash
./download.sh                          # 全データ
./download.sh --date 2026-04-19        # 特定日のみ
./download.sh --output /tmp/vehicle    # 出力先を指定
./download.sh --stack my-receiver      # カスタムスタック名
```

### 環境変数

| 変数 | デフォルト | 説明 |
|------|-----------|------|
| `AWS_DEFAULT_REGION` | `ap-northeast-1` | AWSリージョン |
| `API_KEY` | （自動生成） | デプロイ・テスト用APIキー |
| `BUCKET_NAME` | （自動生成） | S3バケット名 |
| `RETENTION_DAYS` | `90` | S3データの保持期間（日数） |

## S3 キー構造

```
data/
  2026/
    04/
      19/
        15/
          20260419T153000Z-a1b2c3d4.json
          20260419T153001Z-e5f6g7h8.json
```

日付パーティション構造により、Amazon Athena や S3 Select で効率的にクエリできます。

## データ形式

各JSONファイルにはM5Stackからの1バッチ（POST あたり最大10レコード）が含まれます:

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

## 撤収

```bash
# 対話的に確認（スタック削除とデータ削除は別々に確認）
./destroy.sh

# スタック削除の確認のみスキップ
./destroy.sh --yes

# すべての確認をスキップ（データ削除含む）
./destroy.sh --yes --force-delete
```

バケットにデータがある場合、データ削除の確認が別途表示されます。
撤収前に `./download.sh` でデータを保存できます。

## コスト試算

M5Stack 1台、走行中 ~1 req/s（1日2時間想定）:

| サービス | 月額 | 備考 |
|---------|------|------|
| API Gateway | ~$0.01 | 216K リクエスト |
| Lambda | ~$0.01 | 128 MB, <100ms |
| S3 | ~$0.05 | ~50 MB ストレージ |
| CloudWatch | ~$0.00 | 14日保持 |
| **合計** | **~$0.10** | |

## ライセンス

MIT
