#!/usr/bin/env python3
"""
Data Ingestion Service - Python Functional Test

This script performs end-to-end testing of the data ingestion pipeline.
It sends test messages to SQS and verifies they are processed into the database.
"""

import json
import sys
import time
import logging
import argparse
from datetime import datetime, timezone
from typing import Dict, List, Optional, Tuple

try:
    import boto3
    import pymysql
except ImportError as e:
    print(f"Error: Required package not found: {e}")
    print("Please install required packages:")
    print("  pip install boto3 pymysql")
    sys.exit(1)

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


class Colors:
    """ANSI color codes for terminal output"""
    RED = '\033[0;31m'
    GREEN = '\033[0;32m'
    YELLOW = '\033[1;33m'
    BLUE = '\033[0;34m'
    END = '\033[0m'


def print_header(message: str) -> None:
    """Print a formatted header"""
    print(f"\n{Colors.BLUE}{'='*50}{Colors.END}")
    print(f"{Colors.BLUE}{message}{Colors.END}")
    print(f"{Colors.BLUE}{'='*50}{Colors.END}\n")


def print_success(message: str) -> None:
    """Print success message"""
    print(f"{Colors.GREEN}✓ {message}{Colors.END}")


def print_error(message: str) -> None:
    """Print error message"""
    print(f"{Colors.RED}✗ {message}{Colors.END}")


def print_warning(message: str) -> None:
    """Print warning message"""
    print(f"{Colors.YELLOW}⚠ {message}{Colors.END}")


def print_info(message: str) -> None:
    """Print info message"""
    print(f"{Colors.BLUE}ℹ {message}{Colors.END}")


class DataIngestionTester:
    """Main test class for data ingestion service"""

    def __init__(
        self,
        aws_endpoint: str = "http://localhost:4566",
        db_host: str = "localhost",
        db_user: str = "ingest_user",
        db_password: str = "SecurePassword123!",
        db_name: str = "ingestion_db",
        aws_region: str = "us-east-1",
        wait_time: int = 15
    ):
        """Initialize tester with configuration"""
        self.aws_endpoint = aws_endpoint
        self.db_host = db_host
        self.db_user = db_user
        self.db_password = db_password
        self.db_name = db_name
        self.aws_region = aws_region
        self.wait_time = wait_time
        
        self.queue_url: Optional[str] = None
        self.lambda_function: Optional[str] = None
        self.messages_sent = 0
        self.records_in_db = 0

    def get_terraform_outputs(self) -> bool:
        """Retrieve outputs from Terraform"""
        print_header("Retrieving Terraform Outputs")
        
        try:
            import subprocess
            
            # Get SQS queue URL
            result = subprocess.run(
                ['terraform', 'output', '-raw', 'sqs_queue_url'],
                cwd='terraform',
                capture_output=True,
                text=True,
                timeout=10
            )
            
            if result.returncode == 0:
                self.queue_url = result.stdout.strip()
                print_success(f"SQS Queue URL: {self.queue_url}")
            else:
                print_error("Failed to retrieve SQS queue URL")
                return False
            
            # Get Lambda function name
            result = subprocess.run(
                ['terraform', 'output', '-raw', 'lambda_function_name'],
                cwd='terraform',
                capture_output=True,
                text=True,
                timeout=10
            )
            
            if result.returncode == 0:
                self.lambda_function = result.stdout.strip()
                print_success(f"Lambda Function: {self.lambda_function}")
            
            return True
            
        except Exception as e:
            print_error(f"Error retrieving Terraform outputs: {e}")
            return False

    def send_test_messages(self) -> bool:
        """Send test messages to SQS"""
        print_header("Sending Test Messages to SQS")
        
        try:
            # Create SQS client
            sqs_client = boto3.client(
                'sqs',
                endpoint_url=self.aws_endpoint,
                region_name=self.aws_region,
                aws_access_key_id='test',
                aws_secret_access_key='test'
            )
            
            # Define test messages
            test_messages = [
                {
                    "user_id": "user-001",
                    "event_type": "login",
                    "timestamp": datetime.now(timezone.utc).isoformat(),
                    "details": {
                        "ip_address": "192.168.1.1",
                        "browser": "Chrome"
                    }
                },
                {
                    "user_id": "user-002",
                    "event_type": "purchase",
                    "timestamp": datetime.now(timezone.utc).isoformat(),
                    "details": {
                        "product_id": "product-123",
                        "amount": 99.99,
                        "currency": "USD"
                    }
                },
                {
                    "user_id": "user-003",
                    "event_type": "page_view",
                    "timestamp": datetime.now(timezone.utc).isoformat(),
                    "details": {
                        "page_url": "https://example.com/products",
                        "referrer": "https://google.com"
                    }
                }
            ]
            
            # Send messages
            for i, message in enumerate(test_messages, 1):
                print_info(f"Sending message {i}: {message['event_type']} event")
                
                sqs_client.send_message(
                    QueueUrl=self.queue_url,
                    MessageBody=json.dumps(message)
                )
                
                print_success(f"Message {i} sent")
                self.messages_sent += 1
            
            print_success(f"All {self.messages_sent} test messages sent")
            return True
            
        except Exception as e:
            print_error(f"Error sending messages: {e}")
            return False

    def wait_for_processing(self) -> None:
        """Wait for Lambda to process messages"""
        print_header("Waiting for Lambda Processing")
        
        print_info(f"Waiting {self.wait_time} seconds for Lambda to process messages...")
        for i in range(self.wait_time, 0, -1):
            sys.stdout.write(f"\rTime remaining: {Colors.YELLOW}{i}{Colors.END} seconds   ")
            sys.stdout.flush()
            time.sleep(1)
        
        print("\n")
        print_success("Wait period completed")

    def verify_database(self) -> bool:
        """Verify data in database"""
        print_header("Verifying Data in Database")
        
        try:
            # Connect to database
            print_info(f"Connecting to MySQL at {self.db_host}...")
            
            connection = pymysql.connect(
                host=self.db_host,
                user=self.db_user,
                password=self.db_password,
                database=self.db_name,
                cursorclass=pymysql.cursors.DictCursor
            )
            
            print_success("Connected to database")
            
            # Query record count
            with connection.cursor() as cursor:
                cursor.execute("SELECT COUNT(*) as count FROM ingested_data")
                result = cursor.fetchone()
                self.records_in_db = result['count'] if result else 0
            
            if self.records_in_db > 0:
                print_success(f"Found {self.records_in_db} record(s) in ingested_data table")
                
                # Display sample records
                print_info("Sample records from database:")
                with connection.cursor() as cursor:
                    cursor.execute("""
                        SELECT id, timestamp, status, 
                               JSON_EXTRACT(payload_json, '$.event_type') as event_type
                        FROM ingested_data 
                        LIMIT 5
                    """)
                    
                    for row in cursor.fetchall():
                        event_type = row.get('event_type', 'N/A')
                        print(f"  - ID: {row['id'][:8]}... | Type: {event_type} | Status: {row['status']}")
                
                connection.close()
                return True
            else:
                print_error("No records found in ingested_data table")
                connection.close()
                return False
            
        except pymysql.Error as e:
            print_warning(f"Database verification skipped: {e}")
            print_info("To manually verify, run:")
            print(f"  mysql -h {self.db_host} -u {self.db_user} -p{self.db_password} {self.db_name} \\")
            print(f"    -e \"SELECT COUNT(*) FROM ingested_data;\"")
            return False
        except Exception as e:
            print_error(f"Unexpected error: {e}")
            return False

    def generate_report(self) -> None:
        """Generate and print test report"""
        print_header("Test Summary")
        
        print(f"{Colors.GREEN}")
        print("✓ Terraform outputs retrieved")
        print("✓ Test messages sent to SQS")
        print("✓ Waited for Lambda processing")
        if self.records_in_db > 0:
            print(f"✓ Data verified in database ({self.records_in_db} records)")
        print(f"{Colors.END}")
        
        print(f"\n{Colors.BLUE}Test Results:{Colors.END}")
        print(f"  Messages Sent: {self.messages_sent}")
        print(f"  Records in Database: {self.records_in_db}")
        print(f"  Queue URL: {self.queue_url}")
        print(f"  Lambda Function: {self.lambda_function or 'N/A'}")
        
        if self.records_in_db == self.messages_sent:
            print_success("Test passed: All messages processed successfully!")
        elif self.records_in_db > 0:
            print_warning(f"Test partially passed: {self.records_in_db}/{self.messages_sent} messages processed")
        else:
            print_error("Test failed: No messages were processed")

    def run(self) -> int:
        """Run all tests"""
        print_header("Data Ingestion Service - Functional Test")
        
        if not self.get_terraform_outputs():
            return 1
        
        if not self.send_test_messages():
            return 1
        
        self.wait_for_processing()
        
        db_verified = self.verify_database()
        
        self.generate_report()
        
        return 0 if db_verified else 1


