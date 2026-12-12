# ---------------------------------------------------------------
# Instance EC2 surveillée : nginx + CloudWatch Agent + SSM Agent
# ---------------------------------------------------------------

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

# Seul le port 80 est ouvert : pas de SSH, l'accès se fait via SSM Session Manager
resource "aws_security_group" "web" {
  name        = "${var.project}-web-sg"
  description = "HTTP uniquement - acces admin via SSM"

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "web" {
  ami                    = data.aws_ami.al2023.id
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.web.id]

  # Learner Lab : profil existant qui autorise CloudWatch + SSM
  iam_instance_profile = "LabInstanceProfile"

  user_data                   = file("${path.module}/user_data.sh")
  user_data_replace_on_change = true

  # Évite les frais de crédits CPU pendant le scénario "CPU saturé"
  credit_specification {
    cpu_credits = "standard"
  }

  root_block_device {
    volume_size = 8
    volume_type = "gp3"
  }

  tags = {
    Name = "${var.project}-web"
  }

  # Les log groups doivent exister avant que l'agent n'y écrive
  depends_on = [
    aws_cloudwatch_log_group.history,
    aws_cloudwatch_log_group.nginx,
  ]
}
