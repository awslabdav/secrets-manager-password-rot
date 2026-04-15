variable "environment"    {
  description = "The environment to deploy to."
  type        = string
  default = "dev"
}

variable "aws_region" {
  description = "The AWS region to deploy to."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "The name of the project."
  type        = string
  default     = "secret_manager"
}

variable "db_username" {
  description = "Username for the DB - mysql"
  type = string
}