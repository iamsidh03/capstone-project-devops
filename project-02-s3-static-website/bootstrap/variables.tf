variable "aws_region" {
  description = "Region for the Terraform state bucket"
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Prefix for the state bucket name"
  type        = string
  default     = "capstone"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "project_name may only contain lowercase letters, numbers and hyphens (S3 naming rules)."
  }
}