variable "project_name" {
  description = "Short name used at the start of every resource name."
  type        = string
  default     = "hdt"
}

variable "environment" {
  description = "Environment name, for example dev."
  type        = string
  default     = "dev"
}

variable "region" {
  description = "AWS region for everything in this part."
  type        = string
  default     = "ca-central-1"
}

variable "az_a" {
  description = "First availability zone for the private subnet."
  type        = string
  default     = "ca-central-1a"
}

variable "az_b" {
  description = "Second availability zone for the private subnet."
  type        = string
  default     = "ca-central-1b"
}

variable "vpc_cidr" {
  description = "IP range of the private network."
  type        = string
  default     = "10.20.0.0/16"
}

variable "private_subnet_a_cidr" {
  description = "IP range of the first private subnet."
  type        = string
  default     = "10.20.1.0/24"
}

variable "private_subnet_b_cidr" {
  description = "IP range of the second private subnet."
  type        = string
  default     = "10.20.2.0/24"
}

variable "object_lock_days" {
  description = "Days that raw files cannot be changed or deleted."
  type        = number
  default     = 30
}
