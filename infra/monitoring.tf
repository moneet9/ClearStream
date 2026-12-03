resource "aws_cloudwatch_log_group" "ec2" {
  name              = "/${var.project_name}/containers"
  retention_in_days = 7
}

# Basic EC2 metrics are used; detailed monitoring is disabled on the instance.
resource "aws_cloudwatch_metric_alarm" "cpu_high" {
  alarm_name          = "${var.project_name}-cpu-high"
  alarm_description   = "The demo EC2 CPU has stayed above 85% for ten minutes."
  namespace           = "AWS/EC2"
  metric_name         = "CPUUtilization"
  statistic           = "Average"
  period              = 300
  evaluation_periods  = 2
  threshold           = 85
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  dimensions          = { InstanceId = aws_instance.app.id }
}

resource "aws_cloudwatch_metric_alarm" "instance_status" {
  alarm_name          = "${var.project_name}-instance-status"
  alarm_description   = "The demo EC2 instance has reported a failed system or instance status check."
  namespace           = "AWS/EC2"
  metric_name         = "StatusCheckFailed"
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 1
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  dimensions          = { InstanceId = aws_instance.app.id }
}

resource "aws_sns_topic" "pipeline" {
  name = "${var.project_name}-pipeline-alerts"
}
resource "aws_sns_topic_subscription" "pipeline_email" {
  topic_arn = aws_sns_topic.pipeline.arn
  protocol  = "email"
  endpoint  = var.notification_email
}

resource "aws_cloudwatch_event_rule" "codecommit_source" {
  name        = "${var.project_name}-main-source-updated"
  description = "Start the pipeline when the main CodeCommit branch changes."
  event_pattern = jsonencode({
    source        = ["aws.codecommit"]
    detail-type   = ["CodeCommit Repository State Change"]
    resources     = [aws_codecommit_repository.source.arn]
    detail = {
      event         = ["referenceCreated", "referenceUpdated"]
      referenceType = ["branch"]
      referenceName = ["main"]
    }
  })
}
resource "aws_cloudwatch_event_target" "source_pipeline" {
  rule     = aws_cloudwatch_event_rule.codecommit_source.name
  arn      = aws_codepipeline.main.arn
  role_arn = aws_iam_role.source_events.arn
}
resource "aws_cloudwatch_event_rule" "pipeline_state" {
  name        = "${var.project_name}-pipeline-state"
  description = "Email pipeline success and failure notifications."
  event_pattern = jsonencode({
    source        = ["aws.codepipeline"]
    detail-type   = ["CodePipeline Pipeline Execution State Change"]
    detail = {
      pipeline = [aws_codepipeline.main.name]
      state    = ["SUCCEEDED", "FAILED", "CANCELED"]
    }
  })
}
resource "aws_cloudwatch_event_target" "pipeline_email" {
  rule = aws_cloudwatch_event_rule.pipeline_state.name
  arn  = aws_sns_topic.pipeline.arn
}
resource "aws_sns_topic_policy" "pipeline_events" {
  arn = aws_sns_topic.pipeline.arn
  policy = jsonencode({
    Version = "2012-10-17"
    # Allow the matching EventBridge rule, and no other principal, to send pipeline state notifications.
    Statement = [{
      Sid       = "AllowOnlyThisPipelineEventRule"
      Effect    = "Allow"
      Principal = { Service = "events.amazonaws.com" }
      Action    = "sns:Publish"
      Resource  = aws_sns_topic.pipeline.arn
      Condition = { ArnEquals = { "aws:SourceArn" = aws_cloudwatch_event_rule.pipeline_state.arn } }
    }]
  })
}

resource "aws_budgets_budget" "monthly" {
  name         = "${var.project_name}-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.budget_limit_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 50
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.notification_email]
  }
  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.notification_email]
  }
}
