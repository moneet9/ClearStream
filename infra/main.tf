resource "random_id" "suffix" {
  byte_length = 3
}

locals {
  name   = var.project_name
  suffix = random_id.suffix.hex
  tags = {
    Project     = var.project_name
    ManagedBy   = "Terraform"
    Environment = "demo"
  }
  artifact_bucket_name   = "${var.project_name}-artifacts-${data.aws_caller_identity.current.account_id}-${local.suffix}"
  checkpoint_bucket_name = "${var.project_name}-checkpoints-${data.aws_caller_identity.current.account_id}-${local.suffix}"
}

resource "aws_s3_bucket" "artifacts" {
  bucket        = local.artifact_bucket_name
  force_destroy = true
}
resource "aws_s3_bucket" "checkpoints" {
  bucket        = local.checkpoint_bucket_name
  force_destroy = true
}
resource "aws_s3_bucket_versioning" "artifacts" {
  bucket = aws_s3_bucket.artifacts.id
  versioning_configuration {
    status = "Enabled"
  }
}
resource "aws_s3_bucket_versioning" "checkpoints" {
  bucket = aws_s3_bucket.checkpoints.id
  versioning_configuration {
    status = "Enabled"
  }
}
resource "aws_s3_bucket_server_side_encryption_configuration" "artifacts" {
  bucket = aws_s3_bucket.artifacts.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}
resource "aws_s3_bucket_server_side_encryption_configuration" "checkpoints" {
  bucket = aws_s3_bucket.checkpoints.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}
resource "aws_s3_bucket_public_access_block" "artifacts" {
  bucket                  = aws_s3_bucket.artifacts.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
resource "aws_s3_bucket_public_access_block" "checkpoints" {
  bucket                  = aws_s3_bucket.checkpoints.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
resource "aws_s3_bucket_lifecycle_configuration" "artifacts" {
  bucket = aws_s3_bucket.artifacts.id
  rule {
    id = "expire-build-and-artifact-objects"
    filter {}
    status = "Enabled"
    expiration {
      days = 7
    }
    noncurrent_version_expiration {
      noncurrent_days = 7
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 2
    }
  }
}
resource "aws_s3_bucket_lifecycle_configuration" "checkpoints" {
  bucket = aws_s3_bucket.checkpoints.id
  rule {
    id = "expire-old-checkpoint-versions"
    filter {}
    status = "Enabled"
    expiration {
      days = 7
    }
    noncurrent_version_expiration {
      noncurrent_days = 7
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 2
    }
  }
}

resource "aws_ecr_repository" "app" {
  name                 = var.project_name
  image_tag_mutability = "MUTABLE"
  force_delete         = true
  image_scanning_configuration {
    scan_on_push = true
  }
}
resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep only the three most recent images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 3
      }
      action = { type = "expire" }
    }]
  })
}

resource "aws_codecommit_repository" "source" {
  repository_name = var.project_name
  description     = "ClearStream exactly-once trade-event pipeline"
}

resource "aws_ssm_parameter" "db_password" {
  name        = "/${var.project_name}/db/password"
  description = "PostgreSQL password for the ClearStream demo."
  type        = "SecureString"
  tier        = "Standard"
  value       = var.db_password
}
resource "aws_ssm_parameter" "db_user" {
  name        = "/${var.project_name}/config/db-user"
  description = "PostgreSQL user name."
  type        = "String"
  tier        = "Standard"
  value       = "clearstream"
}
resource "aws_ssm_parameter" "spring_profile" {
  name        = "/${var.project_name}/config/spring-profile"
  description = "Spring profile used on the EC2 demo host."
  type        = "String"
  tier        = "Standard"
  value       = "aws"
}
resource "aws_ssm_parameter" "aws_region" {
  name        = "/${var.project_name}/config/aws-region"
  description = "Region used by the application SDK."
  type        = "String"
  tier        = "Standard"
  value       = var.aws_region
}
resource "aws_ssm_parameter" "checkpoint_bucket" {
  name        = "/${var.project_name}/checkpoint/bucket"
  description = "Private versioned S3 checkpoint bucket name."
  type        = "String"
  tier        = "Standard"
  value       = aws_s3_bucket.checkpoints.bucket
}

resource "aws_codedeploy_app" "app" {
  name             = var.project_name
  compute_platform = "Server"
}
resource "aws_codedeploy_deployment_group" "ec2" {
  app_name               = aws_codedeploy_app.app.name
  deployment_group_name  = "${var.project_name}-ec2"
  service_role_arn       = aws_iam_role.codedeploy.arn
  deployment_config_name = "CodeDeployDefault.OneAtATime"
  deployment_style {
    deployment_type   = "IN_PLACE"
    deployment_option = "WITHOUT_TRAFFIC_CONTROL"
  }
  ec2_tag_set {
    ec2_tag_filter {
      key   = "Project"
      type  = "KEY_AND_VALUE"
      value = var.project_name
    }
  }
  auto_rollback_configuration {
    enabled = true
    events  = ["DEPLOYMENT_FAILURE", "DEPLOYMENT_STOP_ON_ALARM"]
  }
  alarm_configuration {
    alarms                    = [aws_cloudwatch_metric_alarm.cpu_high.alarm_name, aws_cloudwatch_metric_alarm.instance_status.alarm_name]
    enabled                   = true
    ignore_poll_alarm_failure = true
  }
  depends_on = [aws_iam_role_policy.codedeploy_service]
}
