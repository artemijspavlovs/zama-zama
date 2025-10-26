variable "project_name" {
  description = "Project name"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "private_subnets" {
  description = "List of private subnet IDs"
  type        = list(string)
}

variable "alb_target_group_arn" {
  description = "ARN of the ALB target group"
  type        = string
}

variable "alb_security_group_id" {
  description = "Security group ID of the ALB"
  type        = string
}

variable "api_image" {
  description = "Docker image for API service"
  type        = string
}

variable "gateway_image" {
  description = "Docker image for Kong Gateway"
  type        = string
}

variable "api_cpu" {
  description = "CPU units for API container"
  type        = number
}

variable "api_memory" {
  description = "Memory (MiB) for API container"
  type        = number
}

variable "gateway_cpu" {
  description = "CPU units for Gateway container"
  type        = number
}

variable "gateway_memory" {
  description = "Memory (MiB) for Gateway container"
  type        = number
}

variable "desired_count" {
  description = "Desired number of tasks"
  type        = number
}
