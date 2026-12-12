# The place where queries run. Every query must save its results to the results bucket, encrypted with our key.
resource "aws_athena_workgroup" "main" {
  name = "${local.name_prefix}-queries"

  # DEV/DEMO ONLY: Allows Terraform to delete the workgroup together with its saved query history.
  # PRODUCTION: Set force_destroy = false.
  force_destroy = true

  configuration {
    enforce_workgroup_configuration    = true
    publish_cloudwatch_metrics_enabled = true

    result_configuration {
      output_location = "s3://${aws_s3_bucket.athena_results.bucket}/athena/"

      encryption_configuration {
        encryption_option = "SSE_KMS"
        kms_key_arn       = aws_kms_key.main.arn
      }
    }
  }
}

# Private path to Athena, so the metrics function can start queries. It uses the same on and off switch as the other paid endpoints.
resource "aws_vpc_endpoint" "athena" {
  count               = var.enable_interface_endpoints ? 1 : 0
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.region}.athena"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.private_a.id, aws_subnet.private_b.id]
  security_group_ids  = [aws_security_group.endpoints.id]
  private_dns_enabled = true
}
