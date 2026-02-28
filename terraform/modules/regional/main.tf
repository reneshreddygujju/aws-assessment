data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# DynamoDB Table
resource "aws_dynamodb_table" "greeting_logs" {
  name         = "GreetingLogs-${var.region}"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  server_side_encryption {
    enabled = true
  }

  point_in_time_recovery {
    enabled = true
  }
}

# VPC for ECS (public subnet, no NAT Gateway)
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  map_public_ip_on_launch = true
  availability_zone       = data.aws_availability_zones.available.names[0]
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# Security Group for ECS
resource "aws_security_group" "ecs_tasks" {
  name        = "ecs-tasks-${var.region}"
  description = "Allow outbound traffic for ECS tasks"
  vpc_id      = aws_vpc.main.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ECS Cluster
resource "aws_ecs_cluster" "main" {
  name = "scenariounleash-${var.region}"
}

# ECS Task Execution Role
resource "aws_iam_role" "ecs_task_execution" {
  name = "ecs-task-execution-${var.region}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution" {
  role       = aws_iam_role.ecs_task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# ECS Task Role (for SNS publishing)
resource "aws_iam_role" "ecs_task" {
  name = "ecs-task-${var.region}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy" "ecs_task_sns" {
  name = "sns-publish"
  role = aws_iam_role.ecs_task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "sns:Publish"
      ]
      Resource = var.sns_topic_arn
    }]
  })
}

# ECS Task Definition
resource "aws_ecs_task_definition" "dispatcher" {
  family                   = "dispatcher-${var.region}"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn       = aws_iam_role.ecs_task_execution.arn
  task_role_arn            = aws_iam_role.ecs_task.arn

  container_definitions = jsonencode([{
    name  = "dispatcher"
    image = "amazon/aws-cli:latest"
    entryPoint = ["/bin/sh", "-c"]
    command = [
      <<-EOT
        REGION=$(aws configure get region || echo "${var.region}")
        aws sns publish \
          --topic-arn "${var.sns_topic_arn}" \
          --message "{\"email\":\"${var.user_email}\",\"source\":\"ECS\",\"region\":\"$REGION\",\"repo\":\"${var.github_repo}\"}" \
          --region us-east-1
      EOT
    ]
    environment = [
      {
        name  = "AWS_DEFAULT_REGION"
        value = var.region
      }
    ]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.ecs.name
        "awslogs-region"        = var.region
        "awslogs-stream-prefix" = "ecs"
      }
    }
  }])
}

resource "aws_cloudwatch_log_group" "ecs" {
  name              = "/ecs/dispatcher-${var.region}"
  retention_in_days = 7
}

# Lambda Functions
module "lambda_greeter" {
  source = "../lambda"

  function_name = "greeter-${var.region}"
  handler       = "greeter.handler"
  runtime       = "python3.11"
  source_dir    = "${path.module}/../../lambda/greeter"

  environment_variables = {
    DYNAMODB_TABLE = aws_dynamodb_table.greeting_logs.name
    SNS_TOPIC_ARN  = var.sns_topic_arn
    USER_EMAIL     = var.user_email
    GITHUB_REPO    = var.github_repo
    REGION         = var.region
  }

  policy_statements = [
    {
      Effect = "Allow"
      Action = [
        "dynamodb:PutItem"
      ]
      Resource = [aws_dynamodb_table.greeting_logs.arn]
    },
    {
      Effect = "Allow"
      Action = [
        "sns:Publish"
      ]
      Resource = [var.sns_topic_arn]
    }
  ]
}

module "lambda_dispatcher" {
  source = "../lambda"

  function_name = "dispatcher-${var.region}"
  handler       = "dispatcher.handler"
  runtime       = "python3.11"
  source_dir    = "${path.module}/../../lambda/dispatcher"

  environment_variables = {
    ECS_CLUSTER        = aws_ecs_cluster.main.name
    ECS_TASK_DEFINITION = aws_ecs_task_definition.dispatcher.arn
    SUBNET_ID          = aws_subnet.public.id
    SECURITY_GROUP_ID  = aws_security_group.ecs_tasks.id
    REGION             = var.region
  }

  policy_statements = [
    {
      Effect = "Allow"
      Action = [
        "ecs:RunTask"
      ]
      Resource = [aws_ecs_task_definition.dispatcher.arn]
    },
    {
      Effect = "Allow"
      Action = [
        "iam:PassRole"
      ]
      Resource = [
        aws_iam_role.ecs_task_execution.arn,
        aws_iam_role.ecs_task.arn
      ]
    }
  ]
}

# API Gateway
resource "aws_apigatewayv2_api" "main" {
  name          = "scenariounleash-${var.region}"
  protocol_type = "HTTP"

  cors_configuration {
    allow_origins = ["*"]
    allow_methods = ["GET", "POST", "OPTIONS"]
    allow_headers = ["*"]
  }
}

resource "aws_apigatewayv2_authorizer" "cognito" {
  api_id           = aws_apigatewayv2_api.main.id
  authorizer_type  = "JWT"
  identity_sources = ["$request.header.Authorization"]
  name             = "cognito-authorizer"

  jwt_configuration {
    audience = [var.cognito_user_pool_client_id]
    issuer   = "https://cognito-idp.us-east-1.amazonaws.com/${var.cognito_user_pool_id}"
  }
}

resource "aws_apigatewayv2_integration" "greeter" {
  api_id           = aws_apigatewayv2_api.main.id
  integration_type = "AWS_PROXY"
  integration_uri  = module.lambda_greeter.invoke_arn
}

resource "aws_apigatewayv2_integration" "dispatcher" {
  api_id           = aws_apigatewayv2_api.main.id
  integration_type = "AWS_PROXY"
  integration_uri  = module.lambda_dispatcher.invoke_arn
}

resource "aws_apigatewayv2_route" "greet" {
  api_id             = aws_apigatewayv2_api.main.id
  route_key          = "GET /greet"
  target             = "integrations/${aws_apigatewayv2_integration.greeter.id}"
  authorization_type = "JWT"
  authorizer_id      = aws_apigatewayv2_authorizer.cognito.id
}

resource "aws_apigatewayv2_route" "dispatch" {
  api_id             = aws_apigatewayv2_api.main.id
  route_key          = "POST /dispatch"
  target             = "integrations/${aws_apigatewayv2_integration.dispatcher.id}"
  authorization_type = "JWT"
  authorizer_id      = aws_apigatewayv2_authorizer.cognito.id
}

resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.main.id
  name        = "$default"
  auto_deploy = true

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api.arn
    format = jsonencode({
      requestId      = "$context.requestId"
      ip             = "$context.identity.sourceIp"
      requestTime    = "$context.requestTime"
      httpMethod     = "$context.httpMethod"
      routeKey       = "$context.routeKey"
      status         = "$context.status"
      protocol       = "$context.protocol"
      responseLength = "$context.responseLength"
    })
  }
}

resource "aws_cloudwatch_log_group" "api" {
  name              = "/aws/apigateway/scenariounleash-${var.region}"
  retention_in_days = 7
}

resource "aws_lambda_permission" "greeter" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = module.lambda_greeter.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.main.execution_arn}/*/*"
}

resource "aws_lambda_permission" "dispatcher" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = module.lambda_dispatcher.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.main.execution_arn}/*/*"
}
