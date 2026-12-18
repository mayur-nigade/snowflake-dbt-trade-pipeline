terraform {
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
  }
}
provider "aws" { region = var.region }
variable "region" { type = string }
data "aws_s3_bucket" "existing" { bucket = "omera-ib-trade-lake" }
data "aws_iam_role" "snowflake_read" { name = "OMERA_SNOWFLAKE_S3_ROLE" }
data "aws_iam_role" "iceberg" { name = "OMERA_SNOWFLAKE_ICEBERG_ROLE" }
output "bucket" { value = data.aws_s3_bucket.existing.bucket }
output "landing_role" { value = data.aws_iam_role.snowflake_read.arn }
output "iceberg_role" { value = data.aws_iam_role.iceberg.arn }
