resource "aws_iam_instance_profile" "app" {
  name = "${var.project_name}-ec2-profile"
  role = aws_iam_role.ec2.name
}

resource "aws_instance" "app" {
  ami                         = data.aws_ami.amazon_linux_2023.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.app.id]
  iam_instance_profile        = aws_iam_instance_profile.app.name
  associate_public_ip_address = true
  key_name                    = var.enable_ssh ? var.ssh_key_name : null
  user_data                   = templatefile("${path.module}/user_data.sh.tftpl", { region = var.aws_region, project_name = var.project_name })
  user_data_replace_on_change = true
  monitoring                  = false

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }

  root_block_device {
    volume_size           = 30
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
    tags                  = { Name = "${var.project_name}-root" }
  }

  lifecycle {
    precondition {
      condition     = !var.enable_ssh || length(trimspace(var.ssh_key_name)) > 0
      error_message = "When enable_ssh is true, set ssh_key_name to an existing EC2 key pair."
    }
  }

  depends_on = [
    aws_iam_role_policy.ec2_runtime,
    aws_iam_role_policy_attachment.ec2_ssm
  ]

  tags = {
    Name    = "${var.project_name}-ec2"
    Project = var.project_name
  }
}
