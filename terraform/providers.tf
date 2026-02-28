# Provider Configuration for Multi-Region Deployment
# This file defines the AWS provider configuration for both regions

# Primary region provider (us-east-1)
# This provider is used for:
# - Cognito User Pool (centralized authentication)
# - Regional compute stack in us-east-1
provider "aws" {
  region = var.primary_region
  
  default_tags {
    tags = {
      Project     = "ScenarioUnleash"
      Environment = "production"
      ManagedBy   = "Terraform"
    }
  }
}

# Secondary region provider (eu-west-1)
# This provider is used for:
# - Regional compute stack in eu-west-1
# - Uses alias to differentiate from primary provider
provider "aws" {
  alias  = "secondary"
  region = var.secondary_region
  
  default_tags {
    tags = {
      Project     = "ScenarioUnleash"
      Environment = "production"
      ManagedBy   = "Terraform"
    }
  }
}
