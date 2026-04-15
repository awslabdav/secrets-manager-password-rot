# Install dependencies and package Lambda
resource "null_resource" "lambda_package" {
  triggers = {
    requirements = filemd5("${path.module}/../lambda/requirements.txt")
    source       = filemd5("${path.module}/../lambda/lambda_function.py")
  }

  provisioner "local-exec" {
    command     = "pip install -r ${path.module}/../lambda/requirements.txt -t ${path.module}/../lambda/package/ && copy ${replace(path.module, "/", "\\")}\\..\\lambda\\lambda_function.py ${replace(path.module, "/", "\\")}\\..\\lambda\\package\\"
    interpreter = ["cmd", "/C"]
  }
}

data "archive_file" "rotation_lambda_zip" {
  depends_on  = [null_resource.lambda_package]
  type        = "zip"
  source_dir  = "${path.module}/../lambda/package"
  output_path = "${path.module}/../lambda/rotation.zip"
}

resource "aws_lambda_function" "rotation_lambda" {
  function_name    = "rds-mysql-rotation"
  role             = aws_iam_role.rotation_lambda_role.arn
  runtime          = "python3.12"
  handler          = "lambda_function.lambda_handler"
  filename         = data.archive_file.rotation_lambda_zip.output_path
  source_code_hash = data.archive_file.rotation_lambda_zip.output_base64sha256
  timeout          = 30

  vpc_config {
    subnet_ids         = module.vpc.private_subnets
    security_group_ids = [module.lambda_sg.security_group_id]
  }

  environment {
    variables = {
      SECRETS_MANAGER_ENDPOINT = "https://secretsmanager.${var.aws_region}.amazonaws.com"
      DB_HOST                  = aws_db_instance.mysql_instance.address
      DB_NAME                  = aws_db_instance.mysql_instance.db_name
    }
  }
}

# Allow Secrets Manager to invoke the Lambda
resource "aws_lambda_permission" "secrets_manager_invoke" {
  statement_id  = "AllowSecretsManagerInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.rotation_lambda.function_name
  principal     = "secretsmanager.amazonaws.com"
}
