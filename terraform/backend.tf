############################################################################################
# PRODUCTION / AWS REMOTE STATE BACKEND
# Configure the S3 bucket and DynamoDB table before running terraform init.
# Set TF_STATE_BUCKET_NAME and TF_STATE_LOCK_TABLE as environment variables,
# then pass them via: terraform init -backend-config="bucket=$TF_STATE_BUCKET_NAME" ...
############################################################################################
terraform {
  backend "s3" {
    bucket         = "your-unique-tf-state-bucket"   # Override with -backend-config or TF_VAR
    key            = "data-ingestion-service/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "your-tf-state-lock-table"
    encrypt        = true
  }
}

############################################################################################
# LOCAL DEVELOPMENT ALTERNATIVE (LocalStack)
# To use LocalStack instead, comment out the block above and uncomment below:
#
# terraform {
#   backend "s3" {
#     bucket           = "local-terraform-state"
#     key              = "data-ingestion/terraform.tfstate"
#     region           = "us-east-1"
#     dynamodb_table   = "terraform-state-lock"
#     endpoint         = "http://localhost:4566"
#     sts_endpoint     = "http://localhost:4566"
#     force_path_style = true
#   }
# }
############################################################################################