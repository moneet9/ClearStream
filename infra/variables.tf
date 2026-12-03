variable "project_name" {
  description = "Short prefix used for AWS resource names."
  type        = string
  default     = "clearstream"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,19}$", var.project_name))
    error_message = "Use 3-20 lowercase letters, numbers, or hyphens, starting with a letter."
  }
}

variable "aws_region" {
  description = "AWS region for the stack."
  type        = string
  default     = "ap-south-1"
}

variable "instance_type" {
  description = "Single x86_64 EC2 host size. Confirm current Free Tier eligibility in the EC2 console."
  type        = string
  default     = "t3.small"
}

variable "my_ip" {
  description = "Your public IPv4 address in CIDR form, for example 203.0.113.10/32."
  type        = string
  validation {
    condition     = can(regex("^([0-9]{1,3}\\.){3}[0-9]{1,3}/32$", var.my_ip)) && can(cidrhost(var.my_ip, 0)) && try(tonumber(split("/", var.my_ip)[1]) == 32, false)
    error_message = "my_ip must be a single public IPv4 address with /32."
  }
}

variable "notification_email" {
  description = "Email address for pipeline and budget alerts. Confirm the SNS subscription after apply."
  type        = string
  validation {
    condition     = can(regex("^[^ @]+@[^ @]+\\.[^ @]+$", var.notification_email))
    error_message = "Enter a valid notification email address."
  }
}

variable "budget_limit_usd" {
  description = "Monthly cost budget; email alerts are sent at 50% and 80%."
  type        = number
  default     = 5
  validation {
    condition     = var.budget_limit_usd > 0
    error_message = "The budget must be greater than zero."
  }
}

variable "db_password" {
  description = "A unique database password stored in SSM SecureString. Keep terraform.tfstate private."
  type        = string
  sensitive   = true
  validation {
    condition     = length(var.db_password) >= 16 && can(regex("^[A-Za-z0-9!#%&()*+,.:;<=>?@^_{}~-]+$", var.db_password))
    error_message = "Use at least 16 characters from the allowed set; avoid quotes, backslashes, spaces, and dollar signs."
  }
}

variable "enable_ssh" {
  description = "Open SSH from my_ip and attach ssh_key_name. Session Manager is the default access method."
  type        = bool
  default     = false
}

variable "ssh_key_name" {
  description = "Existing EC2 key pair name; only used when enable_ssh is true."
  type        = string
  default     = ""
}

