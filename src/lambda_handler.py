"""
Data Ingestion Lambda Function

This Lambda function processes messages from SQS and stores the data in RDS.
It implements robust error handling with batch item failures for DLQ routing.
"""

import os
import json
import pymysql
import uuid
import logging
from datetime import datetime
from typing import Dict, List, Any

# Configure logging
logger = logging.getLogger()
log_level = os.environ.get('LOG_LEVEL', 'INFO')
logger.setLevel(getattr(logging, log_level))

# Database connection details from environment variables
DB_HOST = os.environ.get('DB_HOST')
DB_PORT = int(os.environ.get('DB_PORT', '3306'))
DB_NAME = os.environ.get('DB_NAME')
DB_USER = os.environ.get('DB_USER')
DB_PASSWORD = os.environ.get('DB_PASSWORD')


def get_db_connection() -> pymysql.Connection:
    """
    Establish a connection to the RDS MySQL database.
    
    Returns:
        pymysql.Connection: Database connection object
        
    Raises:
        pymysql.MySQLError: If connection fails
    """
    try:
        connection = pymysql.connect(
            host=DB_HOST,
            port=DB_PORT,
            user=DB_USER,
            password=DB_PASSWORD,
            database=DB_NAME,
            cursorclass=pymysql.cursors.DictCursor,
            autocommit=False
        )
        logger.info(f"Successfully connected to database at {DB_HOST}:{DB_PORT}/{DB_NAME}")
        return connection
    except pymysql.MySQLError as e:
        logger.error(f"Failed to connect to database: {str(e)}")
        raise


def parse_message_body(body: str) -> Dict[str, Any]:
    """
    Parse the SQS message body as JSON.
    
    Args:
        body: Message body string
        
    Returns:
        dict: Parsed JSON data
        
    Raises:
        json.JSONDecodeError: If body is not valid JSON
        ValueError: If body is empty
    """
    if not body:
        raise ValueError("Message body is empty")
    
    return json.loads(body)


def insert_into_database(
    connection: pymysql.Connection,
    data_id: str,
    timestamp: str,
    payload_json: str,
    status: str = 'SUCCESS'
) -> None:
    """
    Insert ingested data into the database.
    
    Args:
        connection: Database connection object
        data_id: Unique identifier for the record
        timestamp: ISO format timestamp
        payload_json: JSON payload as string
        status: Processing status (default: 'SUCCESS')
        
    Raises:
        pymysql.MySQLError: If database operation fails
    """
    try:
        with connection.cursor() as cursor:
            sql = """
                INSERT INTO ingested_data 
                (id, timestamp, payload_json, status) 
                VALUES (%s, %s, %s, %s)
            """
            cursor.execute(sql, (data_id, timestamp, payload_json, status))
        connection.commit()
        logger.info(f"Successfully inserted record {data_id} into database")
    except pymysql.MySQLError as e:
        connection.rollback()
        logger.error(f"Database insertion failed for {data_id}: {str(e)}")
        raise


def process_record(record: Dict[str, Any], connection: pymysql.Connection) -> bool:
    """
    Process a single SQS record.
    
    Args:
        record: SQS message record
        connection: Database connection object
        
    Returns:
        bool: True if successful, False if failed
    """
    message_id = record.get('messageId', 'unknown')
    
    try:
        # Parse message body
        body = parse_message_body(record.get('body'))
        logger.info(f"Processing message {message_id}: {json.dumps(body)}")
        
        # Generate metadata
        timestamp = datetime.utcnow().isoformat() + 'Z'
        data_id = str(uuid.uuid4())
        payload_json = json.dumps(body)
        
        # Insert into database
        insert_into_database(connection, data_id, timestamp, payload_json, 'SUCCESS')
        logger.info(f"Successfully processed message {message_id}")
        return True
        
    except json.JSONDecodeError as e:
        logger.error(f"JSON parsing failed for message {message_id}: {str(e)}")
        return False
    except ValueError as e:
        logger.error(f"Value error for message {message_id}: {str(e)}")
        return False
    except pymysql.MySQLError as e:
        logger.error(f"Database error for message {message_id}: {str(e)}")
        return False
    except Exception as e:
        logger.error(f"Unexpected error processing message {message_id}: {str(e)}")
        return False


def lambda_handler(event: Dict[str, Any], context: Any) -> Dict[str, List[Dict[str, str]]]:
    """
    Lambda handler function for processing SQS messages.
    
    This function:
    1. Iterates through records in the SQS event
    2. Parses each message body as JSON
    3. Inserts the data into the RDS database
    4. Returns batch item failures for retry and DLQ handling
    
    Args:
        event: Lambda event containing SQS records
        context: Lambda context object
        
    Returns:
        dict: Response with batchItemFailures for Lambda batch error handling
              Format: {"batchItemFailures": [{"itemIdentifier": "messageId"}, ...]}
    """
    logger.info(f"Received event with {len(event.get('Records', []))} records")
    logger.debug(f"Full event: {json.dumps(event)}")
    
    batch_item_failures = []
    connection = None
    
    try:
        # Establish database connection once for all records
        connection = get_db_connection()
        
        # Process each record in the batch
        for record in event.get('Records', []):
            message_id = record.get('messageId', 'unknown')
            
            if not process_record(record, connection):
                # Add to failures for retry/DLQ
                batch_item_failures.append({"itemIdentifier": message_id})
                logger.warning(f"Message {message_id} added to batch failures")
    
    except Exception as e:
        # If connection fails, all messages should be retried
        logger.error(f"Critical error in handler: {str(e)}")
        batch_item_failures = [
            {"itemIdentifier": record.get('messageId', 'unknown')}
            for record in event.get('Records', [])
        ]
    
    finally:
        # Always close the database connection
        if connection:
            try:
                connection.close()
                logger.info("Database connection closed")
            except Exception as e:
                logger.error(f"Error closing database connection: {str(e)}")
    
    response = {"batchItemFailures": batch_item_failures}
    logger.info(f"Handler response: {json.dumps(response)}")
    return response