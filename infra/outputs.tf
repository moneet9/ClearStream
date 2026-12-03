output "ecr_repository_url" {
  description = "Private repository URL used by the build and EC2 host."
  value       = aws_ecr_repository.app.repository_url
}

output "pipeline_name" {
  description = "The single CodePipeline name."
  value       = aws_codepipeline.main.name
}

output "codecommit_clone_url" {
  description = "HTTPS clone URL for the newly created CodeCommit repository."
  value       = aws_codecommit_repository.source.clone_url_http
}

output "ec2_public_ip" {
  description = "Public IP for the one EC2 instance."
  value       = aws_instance.app.public_ip
}

output "ec2_instance_id" {
  description = "Instance ID for Session Manager, stop/start, and deployment diagnostics."
  value       = aws_instance.app.id
}

output "ec2_public_dns" {
  description = "Public DNS for the one EC2 instance."
  value       = aws_instance.app.public_dns
}

output "dashboard_url" {
  description = "Dashboard URL; accessible only from my_ip on port 8080."
  value       = "http://${aws_instance.app.public_ip}:8080"
}

output "artifact_bucket_name" {
  description = "Short-lived private CodePipeline artifact and CodeBuild cache bucket."
  value       = aws_s3_bucket.artifacts.bucket
}

output "checkpoint_bucket_name" {
  description = "Versioned private checkpoint bucket."
  value       = aws_s3_bucket.checkpoints.bucket
}
