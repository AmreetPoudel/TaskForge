terraform {
  required_version = ">= 1.10" # S3 backend use_lockfile needs 1.10+

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "ap-south-1"

  # Tags every resource: makes leftovers easy to find after a destroy
  default_tags {
    tags = {
      Project     = "taskforge"
      Environment = "dev"
      ManagedBy   = "terraform"
    }
  }
}
