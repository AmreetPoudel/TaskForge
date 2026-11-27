terraform {
  backend "s3" {
    bucket       = "taskforge-amrit-terraform-state"
    key          = "envs/dev/terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true # Enables native S3 locking (.tflock)
  }
}