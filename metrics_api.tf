# Private path to API Gateway. It is always created, because the private API cannot be reached without it.
resource "aws_vpc_endpoint" "execute_api" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.${var.region}.execute-api"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = [aws_subnet.private_a.id, aws_subnet.private_b.id]
  security_group_ids  = [aws_security_group.endpoints.id]
  private_dns_enabled = true
}

# The API itself. It is private, so it only answers requests from inside the network.
resource "aws_api_gateway_rest_api" "metrics" {
  name = "${local.name_prefix}-metrics"

  endpoint_configuration {
    types            = ["PRIVATE"]
    vpc_endpoint_ids = [aws_vpc_endpoint.execute_api.id]
  }
}

# Refuses any request that did not come through our private endpoint.
resource "aws_api_gateway_rest_api_policy" "metrics" {
  rest_api_id = aws_api_gateway_rest_api.metrics.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Deny"
        Principal = "*"
        Action    = "execute-api:Invoke"
        Resource  = "execute-api:/*"
        Condition = {
          StringNotEquals = {
            "aws:SourceVpce" = aws_vpc_endpoint.execute_api.id
          }
        }
      },
      {
        Effect    = "Allow"
        Principal = "*"
        Action    = "execute-api:Invoke"
        Resource  = "execute-api:/*"
      }
    ]
  })
}

# The address /metrics, which accepts GET requests signed with AWS credentials.
resource "aws_api_gateway_resource" "metrics" {
  rest_api_id = aws_api_gateway_rest_api.metrics.id
  parent_id   = aws_api_gateway_rest_api.metrics.root_resource_id
  path_part   = "metrics"
}

resource "aws_api_gateway_method" "metrics_get" {
  rest_api_id   = aws_api_gateway_rest_api.metrics.id
  resource_id   = aws_api_gateway_resource.metrics.id
  http_method   = "GET"
  authorization = "AWS_IAM"
}

# Passes each request to the metrics function.
resource "aws_api_gateway_integration" "metrics_get" {
  rest_api_id             = aws_api_gateway_rest_api.metrics.id
  resource_id             = aws_api_gateway_resource.metrics.id
  http_method             = aws_api_gateway_method.metrics_get.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.metrics_api.invoke_arn
}

resource "aws_api_gateway_deployment" "metrics" {
  rest_api_id = aws_api_gateway_rest_api.metrics.id

  triggers = {
    redeployment = sha1(jsonencode([
      aws_api_gateway_resource.metrics.id,
      aws_api_gateway_method.metrics_get.id,
      aws_api_gateway_integration.metrics_get.id,
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [
    aws_api_gateway_method.metrics_get,
    aws_api_gateway_integration.metrics_get,
    aws_api_gateway_rest_api_policy.metrics,
  ]
}

resource "aws_api_gateway_stage" "metrics" {
  rest_api_id   = aws_api_gateway_rest_api.metrics.id
  deployment_id = aws_api_gateway_deployment.metrics.id
  stage_name    = var.environment
}

# Allows API Gateway to call the function.
resource "aws_lambda_permission" "metrics_api" {
  statement_id  = "AllowApiGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.metrics_api.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.metrics.execution_arn}/*/*"
}

# Address to call from a machine inside the private network.
output "metrics_api_url" {
  value = "https://${aws_api_gateway_rest_api.metrics.id}-${aws_vpc_endpoint.execute_api.id}.execute-api.${var.region}.amazonaws.com/${aws_api_gateway_stage.metrics.stage_name}/metrics"
}