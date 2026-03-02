provider "aws" {
  region = var.aws_region

  # Credentials are supplied via environment variables:
  #   AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY (and optionally AWS_SESSION_TOKEN)
  # Do NOT hardcode credentials here.

  # Uncomment the block below ONLY for local development with LocalStack:
  # access_key                  = "test"
  # secret_key                  = "test"
  # skip_credentials_validation = true
  # skip_metadata_api_check     = true
  # skip_requesting_account_id  = true
  # endpoints {
  #   sqs    = "http://localhost:4566"
  #   lambda = "http://localhost:4566"
  #   rds    = "http://localhost:4566"
  #   s3     = "http://s3.localhost.localstack.cloud:4566"
  # }
}