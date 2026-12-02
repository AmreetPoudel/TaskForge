# Image tags to deploy. Pass at apply: -var backend_image_tag=v1 -var frontend_image_tag=v1
# Later CI passes the git commit SHA.
variable "backend_image_tag" {
  type        = string
  description = "Tag of the backend image in ECR (used by api and worker)."
}

variable "frontend_image_tag" {
  type        = string
  description = "Tag of the frontend image in ECR."
}
