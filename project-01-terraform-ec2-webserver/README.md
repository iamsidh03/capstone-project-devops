# Project 1: Deploy a Linux EC2 Web Server using Terraform

![Terraform](https://img.shields.io/badge/Terraform-IaC-7B42BC?logo=terraform)
![AWS](https://img.shields.io/badge/AWS-VPC%20%7C%20EC2-FF9900?logo=amazonaws)
![Nginx](https://img.shields.io/badge/Nginx-Web%20Server-009639?logo=nginx)
![Bash](https://img.shields.io/badge/Bash-user__data-4EAA25?logo=gnubash)

## Goal

Create a public web server on AWS using **Infrastructure as Code (IaC)**.
Terraform builds the whole network and the server from code. A Bash script installs and configures Nginx automatically on first boot, so nobody has to log in and set anything up by hand.

## Result
<img width="1902" height="962" alt="Screenshot 2026-12-16 022712" src="https://github.com/user-attachments/assets/b2c82efb-8534-4255-a1b7-8a798777fc1d" />

![Webpage served by Nginx on EC2](<img width="1902" height="962" alt="Screenshot 2026-12-16 022712" src="https://github.com/user-attachments/assets/2b364c82-15af-492d-8337-52b1907b0ac7" />
)

```
$ curl -I http://<public-ip>
HTTP/1.1 200 OK
Server: nginx/1.30.8
Content-Type: text/html
```

---

## Architecture

```
                    Internet
                       │
                       ▼
            ┌─────────────────────┐
            │  Internet Gateway   │   door between the VPC and the internet
            └──────────┬──────────┘
┌──────────────────────┼──────────────────── VPC 10.0.0.0/16 ──────┐
│                      ▼                                            │
│      Route table:  10.0.0.0/16 → local                            │
│                    0.0.0.0/0   → Internet Gateway                 │
│                      │                                            │
│   ┌──────────────────┼──── Public subnet 10.0.1.0/24 (ap-south-1a)┐
│   │                  ▼                                         │  │
│   │      Security Group:  80  ← 0.0.0.0/0  (HTTP, everyone)    │  │
│   │                       22  ← my IP /32  (SSH, only me)      │  │
│   │                  │                                         │  │
│   │                  ▼                                         │  │
│   │      EC2 t3.micro · Amazon Linux 2023 · Nginx              │  │
│   └────────────────────────────────────────────────────────────┘  │
└───────────────────────────────────────────────────────────────────┘
```

### What gets created (11 resources)

| # | Resource | Terraform type | File |
|---|----------|----------------|------|
| 1 | VPC | `aws_vpc` | `network.tf` |
| 2 | Public subnet | `aws_subnet` | `network.tf` |
| 3 | Internet Gateway | `aws_internet_gateway` | `network.tf` |
| 4 | Route table | `aws_route_table` | `network.tf` |
| 5 | Route table association | `aws_route_table_association` | `network.tf` |
| 6 | Security group | `aws_security_group` | `security.tf` |
| 7–9 | SG rules (HTTP in, SSH in, all out) | `aws_vpc_security_group_ingress_rule` / `egress_rule` | `security.tf` |
| 10 | SSH key pair | `aws_key_pair` | `compute.tf` |
| 11 | EC2 instance | `aws_instance` | `compute.tf` |

Plus one **data source** (read-only): the latest Amazon Linux 2023 AMI ID, from AWS SSM Parameter Store.

## Files

```
project-01-terraform-ec2-webserver/
├── versions.tf              # Terraform + AWS provider version, region, default tags
├── network.tf               # VPC, subnet, Internet Gateway, route table
├── variables.tf             # Input variable: my_ip_cidr
├── terraform.tfvars         # My own values (git-ignored, not in this repo)
├── security.tf              # Security group + HTTP / SSH / egress rules
├── compute.tf               # AMI lookup, key pair, EC2 instance with user_data
├── outputs.tf               # instance_id, public_ip, ssh_command, website_url
├── .terraform.lock.hcl      # Exact provider version (committed on purpose)
├── scripts/
│   └── install_nginx.sh     # Bash boot script: installs Nginx, writes index.html
└── screenshots/
    └── 02-webpage.png
```

---

## Concepts explained

### 1. Infrastructure as Code (IaC)
IaC means describing infrastructure in **text files** instead of clicking through the AWS Console.

| Benefit | Why it matters |
|---------|----------------|
| Repeatable | The same code builds the same setup every time, for dev, staging or prod |
| Version-controlled | Every change is a Git commit that can be reviewed and rolled back |
| Self-documenting | The code shows exactly what exists |
| Disposable | `terraform destroy` removes everything, so there are no forgotten servers costing money |

### 2. Terraform
Terraform is a **declarative** IaC tool. You describe the *end state* ("there should be one VPC with this CIDR"), and Terraform works out the API calls needed to get there.

- **Imperative** (a Bash script with AWS CLI calls): "create a VPC". Run it twice and you get **two** VPCs.
- **Declarative** (Terraform): "one VPC should exist". Run it twice and you still have **one**, because Terraform sees it already exists. This is called **idempotency**.

```
 .tf files (what I want) ──▶ Terraform core ──▶ AWS provider ──▶ AWS APIs
                                   ▲                                │
                                   └──── terraform.tfstate ◀────────┘
                                         (what exists)
```

| Term | Meaning | Example here |
|------|---------|--------------|
| **Provider** | Plugin that talks to a platform's API | `hashicorp/aws` |
| **Resource** | Something Terraform creates and manages | `resource "aws_vpc" "main"` |
| **Data source** | Something Terraform only *reads* | `data "aws_ssm_parameter" "al2023_ami"` |
| **Variable** | An input value | `var.my_ip_cidr` |
| **Output** | A value printed after apply | `website_url` |
| **State** | `terraform.tfstate`, Terraform's memory that maps code to real AWS IDs | `aws_vpc.main` → `vpc-043227…` |
| **Reference** | Using one resource's attribute in another | `vpc_id = aws_vpc.main.id` |

**HCL syntax.** Almost everything is a block:
```hcl
resource "aws_vpc"  "main" {        # block type, resource type, local name
  cidr_block = "10.0.0.0/16"        # argument = value
}
```

### 3. The Terraform workflow

```bash
terraform init       # download providers, create .terraform.lock.hcl
terraform fmt        # auto-format the code
terraform validate   # check syntax (no AWS calls)
terraform plan       # preview the changes
terraform apply      # make the changes (type "yes")
terraform destroy    # delete everything this code created
```

**Reading a plan:**

| Symbol | Meaning |
|--------|---------|
| `+` | create |
| `~` | update in place (no downtime) |
| `-` | destroy |
| `-/+` | destroy and recreate. Look for `# forces replacement` |

`(known after apply)` means AWS chooses the value (an ID or IP) at creation time.

### 4. The dependency graph
Terraform works out the **order** from references. Because the subnet uses `aws_vpc.main.id`, the VPC is created first. Resources that don't depend on each other are created **in parallel**. `destroy` follows the same graph **in reverse**. The order of blocks in a file doesn't matter.

```
          aws_vpc.main
         /     |      \
   subnet     igw      security_group
      \        |            |
       \  route_table       |
        \     |             |
     association     aws_instance (needs subnet + SG + key pair)
```

### 5. Terraform state
- `terraform.tfstate` is Terraform's record of what it created.
- **Deleting it** makes Terraform forget the resources, and the next `apply` creates duplicates.
- **Never edit it by hand, and never commit it.** It can contain secrets.
- In teams, state lives in a **remote backend** (S3 with locking) so everyone shares one copy.

### 6. Provider versions and the lock file
```hcl
version = "~> 5.0"    # any 5.x, never 6.0 (major versions can break things)
```
- `.terraform.lock.hcl` records the **exact** version installed and is **committed**, so everyone uses the same one.
- Plain `terraform init` follows the lock file. `terraform init -upgrade` updates it.

### 7. VPC (Virtual Private Cloud)
Your own **isolated private network** inside AWS. Every EC2 instance lives in a subnet, and every subnet lives in a VPC. Companies don't use the default VPC; they build their own so the network is defined in code.

**CIDR notation:** `10.0.0.0/16` means the first 16 bits are fixed, leaving 2^16 = **65,536** addresses.

| CIDR | Addresses |
|------|-----------|
| /16 | 65,536 |
| /24 | 256 |
| /32 | 1 (a single IP) |

`10.x.x.x` is a **private range** (RFC 1918) that is never routed on the public internet.

`enable_dns_support` lets instances resolve domain names (needed to download packages). `enable_dns_hostnames` gives instances a public DNS name.

AWS creates a **main route table**, a **default NACL** and a **default security group** with every VPC automatically.

### 8. Subnet and Availability Zone
- A **subnet** is a slice of the VPC's IP range that lives in **one Availability Zone**.
- An **AZ** is one or more physically separate data centres in a region. Mumbai has `ap-south-1a`, `1b` and `1c`.
- `10.0.1.0/24` gives 256 addresses, of which **251 are usable**. AWS reserves 5 in every subnet: the network address, the VPC router, DNS, one for future use, and the broadcast address.
- `map_public_ip_on_launch = true` gives instances a public IP automatically.

### 9. Internet Gateway and route tables (what makes a subnet "public")
- The **Internet Gateway (IGW)** connects the VPC to the internet and translates each instance's private IP to and from its public IP. There is one per VPC.
- A **route table** tells traffic where to go. The most specific match wins:

| Destination | Target | Meaning |
|-------------|--------|---------|
| 10.0.0.0/16 | local | Traffic inside the VPC stays inside (automatic) |
| 0.0.0.0/0 | IGW | Everything else goes to the internet |

> **A subnet is "public" only because its route table has `0.0.0.0/0 → Internet Gateway`.** The name is just a label. A **private** subnet has no such route.

We create a **separate** public route table instead of editing the VPC's main one, so that new subnets are private by default.

### 10. Security Group
A **virtual firewall** attached to the instance.

| Property | Meaning |
|----------|---------|
| Default deny | Nothing gets in unless a rule allows it |
| Allow-only | No deny rules |
| **Stateful** | Replies to allowed traffic go back out automatically |

| Direction | Port | Source | Why |
|-----------|------|--------|-----|
| Inbound | 80 (HTTP) | `0.0.0.0/0` | Public website |
| Inbound | 22 (SSH) | `my IP/32` | Only I can log in; SSH is never opened to the internet |
| Outbound | All | `0.0.0.0/0` | Server can download packages |

⚠️ **Terraform gotcha:** the AWS Console adds an "allow all outbound" rule automatically, but Terraform **removes** it. Without the explicit egress rule, `dnf install nginx` fails.

We use separate rule resources (`aws_vpc_security_group_ingress_rule`), which AWS provider v5 recommends. Note that Terraform only tracks the rules it created, so a rule added by hand in the console is **not** detected as drift.

**Security Group vs Network ACL:**

| | Security Group | NACL |
|--|----------------|------|
| Level | Instance | Subnet |
| State | Stateful | Stateless |
| Rules | Allow only | Allow and deny |

### 11. EC2, AMI and key pair
- **EC2**: a virtual machine. `t3.micro` = 2 vCPU, 1 GiB RAM, **burstable** (it earns CPU credits while idle and spends them during spikes).
- **AMI**: the OS template. AMI IDs differ per region and change with every patch release, so we **look up the latest** Amazon Linux 2023 AMI from AWS's public SSM parameter instead of hard-coding one.
- **Key pair**: generated locally with `ssh-keygen`. Only the **public** key is uploaded (`aws_key_pair` with `file()`), and the private key never leaves the laptop. The private key must be `chmod 600`, otherwise SSH refuses to use it.
- **`vpc_security_group_ids = [ ... ]`** is a **list**, because an instance can have several security groups.

### 12. IMDSv2 (security hardening)
The **Instance Metadata Service** (`169.254.169.254`) tells an instance about itself, including temporary IAM credentials. IMDSv1 could be abused through **SSRF** attacks.
`http_tokens = "required"` enforces **IMDSv2**, where a session token must be requested with `PUT` first. Requests without a token get `401`.

### 13. EBS root volume
`gp3` (current general-purpose SSD), 8 GiB, `encrypted = true` (free, with no real performance cost).

### 14. user_data and cloud-init
- `user_data` is a script attached to the instance at launch.
- **cloud-init** runs it **once**, **as root**, on the **first boot**, **in the background**. That's why the site can show *connection refused* for 1–2 minutes after `terraform apply` finishes.
- `user_data_replace_on_change = true` replaces the instance when the script changes, since the script would never re-run on the existing server. This is **immutable infrastructure**: replace servers rather than patch them.

### 15. `templatefile()` and escaping
Terraform fills in placeholders before sending the script:

| In the script | Sent to EC2 | Filled in by |
|---------------|-------------|--------------|
| `${project_name}` | `capstone-p01` | Terraform, at apply |
| `$${INSTANCE_ID}` | `${INSTANCE_ID}` | Bash, at boot |
| `$TOKEN` | `$TOKEN` | Bash (Terraform only looks at `${`) |

`templatefile()` replaces `${...}` **even inside comments**. `${path.module}` means "the folder this .tf file is in".

### 16. The Bash script (`scripts/install_nginx.sh`)

| Line | Purpose |
|------|---------|
| `#!/bin/bash` | Shebang: run with Bash (must be the first line) |
| `set -euo pipefail` | Strict mode: stop on errors and undefined variables |
| `exec > >(tee -a /var/log/user-data.log) 2>&1` | Log all output and errors to a file |
| `dnf update -y` / `dnf install -y nginx` | Install packages (`-y` because nobody is there to answer prompts) |
| IMDSv2 `curl` calls | Get instance ID, AZ and private IP |
| `cat > index.html <<EOF … EOF` | Heredoc: write the web page |
| `systemctl enable --now nginx` | Start Nginx now and on every boot |

### 17. Nginx and systemd
- **Nginx** is an event-driven web server. It serves `/usr/share/nginx/html/` on port 80, and runs one **master** process plus one **worker** per CPU.
- **systemd / systemctl** manage services. `enable` creates a symlink so the service starts on boot. Before starting, systemd runs `nginx -t` to test the config.

### 18. Variables and tfvars
```hcl
# variables.tf (committed): declares the input
variable "my_ip_cidr" { type = string }

# terraform.tfvars (git-ignored): my private value
my_ip_cidr = "x.x.x.x/32"
```
Terraform loads `terraform.tfvars` automatically. Personal values stay out of GitHub.

### 19. What NOT to commit (`.gitignore`)

| File | Why |
|------|-----|
| `*.tfstate` | Resource details, may contain secrets |
| `*.tfvars` | Personal values (my IP) |
| `.terraform/` | Downloaded plugins, recreated by `init` |
| `*.pem`, private keys | Credentials |
| ✅ `.terraform.lock.hcl` | **Commit this one**: it pins provider versions |

---

## Prerequisites

| Tool | Check |
|------|-------|
| AWS account + IAM user (not root) with MFA | |
| AWS CLI v2, configured with `aws configure` | `aws sts get-caller-identity` |
| Terraform ≥ 1.5 | `terraform -version` |
| Git | `git --version` |

Credentials are read automatically from `~/.aws/credentials` and are **never** written in `.tf` files.

## How to run

```bash
# 1. Clone and enter the project
git clone <this-repo>
cd capstone-devops-project/project-01-terraform-ec2-webserver

# 2. Create an SSH key for the server
ssh-keygen -t ed25519 -f ~/.ssh/capstone-p01 -C "capstone-p01"

# 3. Set your IP (only you can SSH in)
curl ifconfig.me
echo 'my_ip_cidr = "<your-ip>/32"' > terraform.tfvars

# 4. Deploy
terraform init
terraform fmt
terraform validate
terraform plan        # expect: 11 to add
terraform apply       # type "yes"
```

Outputs:
```
instance_id = "i-0753c380d0fc8aa62"
public_ip   = "52.66.142.209"
ssh_command = "ssh -i ~/.ssh/capstone-p01 ec2-user@52.66.142.209"
website_url = "http://52.66.142.209"
```

## Testing

Wait about **2 minutes** for the boot script, then:

```bash
curl -I $(terraform output -raw website_url)    # expect: HTTP/1.1 200 OK, Server: nginx
```
Or open the `website_url` in a browser. Use **http://**, not https.

**On the server** (`$(terraform output -raw ssh_command)`):
```bash
cloud-init status                        # status: done
sudo cat /var/log/user-data.log          # boot script log
systemctl status nginx                   # active (running)
curl -s localhost | head                 # the page from inside
```

### Debugging checklist

| Symptom | Meaning | Check |
|---------|---------|-------|
| **Connection refused** | Packet reached the server, but **nothing is listening** | Is Nginx running? Is the script finished? |
| **Connection timed out** | Packet was **dropped** on the way | Security group, route table, NACL |
| Default Nginx page | Script still running or failed | `/var/log/user-data.log`, `/var/log/cloud-init-output.log` |
| `curl localhost` works on the server but not in the browser | Network problem, not Nginx | Security group port 80, route to IGW |
| SSH times out | My IP changed | Update `my_ip_cidr` and run `terraform apply` |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` | Instance was replaced and reused an IP | `ssh-keygen -R <ip>` |

## Clean up

```bash
terraform destroy     # type "yes". Deletes all 11 resources in reverse dependency order.
```
The whole setup can be rebuilt in about 2 minutes with `terraform apply`.

---

## Problems I hit and how I fixed them

| Problem | Cause | Fix / lesson |
|---------|-------|--------------|
| `Error: Missing required provider` | Ran `validate` before `terraform init` | Always `init` first |
| `validate` said "Success" but `plan` said "No configuration files" | Ran it from the repo root, which has no `.tf` files | Terraform only reads `.tf` files in the **current** folder |
| `Inconsistent dependency lock file` (6.75.0 vs `~> 5.0`) | Ran `init` before adding the version constraint, so it locked the newest version | `terraform init -upgrade` rewrites the lock file |
| AWS CLI warning: credentials file accessible by other users | `~/.aws/credentials` had `777` permissions | `chmod 600`: only the owner should read secrets |
| `git: command not found` / log files "missing" | Ran commands on the wrong machine (laptop vs EC2) | **Read the prompt**: `siddh@Siddharth` = laptop, `ec2-user@ip-10-0-1-x` = server |

## Key takeaways

- A subnet is public because of its **route to an Internet Gateway**, not its name.
- Security groups are **stateful** and **deny inbound by default**. Never open SSH to `0.0.0.0/0`.
- Always **read the plan** and look for `# forces replacement`.
- **State** is Terraform's memory. Protect it and never commit it.
- Never hard-code AMI IDs; use a **data source**.
- `user_data` runs **once** on first boot. Changing it means replacing the server.
- *Connection refused* points to the application; *timed out* points to the network.

## Possible improvements (production)

- Replace hard-coded values with variables and `locals`, with validation rules
- Remote state in **S3** with locking
- Reusable **modules** and separate **dev / prod** environments
- **SSM Session Manager** instead of SSH (no port 22 at all)
- **Application Load Balancer** + **Auto Scaling Group** across multiple AZs
- **HTTPS** with ACM certificates and a Route 53 domain
- Run `terraform plan` automatically in **CI/CD** (GitHub Actions)
