data "aws_iam_policy_document" "ec2_trust" {
  statement {
    # Only EC2 instances may assume the runtime instance-profile role.
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ec2" {
  name               = "${var.project_name}-ec2-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_trust.json
}

resource "aws_iam_role_policy_attachment" "ec2_ssm" {
  role       = aws_iam_role.ec2.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "ec2_runtime" {
  name = "${var.project_name}-runtime-access"
  role = aws_iam_role.ec2.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # The deployment agent reads pipeline bundles only from this private artifact bucket.
      { Sid = "ReadDeploymentArtifacts", Effect = "Allow", Action = ["s3:GetObject", "s3:GetObjectVersion", "s3:ListBucket"], Resource = [aws_s3_bucket.artifacts.arn, "${aws_s3_bucket.artifacts.arn}/*"] },
      # The application reads and writes snapshots only in its own checkpoint bucket.
      { Sid = "CheckpointState", Effect = "Allow", Action = ["s3:GetObject", "s3:PutObject", "s3:ListBucket"], Resource = [aws_s3_bucket.checkpoints.arn, "${aws_s3_bucket.checkpoints.arn}/*"] },
      # The host pulls images from its single private repository; ECR auth is account-scoped.
      { Sid = "EcrAuthentication", Effect = "Allow", Action = ["ecr:GetAuthorizationToken"], Resource = "*" },
      { Sid = "PullClearStreamImage", Effect = "Allow", Action = ["ecr:BatchCheckLayerAvailability", "ecr:GetDownloadUrlForLayer", "ecr:BatchGetImage"], Resource = aws_ecr_repository.app.arn },
      # Deployment reads the password and non-secret configuration parameters by exact ARN.
      { Sid = "ReadClearStreamParameters", Effect = "Allow", Action = ["ssm:GetParameter"], Resource = [aws_ssm_parameter.db_password.arn, aws_ssm_parameter.db_user.arn, aws_ssm_parameter.spring_profile.arn, aws_ssm_parameter.aws_region.arn, aws_ssm_parameter.checkpoint_bucket.arn] },
      # SecureString decryption is allowed only through regional SSM for the database parameter.
      { Sid = "DecryptDatabasePassword", Effect = "Allow", Action = ["kms:Decrypt"], Resource = "*", Condition = { StringEquals = { "kms:ViaService" = "ssm.${var.aws_region}.amazonaws.com", "kms:EncryptionContext:PARAMETER_ARN" = "arn:${data.aws_partition.current.partition}:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:parameter/${var.project_name}/db/password" } } },
      # Docker's awslogs driver writes service output into the one retained log group.
      { Sid = "WriteContainerLogs", Effect = "Allow", Action = ["logs:CreateLogStream", "logs:PutLogEvents"], Resource = "${aws_cloudwatch_log_group.ec2.arn}:*" },
      # The EC2 CodeDeploy agent polls and acknowledges in-place deployment lifecycle hooks.
      { Sid = "CodeDeployAgentCommands", Effect = "Allow", Action = ["codedeploy-commands-secure:GetDeploymentSpecification", "codedeploy-commands-secure:PollHostCommand", "codedeploy-commands-secure:PutHostCommandAcknowledgement", "codedeploy-commands-secure:PutHostCommandComplete"], Resource = "*" }
    ]
  })
}

