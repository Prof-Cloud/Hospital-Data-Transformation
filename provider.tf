# Every resource is created in the region set by var.region.
# The default tags are added to everything automatically.
provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
    }
  }
}
