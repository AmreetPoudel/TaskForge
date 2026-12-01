data "aws_region" "current" {}

# ---------- Task definition: the recipe (like one service in docker-compose) ----------
resource "aws_ecs_task_definition" "this" {
  family                   = var.name # revisions: name:1, name:2, ...
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc" # each task gets its own IP + security group
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = var.execution_role_arn # used by ECS
  task_role_arn            = var.task_role_arn      # used by our code

  # Must match the image: we build ARM images (Mac + ~20% cheaper on Fargate).
  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "ARM64"
  }

  container_definitions = jsonencode([
    merge(
      {
        name      = var.name
        image     = var.image
        essential = true # if this container stops, the task stops

        # Port only if the app listens on one (worker: none).
        portMappings = var.container_port == null ? [] : [
          { containerPort = var.container_port, protocol = "tcp" }
        ]

        # Map { NAME = value } -> the list format ECS wants.
        environment = [for k, v in var.environment : { name = k, value = v }]
        secrets     = [for k, v in var.secrets : { name = k, valueFrom = v }]

        # Container output -> CloudWatch Logs (written by ECS with the execution role).
        logConfiguration = {
          logDriver = "awslogs"
          options = {
            awslogs-group         = var.log_group_name
            awslogs-region        = data.aws_region.current.region
            awslogs-stream-prefix = var.name
          }
        }
      },
      # Add "command" only when set; otherwise the image's CMD is used.
      var.command == null ? {} : { command = var.command }
    )
  ])

  tags = {
    Name = var.name
  }
}

# ---------- Service: keeps desired_count tasks running ----------
resource "aws_ecs_service" "this" {
  name            = var.name
  cluster         = var.cluster_arn
  task_definition = aws_ecs_task_definition.this.arn
  desired_count   = var.desired_count
  # No launch type set -> uses the cluster's default capacity provider (FARGATE / FARGATE_SPOT).

  network_configuration {
    subnets          = var.subnet_ids
    security_groups  = var.security_group_ids
    assign_public_ip = false # private tasks; outbound goes through the NAT
  }

  # Bad deploy keeps failing -> stop and roll back to the last working revision.
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # Register tasks in the ALB target group, only if one is given.
  # dynamic = create this block 0 or 1 times.
  dynamic "load_balancer" {
    for_each = var.target_group_arn == null ? [] : [var.target_group_arn]
    content {
      target_group_arn = load_balancer.value
      container_name   = var.name
      container_port   = var.container_port
    }
  }

  # Give a new task time to start before ALB health checks can kill it.
  health_check_grace_period_seconds = var.target_group_arn == null ? null : 60

  tags = {
    Name = var.name
  }
}
