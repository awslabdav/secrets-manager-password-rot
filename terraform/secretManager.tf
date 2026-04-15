
# Create the secret in AWS Secrets Manager
resource "aws_secretsmanager_secret" "db_credentials" {
  name                    = "test-db-credentials-mysql"
  description             = "Database credentials for test environment"
  recovery_window_in_days = 0 #Delete immediately when the secret is deleted

  tags = {
    Name        = "test-db-credentials"
    Terraform   = "true"
    Environment = "dev"
    Purpose     = "database-credentials"
  }
}

# Generate a random password for the database
ephemeral "aws_secretsmanager_random_password" "rds_password" {
  # You can configure length, symbols, etc.
  password_length = 24
  exclude_characters = "\"@/\\ " # Excluded characters
}

# Store the secret (username and password) in the secret manager
resource "aws_secretsmanager_secret_version" "rds_secret_version" {
  secret_id = aws_secretsmanager_secret.db_credentials.id
  secret_string_wo = jsonencode({
    username = var.db_username
    password = ephemeral.aws_secretsmanager_random_password.rds_password.random_password
  })
  secret_string_wo_version = 1

  lifecycle {
    ignore_changes = [secret_string_wo]
  }
}

#Read the secret to use it in the RDS instance
ephemeral "aws_secretsmanager_secret_version" "rds_secret_value" {
  depends_on = [aws_secretsmanager_secret_version.rds_secret_version]
  secret_id  = aws_secretsmanager_secret.db_credentials.id
}

# Credentials rotation configuration
resource "aws_secretsmanager_secret_rotation" "db_credentials_rotation" {
  secret_id           = aws_secretsmanager_secret.db_credentials.id
  rotation_lambda_arn = aws_lambda_function.rotation_lambda.arn

  rotation_rules {
    automatically_after_days = 30
  }
}