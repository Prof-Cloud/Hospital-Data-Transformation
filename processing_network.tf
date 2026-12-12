# Network rules for the processing functions and the Glue job. They may only talk to AWS services through the private endpoints.
resource "aws_security_group" "workloads" {
  name        = "${local.name_prefix}-workloads"
  description = "Processing functions and Glue job"
  vpc_id      = aws_vpc.main.id

  # Glue workers must be able to talk to each other.
  ingress {
    from_port = 0
    to_port   = 65535
    protocol  = "tcp"
    self      = true
  }

  egress {
    from_port = 0
    to_port   = 65535
    protocol  = "tcp"
    self      = true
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

# Private path to the Glue service. It uses the same on and off switch as the other paid endpoints.
resource "aws_vpc_endpoint" "glue" {
  count               = var.enable_interface_endpoints ? 1 : 0
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.region}.glue"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.private_a.id, aws_subnet.private_b.id]
  security_group_ids  = [aws_security_group.endpoints.id]
  private_dns_enabled = true
}

# Lets the Glue job run inside the private network.
resource "aws_glue_connection" "network" {
  name            = "${local.name_prefix}-network"
  connection_type = "NETWORK"

  physical_connection_requirements {
    availability_zone      = aws_subnet.private_a.availability_zone
    subnet_id              = aws_subnet.private_a.id
    security_group_id_list = [aws_security_group.workloads.id]
  }
}
