#!/bin/bash

################################################################################
# Data Ingestion Service - Functional Test Script
#
# This script performs end-to-end testing of the data ingestion pipeline:
# 1. Sends test messages to the SQS queue
# 2. Waits for Lambda to process the messages
# 3. Verifies data was inserted into the RDS database
#
# Usage: ./functional_test.sh [aws-endpoint] [db-host] [db-user] [db-pass]
################################################################################

set -e

# Configuration
AWS_ENDPOINT=${1:-http://localhost:4566}
DB_HOST=${2:-localhost}
DB_USER=${3:-ingest_user}
DB_PASSWORD=${4:-SecurePassword123!}
DB_NAME=${5:-ingestion_db}
AWS_REGION=${AWS_REGION:-us-east-1}
TERRAFORM_DIR="./terraform"
WAIT_TIME=15  # Seconds to wait for Lambda processing

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Helper functions
print_header() {
    echo -e "\n${BLUE}========================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}========================================${NC}\n"
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ $1${NC}"
}

# Check prerequisites
check_prerequisites() {
    print_header "Checking Prerequisites"
    
    # Check AWS CLI
    if ! command -v aws &> /dev/null; then
        print_error "AWS CLI is not installed"
        exit 1
    fi
    print_success "AWS CLI found"
    
    # Check MySQL client
    if ! command -v mysql &> /dev/null; then
        print_warning "mysql client is not installed - database verification will be skipped"
    else
        print_success "MySQL client found"
    fi
    
    # Check Terraform state
    if [ ! -f "$TERRAFORM_DIR/terraform.tfstate" ]; then
        print_error "Terraform state not found. Run 'terraform apply' first."
        exit 1
    fi
    print_success "Terraform state found"
}

# Get outputs from Terraform
get_terraform_outputs() {
    print_header "Retrieving Terraform Outputs"
    
    if [ ! -d "$TERRAFORM_DIR" ]; then
        print_error "Terraform directory not found"
        exit 1
    fi
    
    pushd "$TERRAFORM_DIR" > /dev/null
    
    QUEUE_URL=$(terraform output -raw sqs_queue_url 2>/dev/null || echo "")
    LAMBDA_FUNCTION=$(terraform output -raw lambda_function_name 2>/dev/null || echo "")
    RDS_ENDPOINT=$(terraform output -raw rds_endpoint 2>/dev/null || echo "")
    
    popd > /dev/null
    
    if [ -z "$QUEUE_URL" ]; then
        print_error "Failed to retrieve SQS queue URL from Terraform"
        exit 1
    fi
    
    print_success "SQS Queue URL: $QUEUE_URL"
    [ -n "$LAMBDA_FUNCTION" ] && print_success "Lambda Function: $LAMBDA_FUNCTION"
    [ -n "$RDS_ENDPOINT" ] && print_success "RDS Endpoint: $RDS_ENDPOINT"
}

# Send test messages to SQS
send_test_messages() {
    print_header "Sending Test Messages to SQS"
    
    # Test message 1 - Simple user event
    TEST_MSG1='{
        "user_id": "user-001",
        "event_type": "login",
        "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
        "details": {
            "ip_address": "192.168.1.1",
            "browser": "Chrome"
        }
    }'
    
    # Test message 2 - Purchase event
    TEST_MSG2='{
        "user_id": "user-002",
        "event_type": "purchase",
        "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
        "details": {
            "product_id": "product-123",
            "amount": 99.99,
            "currency": "USD"
        }
    }'
    
    # Test message 3 - Page view event
    TEST_MSG3='{
        "user_id": "user-003",
        "event_type": "page_view",
        "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
        "details": {
            "page_url": "https://example.com/products",
            "referrer": "https://google.com"
        }
    }'
    
    print_info "Sending message 1: Login event"
    aws --endpoint-url="$AWS_ENDPOINT" sqs send-message \
        --queue-url "$QUEUE_URL" \
        --message-body "$TEST_MSG1" \
        --region "$AWS_REGION" > /dev/null
    print_success "Message 1 sent"
    
    print_info "Sending message 2: Purchase event"
    aws --endpoint-url="$AWS_ENDPOINT" sqs send-message \
        --queue-url "$QUEUE_URL" \
        --message-body "$TEST_MSG2" \
        --region "$AWS_REGION" > /dev/null
    print_success "Message 2 sent"
    
    print_info "Sending message 3: Page view event"
    aws --endpoint-url="$AWS_ENDPOINT" sqs send-message \
        --queue-url "$QUEUE_URL" \
        --message-body "$TEST_MSG3" \
        --region "$AWS_REGION" > /dev/null
    print_success "Message 3 sent"
    
    print_success "All test messages sent to queue"
}

