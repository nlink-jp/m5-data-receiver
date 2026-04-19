STACK_NAME ?= m5-data-receiver
REGION     ?= ap-northeast-1

.PHONY: deploy destroy download status test help

help: ## Show this help
	@grep -E '^[a-z][a-z_-]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  %-12s %s\n", $$1, $$2}'

deploy: ## Deploy stack to AWS
	./deploy.sh $(STACK_NAME)

destroy: ## Delete stack and all data
	./destroy.sh $(STACK_NAME)

download: ## Download data from S3
	./download.sh --stack $(STACK_NAME)

status: ## Show stack status
	@aws cloudformation describe-stacks \
		--stack-name $(STACK_NAME) \
		--region $(REGION) \
		--query 'Stacks[0].{Status:StackStatus,Endpoint:Outputs[?OutputKey==`DataEndpoint`].OutputValue|[0],Bucket:Outputs[?OutputKey==`BucketName`].OutputValue|[0]}' \
		--output table 2>/dev/null || echo "Stack '$(STACK_NAME)' is not deployed."

test: ## Validate template and run tests
	./test.sh $(STACK_NAME)
