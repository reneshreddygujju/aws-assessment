#!/usr/bin/env python3
"""
Automated test script for multi-region deployment.
Tests authentication, /greet and /dispatch endpoints in both regions.
"""

import json
import sys
import time
import asyncio
import argparse
from typing import Dict, Tuple
import boto3
import requests
from concurrent.futures import ThreadPoolExecutor, as_completed


class DeploymentTester:
    def __init__(self, user_pool_id: str, client_id: str, username: str, password: str,
                 us_east_1_endpoint: str, eu_west_1_endpoint: str):
        self.user_pool_id = user_pool_id
        self.client_id = client_id
        self.username = username
        self.password = password
        self.us_east_1_endpoint = us_east_1_endpoint
        self.eu_west_1_endpoint = eu_west_1_endpoint
        self.jwt_token = None
        self.cognito_client = boto3.client('cognito-idp', region_name='us-east-1')

    def authenticate(self) -> bool:
        """Authenticate with Cognito and retrieve JWT token."""
        print(f"\n=== Step 1: Authenticating with Cognito ===")
        print(f"User Pool ID: {self.user_pool_id}")
        print(f"Client ID: {self.client_id}")
        print(f"Username: {self.username}")
        
        try:
            response = self.cognito_client.initiate_auth(
                ClientId=self.client_id,
                AuthFlow='USER_PASSWORD_AUTH',
                AuthParameters={
                    'USERNAME': self.username,
                    'PASSWORD': self.password
                }
            )
            
            # Handle new password challenge if needed
            if 'ChallengeName' in response and response['ChallengeName'] == 'NEW_PASSWORD_REQUIRED':
                print(f"New password required. Setting permanent password...")
                response = self.cognito_client.respond_to_auth_challenge(
                    ClientId=self.client_id,
                    ChallengeName='NEW_PASSWORD_REQUIRED',
                    Session=response['Session'],
                    ChallengeResponses={
                        'USERNAME': self.username,
                        'NEW_PASSWORD': self.password
                    }
                )
            
            self.jwt_token = response['AuthenticationResult']['IdToken']
            print(f"✓ Authentication successful")
            print(f"JWT Token (first 50 chars): {self.jwt_token[:50]}...")
            return True
            
        except Exception as e:
            print(f"✗ Authentication failed: {str(e)}")
            return False

    def call_endpoint(self, region: str, endpoint: str, path: str, method: str = 'GET') -> Tuple[Dict, float]:
        """Call an API endpoint and measure latency."""
        url = f"{endpoint}{path}"
        headers = {
            'Authorization': self.jwt_token,
            'Content-Type': 'application/json'
        }
        
        start_time = time.time()
        try:
            if method == 'GET':
                response = requests.get(url, headers=headers, timeout=30)
            else:
                response = requests.post(url, headers=headers, timeout=30)
            
            latency = (time.time() - start_time) * 1000  # Convert to ms
            
            return {
                'region': region,
                'status_code': response.status_code,
                'body': response.json() if response.text else {},
                'success': response.status_code == 200,
                'latency_ms': latency
            }, latency
            
        except Exception as e:
            latency = (time.time() - start_time) * 1000
            return {
                'region': region,
                'status_code': 0,
                'body': {},
                'success': False,
                'error': str(e),
                'latency_ms': latency
            }, latency

    def test_greet_endpoints(self) -> bool:
        """Test /greet endpoints in both regions concurrently."""
        print(f"\n=== Step 2: Testing /greet Endpoints ===")
        
        with ThreadPoolExecutor(max_workers=2) as executor:
            futures = {
                executor.submit(self.call_endpoint, 'us-east-1', self.us_east_1_endpoint, '/greet'): 'us-east-1',
                executor.submit(self.call_endpoint, 'eu-west-1', self.eu_west_1_endpoint, '/greet'): 'eu-west-1'
            }
            
            results = []
            for future in as_completed(futures):
                region = futures[future]
                result, latency = future.result()
                results.append(result)
                
                if result['success']:
                    response_region = result['body'].get('region', 'unknown')
                    region_match = response_region == region
                    match_icon = '✓' if region_match else '✗'
                    
                    print(f"\n✓ {region} /greet successful")
                    print(f"  Status: {result['status_code']}")
                    print(f"  Latency: {latency:.2f}ms")
                    print(f"  Response Region: {response_region}")
                    print(f"  {match_icon} Region Match: {region_match}")
                    print(f"  Response: {json.dumps(result['body'], indent=2)}")
                else:
                    print(f"\n✗ {region} /greet failed")
                    print(f"  Status: {result['status_code']}")
                    print(f"  Latency: {latency:.2f}ms")
                    if 'error' in result:
                        print(f"  Error: {result['error']}")
            
            return all(r['success'] for r in results)

    def test_dispatch_endpoints(self) -> bool:
        """Test /dispatch endpoints in both regions concurrently."""
        print(f"\n=== Step 3: Testing /dispatch Endpoints ===")
        
        with ThreadPoolExecutor(max_workers=2) as executor:
            futures = {
                executor.submit(self.call_endpoint, 'us-east-1', self.us_east_1_endpoint, '/dispatch', 'POST'): 'us-east-1',
                executor.submit(self.call_endpoint, 'eu-west-1', self.eu_west_1_endpoint, '/dispatch', 'POST'): 'eu-west-1'
            }
            
            results = []
            for future in as_completed(futures):
                region = futures[future]
                result, latency = future.result()
                results.append(result)
                
                if result['success']:
                    response_region = result['body'].get('region', 'unknown')
                    region_match = response_region == region
                    match_icon = '✓' if region_match else '✗'
                    
                    print(f"\n✓ {region} /dispatch successful")
                    print(f"  Status: {result['status_code']}")
                    print(f"  Latency: {latency:.2f}ms")
                    print(f"  Response Region: {response_region}")
                    print(f"  {match_icon} Region Match: {region_match}")
                    print(f"  Response: {json.dumps(result['body'], indent=2)}")
                else:
                    print(f"\n✗ {region} /dispatch failed")
                    print(f"  Status: {result['status_code']}")
                    print(f"  Latency: {latency:.2f}ms")
                    if 'error' in result:
                        print(f"  Error: {result['error']}")
            
            return all(r['success'] for r in results)

    def run_tests(self) -> bool:
        """Run all tests."""
        print(f"{'='*60}")
        print(f"ScenarioUnleash Multi-Region Deployment Test")
        print(f"{'='*60}")
        
        # Step 1: Authenticate
        if not self.authenticate():
            return False
        
        # Step 2: Test /greet endpoints
        greet_success = self.test_greet_endpoints()
        
        # Step 3: Test /dispatch endpoints
        dispatch_success = self.test_dispatch_endpoints()
        
        # Summary
        print(f"\n=== Test Summary ===")
        if greet_success and dispatch_success:
            print(f"✓ All tests passed successfully!")
            print(f"\nNote: SNS messages have been sent to the verification topic.")
            print(f"Please destroy your infrastructure to avoid charges:")
            print(f"  cd terraform && terraform destroy")
            return True
        else:
            print(f"✗ Some tests failed. Please check the output above.")
            return False


