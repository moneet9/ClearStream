resource "aws_cloudwatch_log_group" "codebuild" {
  name              = "/aws/codebuild/${var.project_name}"
  retention_in_days = 7
}

resource "aws_codebuild_project" "app" {
  name          = var.project_name
  description   = "Unit tests, web build, AMD64 image build and ECR publish."
  service_role  = aws_iam_role.codebuild.arn
  build_timeout = 30
  queued_timeout = 30

  artifacts {
    type = "CODEPIPELINE"
  }
  cache {
    type     = "S3"
    location = "${aws_s3_bucket.artifacts.bucket}/maven-cache"
  }
  environment {
    compute_type                = "BUILD_GENERAL1_SMALL"
    image                       = "aws/codebuild/standard:7.0"
    type                        = "LINUX_CONTAINER"
    image_pull_credentials_type = "CODEBUILD"
    privileged_mode             = true
    environment_variable {
      name  = "ECR_REPOSITORY"
      value = aws_ecr_repository.app.name
    }
    environment_variable {
      name  = "CLEARSTREAM_PARAMETER_PREFIX"
      value = "/${var.project_name}"
    }
    environment_variable {
      name  = "CLEARSTREAM_LOG_GROUP"
      value = "/${var.project_name}/containers"
    }
  }
  logs_config {
    cloudwatch_logs {
      status     = "ENABLED"
      group_name = aws_cloudwatch_log_group.codebuild.name
    }
  }
  source {
    type      = "CODEPIPELINE"
    buildspec = "buildspec.yml"
  }
  depends_on = [aws_iam_role_policy.codebuild]
}

resource "aws_codepipeline" "main" {
  name           = var.project_name
  role_arn       = aws_iam_role.pipeline.arn
  pipeline_type  = "V1"

  artifact_store {
    location = aws_s3_bucket.artifacts.bucket
    type     = "S3"
  }

  stage {
    name = "Source"
    action {
      name             = "Source"
      category         = "Source"
      owner            = "AWS"
      provider         = "CodeCommit"
      version          = "1"
      output_artifacts = ["SourceArtifact"]
      configuration = {
        RepositoryName       = aws_codecommit_repository.source.repository_name
        BranchName           = "main"
        PollForSourceChanges = "false"
      }
    }
  }
  stage {
    name = "Build"
    action {
      name             = "BuildAndPush"
      category         = "Build"
      owner            = "AWS"
      provider         = "CodeBuild"
      version          = "1"
      input_artifacts  = ["SourceArtifact"]
      output_artifacts = ["DeployArtifact"]
      configuration = {
        ProjectName = aws_codebuild_project.app.name
      }
    }
  }
  stage {
    name = "Deploy"
    action {
      name            = "DeployToEC2"
      category        = "Deploy"
      owner           = "AWS"
      provider        = "CodeDeployToEC2"
      version         = "1"
      input_artifacts = ["DeployArtifact"]
      configuration = {
        ApplicationName                = aws_codedeploy_app.app.name
        DeploymentGroupName            = aws_codedeploy_deployment_group.ec2.deployment_group_name
        CodeDeployOutputArtifactFormat = "CODE_ZIP"
      }
    }
  }

  depends_on = [aws_iam_role_policy.pipeline]
}
