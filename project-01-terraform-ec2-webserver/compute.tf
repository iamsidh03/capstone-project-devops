# ---------- 2a. Data source: latest Amazon Linux 2023 AMI ----------
data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# ---------- 2b. Key pair: upload my public key to AWS ----------
resource "aws_key_pair" "deployer" {
  key_name   = "capstone-p01-key"
  public_key = file(pathexpand("~/.ssh/capstone-p01.pub"))
}

# ---------- 2c. The EC2 instance ----------
resource "aws_instance" "web" {
  ami                    = data.aws_ssm_parameter.al2023_ami.value
  instance_type          = "t3.micro"
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.web.id]
  key_name               = aws_key_pair.deployer.key_name
  user_data = templatefile("${path.module}/scripts/install_nginx.sh", { # NEW
    project_name = "capstone-p01"                                       # NEW
  })                                                                    # NEW
  user_data_replace_on_change = true                                    # NEW

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    volume_size = 8
    volume_type = "gp3"
    encrypted   = true
  }

  tags = {
    Name = "capstone-p01-web-server"
  }
}


