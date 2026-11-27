terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Configure the AWS Provider
provider "aws" {
  region = "ap-south-1"
}



resource "aws_s3_bucket" "taskforge_terraform_state" {
  bucket = "taskforge-amrit-terraform-state"

  # LAB SETTING: everything (including this bucket) is destroyed after each
  # session to keep the AWS bill at zero while learning.
  # force_destroy lets `terraform destroy` empty the bucket (state files and
  # all old versions) before deleting it; S3 refuses to delete a non-empty bucket.
  # Teardown order: envs/dev destroy FIRST, then this bootstrap. Otherwise dev's
  # state is lost while its resources still run.
  #
  # PRODUCTION: the state bucket is never torn down. Use
  #   force_destroy = false
  #   lifecycle { prevent_destroy = true }
  # so no apply/destroy can delete the bucket holding every environment's state.
  force_destroy = true

  tags = {
    Name = "taskforge-terraform-state Bucket"
  }
}
resource "aws_s3_bucket_versioning" "taskforge_terraform_state" {
  bucket = aws_s3_bucket.taskforge_terraform_state.id
  versioning_configuration {
    status = "Enabled"
  }
}