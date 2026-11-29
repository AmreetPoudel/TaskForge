resource "aws_ecr_repository" "this" {
  name                 = var.name
  image_tag_mutability = "IMMUTABLE" # a tag can never be overwritten
  force_delete         = true        # lab only; prod: false (destroy fails while images exist)

  image_scanning_configuration {
    scan_on_push = true # free basic vulnerability scan on every push
  }

  encryption_configuration {
    encryption_type = "AES256" # AWS-managed key, free
  }

  tags = {
    Name = var.name
  }
}

# Cleanup: keep only the newest keep_last images, delete older ones (saves storage cost).
resource "aws_ecr_lifecycle_policy" "this" {
  repository = aws_ecr_repository.this.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep last ${var.keep_last} images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = var.keep_last
      }
      action = { type = "expire" }
    }]
  })
}
