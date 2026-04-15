module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.0"

  name = "test-db-vpc"
  cidr = "10.0.0.0/16"

  azs             = ["${var.aws_region}a", "${var.aws_region}b"]
  private_subnets = ["10.0.1.0/24", "10.0.2.0/24"]

  public_subnet_tags = {
    Type = "Public_subnet"
  }
  
  private_subnet_tags = {
    type = "DB private subnet"
  }

  # NAT gateway configuration
  # IGT se crea automatizamente en este modulo al adicionar un public_subnet
  enable_nat_gateway = false
  enable_vpn_gateway = false
  single_nat_gateway = true # Un NAT Gateway por AZ para alta disponibilidad

  # DNS
  enable_dns_hostnames = true
  enable_dns_support   = true

  # Custom route table tags
  public_route_table_tags = {
    Name = "public-route-table"
    Type = "Public"
  }

  private_route_table_tags = {
    Name = "private-route-table"
    Type = "Private"
  }

  # Additional routes can be added
  public_dedicated_network_acl  = false  # Usar ACL por defecto (permite todo)
  private_dedicated_network_acl = false  # Usar ACL por defecto (permite todo)

  # Tags
  tags = {
    Terraform   = "true"
    Environment = "dev"
  }
}

module "lambda_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "~> 5.0"

  name        = "lambda-sg"
  description = "Security group for Lambda function"
  vpc_id      = module.vpc.vpc_id

  egress_with_cidr_blocks = [
    {
      rule        = "mysql-tcp"
      source_security_group_id = module.db_sg.security_group_id
    }
  ]
}

module "db_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "~> 5.0"

  name        = "DB_SG"
  description = "Security group for MySQL database"
  vpc_id      = module.vpc.vpc_id

  ingress_with_source_security_group_id = [
    {
      rule                     = "mysql-tcp"
      source_security_group_id = module.lambda_sg.security_group_id
    }
  ]

  egress_rules = ["all-all"]
}