# Wait for Lambda processing
wait_for_processing() {
    print_header "Waiting for Lambda Processing"
    
    print_info "Waiting $WAIT_TIME seconds for Lambda to process messages..."
    for i in $(seq $WAIT_TIME -1 1); do
        echo -ne "Time remaining: ${YELLOW}$i${NC} seconds\r"
        sleep 1
    done
    echo ""
    print_success "Wait period completed"
}

# Verify data in database
verify_database() {
    print_header "Verifying Data in Database"
    
    if ! command -v mysql &> /dev/null; then
        print_warning "mysql client not available - skipping database verification"
        print_info "To manually verify, run:"
        echo "  mysql -h $DB_HOST -u $DB_USER -p$DB_PASSWORD -e \"SELECT COUNT(*) FROM $DB_NAME.ingested_data;\""
        return 0
    fi
    
    print_info "Connecting to RDS database at $DB_HOST..."
    
    # Count inserted records
    RECORD_COUNT=$(mysql -h "$DB_HOST" -u "$DB_USER" -p"$DB_PASSWORD" "$DB_NAME" \
        -se "SELECT COUNT(*) FROM ingested_data;" 2>/dev/null || echo "0")
    
    if [ "$RECORD_COUNT" -gt 0 ]; then
        print_success "Found $RECORD_COUNT record(s) in ingested_data table"
        
        # Display sample records
        print_info "Sample records from database:"
        mysql -h "$DB_HOST" -u "$DB_USER" -p"$DB_PASSWORD" "$DB_NAME" \
            -e "SELECT id, timestamp, status, JSON_EXTRACT(payload_json, '$.event_type') as event_type FROM ingested_data LIMIT 5;" 2>/dev/null
        
        return 0
    else
        print_error "No records found in ingested_data table"
        return 1
    fi
}

# Check Lambda logs
check_lambda_logs() {
    print_header "Checking Lambda Logs"
    
    if [ -z "$LAMBDA_FUNCTION" ]; then
        print_warning "Lambda function name not available - skipping log check"
        return 0
    fi
    
    # Note: This would require CloudWatch logs to be available
    # For LocalStack, this might not work as expected
    print_info "Lambda function: $LAMBDA_FUNCTION"
    print_info "Check logs in CloudWatch for more details"
}

# Generate test report
generate_report() {
    print_header "Test Summary"
    
    echo -e "${GREEN}"
    echo "✓ Prerequisites checked"
    echo "✓ Terraform outputs retrieved"
    echo "✓ Test messages sent to SQS"
    echo "✓ Waited for Lambda processing"
    if [ "$RECORD_COUNT" -gt 0 ]; then
        echo "✓ Data verified in database ($RECORD_COUNT records)"
    fi
    echo -e "${NC}"
    
    echo ""
    print_success "Functional test completed successfully!"
    echo ""
    echo -e "${BLUE}Test Results:${NC}"
    echo "  Messages Sent: 3"
    echo "  Records in Database: ${RECORD_COUNT:-0}"
    echo "  Queue URL: $QUEUE_URL"
    echo "  Lambda Function: ${LAMBDA_FUNCTION:-N/A}"
}

# Main execution
main() {
    print_header "Data Ingestion Service - Functional Test"
    
    check_prerequisites
    get_terraform_outputs
    send_test_messages
    wait_for_processing
    verify_database
    check_lambda_logs
    generate_report
}

# Run main function
main
