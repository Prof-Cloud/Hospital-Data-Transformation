# Storage for the listener container image. Scanning checks every pushed image for known security problems.
resource "aws_ecr_repository" "listener" {
  name                 = "${local.name_prefix}-hl7-listener"
  image_tag_mutability = "MUTABLE"

  # DEV/DEMO ONLY: Allows Terraform to delete the repository even if it still holds images.
  # PRODUCTION: Set force_delete = false.
  force_delete = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

# Private paths so the listener can download its image without the internet.
# They use the same on and off switch as the other paid endpoints.
resource "aws_vpc_endpoint" "ecr_api" {
  count               = var.enable_interface_endpoints ? 1 : 0
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.region}.ecr.api"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.private_a.id, aws_subnet.private_b.id]
  security_group_ids  = [aws_security_group.endpoints.id]
  private_dns_enabled = true
}

resource "aws_vpc_endpoint" "ecr_dkr" {
  count               = var.enable_interface_endpoints ? 1 : 0
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.region}.ecr.dkr"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.private_a.id, aws_subnet.private_b.id]
  security_group_ids  = [aws_security_group.endpoints.id]
  private_dns_enabled = true
}

# Where to push the container image.
output "ecr_repository_url" {
  value = aws_ecr_repository.listener.repository_url
}