data "aws_iam_policy_document" "codebuild_trust" {
  statement {
    # Only CodeBuild may assume this build role.
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["codebuild.amazonaws.com"]
    }
  }
}
resource "aws_iam_role" "codebuild" {
  name               = "${var.project_name}-codebuild-role"
  assume_role_policy = data.aws_iam_policy_document.codebuild_trust.json
}
resource "aws_iam_role_policy" "codebuild" {
  name = "${var.project_name}-build-access"
  role = aws_iam_role.codebuild.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # CodeBuild writes build logs to its dedicated log group.
      { Sid = "BuildLogs", Effect = "Allow", Action = ["logs:CreateLogStream", "logs:PutLogEvents"], Resource = "${aws_cloudwatch_log_group.codebuild.arn}:*" },
      # The build reads source and writes its one deployment artifact and Maven cache.
      { Sid = "PipelineArtifactBucket", Effect = "Allow", Action = ["s3:GetBucketLocation", "s3:GetBucketVersioning", "s3:ListBucket"], Resource = aws_s3_bucket.artifacts.arn },
      { Sid = "PipelineArtifactObjects", Effect = "Allow", Action = ["s3:GetObject", "s3:GetObjectVersion", "s3:PutObject", "s3:AbortMultipartUpload"], Resource = "${aws_s3_bucket.artifacts.arn}/*" },
      # The build pushes only to the ClearStream ECR repository; login token is account scoped.
      { Sid = "EcrAuthentication", Effect = "Allow", Action = ["ecr:GetAuthorizationToken"], Resource = "*" },
      { Sid = "PushClearStreamImage", Effect = "Allow", Action = ["ecr:BatchCheckLayerAvailability", "ecr:CompleteLayerUpload", "ecr:InitiateLayerUpload", "ecr:PutImage", "ecr:UploadLayerPart"], Resource = aws_ecr_repository.app.arn },
      # BuildSpec resolves the current AWS account ID to construct the regional ECR URI.
      { Sid = "ReadAccountId", Effect = "Allow", Action = ["sts:GetCallerIdentity"], Resource = "*" },
      # Build artifacts use the account's AWS-managed S3 key, only through S3 and this bucket.
      { Sid = "EncryptBuildArtifacts", Effect = "Allow", Action = ["kms:Decrypt", "kms:Encrypt", "kms:GenerateDataKey*", "kms:ReEncrypt*", "kms:DescribeKey"], Resource = "*", Condition = { StringEquals = { "kms:ViaService" = "s3.${var.aws_region}.amazonaws.com" }, StringLike = { "kms:EncryptionContext:aws:s3:arn" = "${aws_s3_bucket.artifacts.arn}/*" } } }
    ]
  })
}

