# Only machines inside the private network may connect to the listener. The listener may only talk to AWS services through the private endpoints.
resource "aws_security_group" "listener" {
  name        = "${local.name_prefix}-listener"
  description = "HL7 listener"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = var.hl7_port
    to_port     = var.hl7_port
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    prefix_list_ids = [aws_vpc_endpoint.s3.prefix_list_id, aws_vpc_endpoint.dynamodb.prefix_list_id]
  }
}

# Internal load balancer. It has no public address, so hospitals connect over VPN or Direct Connect.
resource "aws_lb" "hl7" {
  name               = "${local.name_prefix}-hl7"
  internal           = true
  load_balancer_type = "network"
  subnets            = [aws_subnet.private_a.id, aws_subnet.private_b.id]
}

resource "aws_lb_target_group" "hl7" {
  name        = "${local.name_prefix}-hl7"
  port        = var.hl7_port
  protocol    = "TCP"
  target_type = "ip"
  vpc_id      = aws_vpc.main.id
}

resource "aws_lb_listener" "hl7" {
  load_balancer_arn = aws_lb.hl7.arn
  port              = var.hl7_port
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.hl7.arn
  }
}

# Address that hospital systems send HL7 messages to.
output "hl7_listener_address" {
  value = aws_lb.hl7.dns_name
}
