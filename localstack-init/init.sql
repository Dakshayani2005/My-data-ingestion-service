-- MySQL Database Initialization Script
-- This script initializes the ingested_data table for the data ingestion service

-- Ensure we're using the correct database
USE ingestion_db;

-- Create the ingested_data table
CREATE TABLE IF NOT EXISTS ingested_data (
    -- Primary key: UUID
    id VARCHAR(36) PRIMARY KEY COMMENT 'Unique identifier (UUID v4)',
    
    -- Timestamp when the record was inserted
    timestamp DATETIME(6) NOT NULL COMMENT 'ISO format timestamp of data ingestion',
    
    -- Raw JSON payload
    payload_json JSON NOT NULL COMMENT 'Original JSON payload from SQS message',
    
    -- Processing status
    status VARCHAR(50) NOT NULL DEFAULT 'SUCCESS' COMMENT 'Processing status (SUCCESS, FAILED, PENDING)',
    
    -- Metadata
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT 'Record creation timestamp',
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT 'Last update timestamp',
    
    -- Indexes for common queries
    KEY idx_timestamp (timestamp),
    KEY idx_status (status),
    KEY idx_created_at (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Stores ingested data from SQS messages';

-- Create a simple event log table for auditing
CREATE TABLE IF NOT EXISTS event_log (
    id INT AUTO_INCREMENT PRIMARY KEY COMMENT 'Auto-increment identifier',
    
    -- Reference to ingested data
    data_id VARCHAR(36) COMMENT 'Reference to ingested_data.id',
    
    -- Event details
    event_type VARCHAR(50) NOT NULL COMMENT 'Type of event (INSERT, UPDATE, DELETE, ERROR)',
    event_message TEXT COMMENT 'Detailed event message',
    
    -- Metadata
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP COMMENT 'Event creation timestamp',
    
    -- Indexes
    KEY idx_data_id (data_id),
    KEY idx_event_type (event_type),
    KEY idx_created_at (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Audit log for data ingestion events';

-- Log initialization
INSERT INTO event_log (event_type, event_message)
VALUES ('INIT', 'Database schema initialized successfully');

-- Display table structure for verification
SHOW TABLES;
DESCRIBE ingested_data;
DESCRIBE event_log;

-- Display current data (should be empty for initial setup)
SELECT COUNT(*) as total_records FROM ingested_data;
SELECT COUNT(*) as total_events FROM event_log;

COMMIT;