# Main Terraform Configuration
# This file orchestrates the multi-region deployment by instantiating modules

# Cognito User Pool (centralized in us-east-1)
module "cognito" {
  source = "./modules/cognito"
  
  user_email = var.user_email
}

# Regional stack in us-east-1
module "regional_us_east_1" {
  source = "./modules/regional"
  
  providers = {
    aws = aws
  }
  
  region                      = var.primary_region
  cognito_user_pool_arn       = module.cognito.user_pool_arn
  cognito_user_pool_id        = module.cognito.user_pool_id
  cognito_user_pool_client_id = module.cognito.user_pool_client_id
  user_email                  = var.user_email
  github_repo                 = var.github_repo
  sns_topic_arn               = var.sns_topic_arn
}

# Regional stack in eu-west-1
module "regional_eu_west_1" {
  source = "./modules/regional"
  
  providers = {
    aws = aws.secondary
  }
  
  region                      = var.secondary_region
  cognito_user_pool_arn       = module.cognito.user_pool_arn
  cognito_user_pool_id        = module.cognito.user_pool_id
  cognito_user_pool_client_id = module.cognito.user_pool_client_id
  user_email                  = var.user_email
  github_repo                 = var.github_repo
  sns_topic_arn               = var.sns_topic_arn
}