data "aws_iam_policy_document" "pipeline_trust" {
  statement {
    # Only CodePipeline may assume the pipeline orchestration role.
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["codepipeline.amazonaws.com"]
    }
  }
}
resource "aws_iam_role" "pipeline" {
  name               = "${var.project_name}-pipeline-role"
  assume_role_policy = data.aws_iam_policy_document.pipeline_trust.json
}
resource "aws_iam_role_policy" "pipeline" {
  name = "${var.project_name}-pipeline-actions"
  role = aws_iam_role.pipeline.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # The source stage fetches history and archives only from this CodeCommit repository.
      { Sid = "ReadSourceRepository", Effect = "Allow", Action = ["codecommit:GetBranch", "codecommit:GetCommit", "codecommit:GetRepository", "codecommit:GetUploadArchiveStatus", "codecommit:UploadArchive", "codecommit:CancelUploadArchive"], Resource = aws_codecommit_repository.source.arn },
      # Pipeline source/build/deploy artifacts and multipart uploads stay in the private bucket.
      { Sid = "ArtifactBucketMetadata", Effect = "Allow", Action = ["s3:GetBucketLocation", "s3:GetBucketVersioning", "s3:ListBucket"], Resource = aws_s3_bucket.artifacts.arn },
      { Sid = "PipelineArtifacts", Effect = "Allow", Action = ["s3:GetObject", "s3:GetObjectVersion", "s3:PutObject", "s3:PutObjectAcl", "s3:AbortMultipartUpload"], Resource = "${aws_s3_bucket.artifacts.arn}/*" },
      # CodePipeline invokes only the configured build project.
      { Sid = "InvokeBuildProject", Effect = "Allow", Action = ["codebuild:StartBuild", "codebuild:BatchGetBuilds"], Resource = aws_codebuild_project.app.arn },
      # The deploy action manages deployments for only this app and deployment group.
      { Sid = "DeployClearStream", Effect = "Allow", Action = ["codedeploy:CreateDeployment", "codedeploy:GetApplication", "codedeploy:GetApplicationRevision", "codedeploy:GetDeployment", "codedeploy:GetDeploymentConfig", "codedeploy:GetDeploymentGroup", "codedeploy:RegisterApplicationRevision"], Resource = [aws_codedeploy_app.app.arn, aws_codedeploy_deployment_group.ec2.arn, "arn:${data.aws_partition.current.partition}:codedeploy:${var.aws_region}:${data.aws_caller_identity.current.account_id}:deploymentconfig:CodeDeployDefault.OneAtATime", "arn:${data.aws_partition.current.partition}:codedeploy:${var.aws_region}:${data.aws_caller_identity.current.account_id}:deployment:*"] },
      # CodePipeline passes only the build service role to the CodeBuild service.
      { Sid = "PassBuildRole", Effect = "Allow", Action = ["iam:PassRole"], Resource = aws_iam_role.codebuild.arn, Condition = { StringEquals = { "iam:PassedToService" = "codebuild.amazonaws.com" } } },
      # CodePipeline encrypts artifact objects with the AWS-managed S3 key via this one bucket.
      { Sid = "EncryptPipelineArtifacts", Effect = "Allow", Action = ["kms:Decrypt", "kms:Encrypt", "kms:GenerateDataKey*", "kms:ReEncrypt*", "kms:DescribeKey"], Resource = "*", Condition = { StringEquals = { "kms:ViaService" = "s3.${var.aws_region}.amazonaws.com" }, StringLike = { "kms:EncryptionContext:aws:s3:arn" = "${aws_s3_bucket.artifacts.arn}/*" } } }
    ]
  })
}

data "aws_iam_policy_document" "codedeploy_trust" {
  statement {
    # CodeDeploy assumes this service role to discover tagged EC2 deployment targets.
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["codedeploy.amazonaws.com"]
    }
  }
}
resource "aws_iam_role" "codedeploy" {
  name               = "${var.project_name}-codedeploy-role"
  assume_role_policy = data.aws_iam_policy_document.codedeploy_trust.json
}
resource "aws_iam_role_policy" "codedeploy_service" {
  name = "${var.project_name}-codedeploy-target-access"
  role = aws_iam_role.codedeploy.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # CodeDeploy discovers targets using EC2 IDs and tags; these APIs do not support resource ARNs.
      { Sid = "DiscoverEc2Targets", Effect = "Allow", Action = ["ec2:DescribeInstances", "ec2:DescribeInstanceStatus", "ec2:DescribeTags", "tag:GetResources"], Resource = "*" },
      # The service reads only the artifact bucket used by this pipeline.
      { Sid = "ReadDeploymentBundle", Effect = "Allow", Action = ["s3:GetObject", "s3:GetObjectVersion", "s3:ListBucket"], Resource = [aws_s3_bucket.artifacts.arn, "${aws_s3_bucket.artifacts.arn}/*"] }
    ]
  })
}

data "aws_iam_policy_document" "events_trust" {
  statement {
    # EventBridge uses this narrow role only to start the one pipeline on source changes.
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["events.amazonaws.com"]
    }
  }
}
resource "aws_iam_role" "source_events" {
  name               = "${var.project_name}-source-events-role"
  assume_role_policy = data.aws_iam_policy_document.events_trust.json
}
resource "aws_iam_role_policy" "source_events" {
  name = "${var.project_name}-start-pipeline"
  role = aws_iam_role.source_events.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Repository update events may start only this pipeline.
      { Sid = "StartPipeline", Effect = "Allow", Action = ["codepipeline:StartPipelineExecution"], Resource = aws_codepipeline.main.arn }
    ]
  })
}
