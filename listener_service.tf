# Logs are kept forever. The listener code never writes message content to them.
resource "aws_cloudwatch_log_group" "listener" {
  name = "/${local.name_prefix}/hl7-listener"
}

resource "aws_ecs_cluster" "main" {
  name = "${local.name_prefix}-cluster"
}

# Describes the container: which image, how much memory, and which settings to pass in.
resource "aws_ecs_task_definition" "listener" {
  family                   = "${local.name_prefix}-hl7-listener"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 256
  memory                   = 512
  execution_role_arn       = aws_iam_role.listener_execution.arn
  task_role_arn            = aws_iam_role.listener_task.arn

  runtime_platform {
    cpu_architecture        = "X86_64"
    operating_system_family = "LINUX"
  }

  container_definitions = jsonencode([
    {
      name      = "listener"
      image     = "${aws_ecr_repository.listener.repository_url}:latest"
      essential = true

      portMappings = [
        {
          containerPort = var.hl7_port
          protocol      = "tcp"
        }
      ]

      environment = [
        { name = "PORT", value = tostring(var.hl7_port) },
        { name = "RAW_BUCKET", value = aws_s3_bucket.raw.bucket },
        { name = "TABLE_NAME", value = aws_dynamodb_table.messages.name }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.listener.name
          "awslogs-region"        = var.region
          "awslogs-stream-prefix" = "listener"
        }
      }
    }
  ])
}

# Keeps the listener running. The count stays at 0 until the image is pushed.
resource "aws_ecs_service" "listener" {
  name            = "${local.name_prefix}-hl7-listener"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.listener.arn
  desired_count   = var.hl7_listener_count
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = [aws_subnet.private_a.id, aws_subnet.private_b.id]
    security_groups  = [aws_security_group.listener.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.hl7.arn
    container_name   = "listener"
    container_port   = var.hl7_port
  }

  depends_on = [aws_lb_listener.hl7]
}
