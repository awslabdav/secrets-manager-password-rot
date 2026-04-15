# AWS Secrets Manager with RDS MySQL - Terraform

This project deploys a secure MySQL database on AWS with automatic password rotation using AWS Secrets Manager, all provisioned with Terraform.

## Architecture

```
┌─────────────────────────────────────────────────────┐
│                    VPC (10.0.0.0/16)                │
│                                                     │
│  ┌──────────────────┐      ┌─────────────────────┐  │
│  │  Private Subnet  │      │   Private Subnet    │  │
│  │   10.0.1.0/24    │      │    10.0.2.0/24      │  │
│  │                  │      │                     │  │
│  │  ┌────────────┐  │      │  ┌───────────────┐  │  │
│  │  │  RDS MySQL │  │      │  │ Lambda        │  │  │
│  │  │  (db_sg)   │◄─┼──────┼──│ Rotation      │  │  │
│  │  └────────────┘  │      │  │ (lambda_sg)   │  │  │
│  └──────────────────┘      │  └───────────────┘  │  │
│                             └─────────────────────┘  │
└─────────────────────────────────────────────────────┘
                                      │
                                      ▼
                           ┌──────────────────────┐
                           │   Secrets Manager    │
                           │  test-db-credentials │
                           └──────────────────────┘
```

## Project Structure

```
├── lambda/
│   ├── lambda_function.py    # Password rotation logic
│   └── requirements.txt      # Python dependencies
└── terraform/
    ├── main.tf               # Terraform providers and backend
    ├── variables.tf          # Input variables
    ├── vpc_config.tf         # VPC, subnets and security groups
    ├── secretManager.tf      # Secrets Manager configuration
    ├── db_mysql.tf           # RDS MySQL instance
    ├── lambda_rot.tf         # Rotation Lambda function
    └── iam.tf                # IAM roles and policies
```

## How It Works

### 1. Initial Deployment
When you run `terraform apply`:

```
Terraform
  │
  ├── Generates ephemeral password (never saved to tfstate)
  ├── Stores credentials in Secrets Manager (write-only)
  ├── Creates RDS MySQL using that password (write-only)
  └── Deploys rotation Lambda inside the VPC
```

### 2. Automatic Password Rotation (every 30 days)
Secrets Manager invokes the Lambda with 4 steps:

```
Step 1 - createSecret  → Generates new password → saves as AWSPENDING
Step 2 - setSecret     → Connects to RDS → ALTER USER with new password
Step 3 - testSecret    → Validates connection with new password
Step 4 - finishSecret  → Promotes AWSPENDING to AWSCURRENT
```

### 3. Secret Versions
```
AWSPREVIOUS  →  old password (kept for rollback)
AWSCURRENT   →  active password (used by applications)
AWSPENDING   →  new password (during rotation only)
```

## Security Features

- **No hardcoded credentials** - passwords are never written in code or configuration files
- **Write-only attributes** - `password_wo` and `secret_string_wo` ensure credentials never appear in `terraform.tfstate`
- **Ephemeral values** - password exists only in memory during `terraform apply`, never persisted
- **Least privilege** - Lambda only has permissions on its specific secret, nothing else
- **Network isolation** - RDS is in a private subnet, only accessible from `lambda_sg`
- **SG to SG rules** - Security groups reference each other instead of open CIDR ranges

## Prerequisites

- Terraform `~> 1.14`
- AWS CLI configured with appropriate permissions
- Python 3.12 and pip installed locally

## Usage

**1. Clone the repository**
```bash
git clone <repo-url>
cd sercret-manager/terraform
```

**2. Create your variables file**
```hcl
# terraform.tfvars  (never commit this file)
db_username = "your-db-admin"
```

**3. Deploy**
```bash
terraform init
terraform plan
terraform apply
```

**4. Verify the secret was created**
```bash
aws secretsmanager get-secret-value \
  --secret-id test-db-credentials-mysql \
  --query SecretString \
  --output text
```

## Variables

| Name | Description | Default |
|------|-------------|---------|
| `aws_region` | AWS region to deploy | `us-east-1` |
| `environment` | Deployment environment | `dev` |
| `project_name` | Project name for tagging | `secret_manager` |
| `db_username` | MySQL admin username | required |

## Resources Created

| Resource | Description |
|----------|-------------|
| `aws_vpc` | Isolated network for all resources |
| `aws_db_instance` | MySQL 8.x on `db.t4g.micro` |
| `aws_secretsmanager_secret` | Secret container for DB credentials |
| `aws_secretsmanager_secret_rotation` | Automatic 30-day rotation schedule |
| `aws_lambda_function` | Python 3.12 rotation function |
| `aws_iam_role` | Least-privilege role for Lambda |
| `aws_security_group` (x2) | `lambda_sg` and `db_sg` with SG-to-SG rules |

## Advantages Over Traditional Approaches

| Traditional | This Project |
|-------------|--------------|
| Password hardcoded in code | Never appears in any file |
| Password visible in tfstate | Write-only, never in tfstate |
| Manual password rotation | Automatic every 30 days |
| Open security groups (0.0.0.0/0) | SG-to-SG, minimum exposure |
| Single credential forever | Ephemeral, rotates automatically |
| Developer knows the password | No one needs to know the password |

## Important Notes

- `terraform.tfvars` is git-ignored, never commit it
- `recovery_window_in_days = 0` is set for dev/test only, use `7-30` in production
- `skip_final_snapshot = true` is set for dev/test only, set to `false` in production
- `deletion_protection = false` is set for dev/test only, set to `true` in production
