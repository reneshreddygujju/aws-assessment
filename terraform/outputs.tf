output "cognito_user_pool_id" {
  description = "Cognito User Pool ID"
  value       = module.cognito.user_pool_id
}

output "cognito_user_pool_client_id" {
  description = "Cognito User Pool Client ID"
  value       = module.cognito.user_pool_client_id
}

output "cognito_user_pool_domain" {
  description = "Cognito User Pool Domain"
  value       = module.cognito.user_pool_domain
}

output "test_user_email" {
  description = "Test user email"
  value       = var.user_email
}

output "test_user_temp_password" {
  description = "Temporary password for test user"
  value       = module.cognito.test_user_temp_password
  sensitive   = true
}

output "us_east_1_api_endpoint" {
  description = "API Gateway endpoint in us-east-1"
  value       = module.regional_us_east_1.api_endpoint
}

output "eu_west_1_api_endpoint" {
  description = "API Gateway endpoint in eu-west-1"
  value       = module.regional_eu_west_1.api_endpoint
}

output "us_east_1_greet_url" {
  description = "Greet endpoint URL in us-east-1"
  value       = "${module.regional_us_east_1.api_endpoint}/greet"
}

output "eu_west_1_greet_url" {
  description = "Greet endpoint URL in eu-west-1"
  value       = "${module.regional_eu_west_1.api_endpoint}/greet"
}

output "us_east_1_dispatch_url" {
  description = "Dispatch endpoint URL in us-east-1"
  value       = "${module.regional_us_east_1.api_endpoint}/dispatch"
}

output "eu_west_1_dispatch_url" {
  description = "Dispatch endpoint URL in eu-west-1"
  value       = "${module.regional_eu_west_1.api_endpoint}/dispatch"
}
