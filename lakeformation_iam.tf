# Allow the IAM user to manage Lake Formation
resource "aws_iam_user_policy" "lakeformation_admin" {
  name = "${local.name_prefix}-lakeformation-admin"

  user = data.aws_iam_user.current.user_name

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "LakeFormationAdministration"
        Effect = "Allow"

        Action = [
          "lakeformation:PutDataLakeSettings",
          "lakeformation:GetDataLakeSettings",
          "lakeformation:GrantPermissions",
          "lakeformation:BatchGrantPermissions",
          "lakeformation:RevokePermissions",
          "lakeformation:BatchRevokePermissions",
          "lakeformation:ListPermissions",
          "lakeformation:RegisterResource",
          "lakeformation:DeregisterResource",
          "lakeformation:DescribeResource"
        ]

        Resource = "*"
      }
    ]
  })
}
