#!/bin/bash
# EC2 user_data: installs Nginx and creates a custom web page.
# Runs ONCE, as root, on first boot (via cloud-init).
# Rendered by Terraform templatefile():
#   ${project_name}  -> filled in by Terraform
#   $${VAR}          -> becomes a normal Bash variable

set -euo pipefail
exec > >(tee -a /var/log/user-data.log) 2>&1

echo "==> [1/5] Updating packages"
dnf update -y

echo "==> [2/5] Installing Nginx"
dnf install -y nginx

echo "==> [3/5] Reading instance details from metadata (IMDSv2)"
TOKEN=$(curl -s -X PUT "http://169.254.169.254/latest/api/token" \
  -H "X-aws-ec2-metadata-token-ttl-seconds: 300")
INSTANCE_ID=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" \
  http://169.254.169.254/latest/meta-data/instance-id)
AZ=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" \
  http://169.254.169.254/latest/meta-data/placement/availability-zone)
PRIVATE_IP=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" \
  http://169.254.169.254/latest/meta-data/local-ipv4)

echo "==> [4/5] Writing the web page"
cat > /usr/share/nginx/html/index.html <<EOF
<!DOCTYPE html>
<html>
<head>
  <title>Capstone Project 1</title>
  <style>
    body { font-family: Arial, sans-serif; background: #0f172a; color: #e2e8f0;
           display: flex; justify-content: center; align-items: center; height: 100vh; margin: 0; }
    .card { background: #1e293b; padding: 40px; border-radius: 12px; }
    h1 { color: #38bdf8; }
    td { padding: 6px 20px 6px 0; }
  </style>
</head>
<body>
  <div class="card">
    <h1>Hello from Terraform!</h1>
    <p>This server was created with Terraform and configured by a Bash user_data script.</p>
    <table>
      <tr><td>Project</td><td>${project_name}</td></tr>
      <tr><td>Instance ID</td><td>$${INSTANCE_ID}</td></tr>
      <tr><td>Availability Zone</td><td>$${AZ}</td></tr>
      <tr><td>Private IP</td><td>$${PRIVATE_IP}</td></tr>
    </table>
  </div>
</body>
</html>
EOF

echo "==> [5/5] Starting Nginx"
systemctl enable --now nginx

echo "==> Done!"