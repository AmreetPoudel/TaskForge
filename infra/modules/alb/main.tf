resource "aws_lb" "this" {
  name                       = var.name
  load_balancer_type         = "application"
  internal                   = false # internet-facing
  subnets                    = var.subnet_ids
  security_groups            = var.security_group_ids
  drop_invalid_header_fields = true # reject malformed headers (security best practice)
  enable_deletion_protection = var.deletion_protection

  tags = {
    Name = var.name
  }
}

# ---------- Target groups: lists of task IPs the ALB sends traffic to ----------
# ECS services register/deregister task IPs here automatically.
resource "aws_lb_target_group" "default" {
  name                 = "${var.name}-default"
  vpc_id               = var.vpc_id
  port                 = var.default_port
  protocol             = "HTTP"
  target_type          = "ip" # Fargate tasks are registered by IP (awsvpc)
  deregistration_delay = 30   # wait 30s for open requests before removing a task (default 300)

  health_check {
    path                = var.default_health_path
    matcher             = "200"
    interval            = 15 # check every 15s
    healthy_threshold   = 2  # 2 passes -> healthy
    unhealthy_threshold = 3  # 3 fails  -> unhealthy, stop sending traffic
  }

  tags = {
    Name = "${var.name}-default"
  }
}

resource "aws_lb_target_group" "path" {
  count = length(var.path_rules)

  name                 = "${var.name}-${var.path_rules[count.index].name}"
  vpc_id               = var.vpc_id
  port                 = var.path_rules[count.index].port
  protocol             = "HTTP"
  target_type          = "ip"
  deregistration_delay = 30

  health_check {
    path                = var.path_rules[count.index].health_path
    matcher             = "200"
    interval            = 15
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = {
    Name = "${var.name}-${var.path_rules[count.index].name}"
  }
}

# ---------- Listener: ALB waits on port 80 ----------
# Lab: HTTP only. Prod: 443 HTTPS with an ACM certificate, and 80 redirects to 443.
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "HTTP"

  # No rule matched -> default target group.
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.default.arn
  }
}

# One rule per path route, e.g. /api/* -> api target group.
resource "aws_lb_listener_rule" "path" {
  count = length(var.path_rules)

  listener_arn = aws_lb_listener.http.arn
  priority     = 100 + count.index # lower number = checked first

  condition {
    path_pattern {
      values = [var.path_rules[count.index].path]
    }
  }

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.path[count.index].arn
  }
}