def get_terraform_outputs() -> Dict:
    """Retrieve Terraform outputs."""
    import subprocess
    
    try:
        result = subprocess.run(
            ['terraform', 'output', '-json'],
            cwd='terraform',
            capture_output=True,
            text=True,
            check=True
        )
        outputs = json.loads(result.stdout)
        return {k: v['value'] for k, v in outputs.items()}
    except Exception as e:
        print(f"Failed to get Terraform outputs: {str(e)}")
        print(f"Make sure you're running this from the project root and Terraform has been applied.")
        sys.exit(1)


def main():
    parser = argparse.ArgumentParser(description='Test multi-region deployment')
    parser.add_argument('--password', required=True, help='Cognito user password')
    parser.add_argument('--auto-outputs', action='store_true', 
                       help='Automatically retrieve outputs from Terraform')
    parser.add_argument('--user-pool-id', help='Cognito User Pool ID')
    parser.add_argument('--client-id', help='Cognito Client ID')
    parser.add_argument('--username', help='Cognito username (email)')
    parser.add_argument('--us-east-1-endpoint', help='US East 1 API endpoint')
    parser.add_argument('--eu-west-1-endpoint', help='EU West 1 API endpoint')
    
    args = parser.parse_args()
    
    if args.auto_outputs:
        print(f"Retrieving Terraform outputs...")
        outputs = get_terraform_outputs()
        user_pool_id = outputs['cognito_user_pool_id']
        client_id = outputs['cognito_user_pool_client_id']
        username = outputs['test_user_email']
        us_east_1_endpoint = outputs['us_east_1_api_endpoint']
        eu_west_1_endpoint = outputs['eu_west_1_api_endpoint']
    else:
        if not all([args.user_pool_id, args.client_id, args.username, 
                   args.us_east_1_endpoint, args.eu_west_1_endpoint]):
            print(f"Error: All parameters required when not using --auto-outputs")
            parser.print_help()
            sys.exit(1)
        
        user_pool_id = args.user_pool_id
        client_id = args.client_id
        username = args.username
        us_east_1_endpoint = args.us_east_1_endpoint
        eu_west_1_endpoint = args.eu_west_1_endpoint
    
    tester = DeploymentTester(
        user_pool_id=user_pool_id,
        client_id=client_id,
        username=username,
        password=args.password,
        us_east_1_endpoint=us_east_1_endpoint,
        eu_west_1_endpoint=eu_west_1_endpoint
    )
    
    success = tester.run_tests()
    sys.exit(0 if success else 1)


if __name__ == '__main__':
    main()