def main():
    """Main entry point"""
    parser = argparse.ArgumentParser(
        description='Functional test for Data Ingestion Service',
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
Examples:
  %(prog)s
  %(prog)s --db-host localhost --db-user ingest_user
  %(prog)s --aws-endpoint http://localhost:4566 --wait-time 20
        """
    )
    
    parser.add_argument(
        '--aws-endpoint',
        default='http://localhost:4566',
        help='AWS endpoint URL (default: http://localhost:4566)'
    )
    parser.add_argument(
        '--db-host',
        default='localhost',
        help='Database host (default: localhost)'
    )
    parser.add_argument(
        '--db-user',
        default='ingest_user',
        help='Database user (default: ingest_user)'
    )
    parser.add_argument(
        '--db-password',
        default='SecurePassword123!',
        help='Database password (default: SecurePassword123!)'
    )
    parser.add_argument(
        '--db-name',
        default='ingestion_db',
        help='Database name (default: ingestion_db)'
    )
    parser.add_argument(
        '--aws-region',
        default='us-east-1',
        help='AWS region (default: us-east-1)'
    )
    parser.add_argument(
        '--wait-time',
        type=int,
        default=15,
        help='Time to wait for processing in seconds (default: 15)'
    )
    
    args = parser.parse_args()
    
    tester = DataIngestionTester(
        aws_endpoint=args.aws_endpoint,
        db_host=args.db_host,
        db_user=args.db_user,
        db_password=args.db_password,
        db_name=args.db_name,
        aws_region=args.aws_region,
        wait_time=args.wait_time
    )
    
    return tester.run()


if __name__ == '__main__':
    sys.exit(main())
