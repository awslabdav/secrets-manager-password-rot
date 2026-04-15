# Crear subnet group para RDS
resource "aws_db_subnet_group" "mysql_subnet_group" {
  name       = "mysql-subnet-group"
  subnet_ids = [module.vpc.private_subnets[0], module.vpc.private_subnets[1]]

  tags = {
    Name = "MySQL DB Subnet Group"
  }
}

resource "aws_db_instance" "mysql_instance" {
  # Configuración básica
  identifier = "my-sql-db-test"
  engine     = "mysql"
  
  # Configuración de instancia y almacenamiento
  instance_class    = "db.t4g.micro"  # 2 vCPUs, 1 GiB RAM
  allocated_storage = 20              # 20 GiB storage
  storage_type      = "gp2"
  
  # Configuración de base de datos
  db_name  = "SQLDBtest"
  username = var.db_username
  password_wo = jsondecode(ephemeral.aws_secretsmanager_secret_version.rds_secret_value.secret_string).password
  password_wo_version = 1

  # Configuración de red
  db_subnet_group_name   = aws_db_subnet_group.mysql_subnet_group.name
  vpc_security_group_ids = [module.db_sg.security_group_id]

  publicly_accessible    = false  # Más seguro
  
  # Configuración de respaldos
  backup_retention_period = 1
  backup_window          = "03:00-04:00"
  maintenance_window     = "sun:04:00-sun:05:00"
  
  # Configuración adicional
  skip_final_snapshot = true  # Para desarrollo/pruebas
  deletion_protection = false # Para desarrollo/pruebastf
  
  # Etiquetas
  tags = {
    Name        = "MySQL Database"
    Environment = "development"
    Project     = "my-project"
  }
}