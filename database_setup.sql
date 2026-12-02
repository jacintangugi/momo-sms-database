-- ============================================================================
-- MoMo SMS Data Processing System - Database Setup Script
-- Matches the 5-Table ERD Schema
-- ============================================================================

DROP DATABASE IF EXISTS momo_sms_db;
CREATE DATABASE momo_sms_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE momo_sms_db;

-- ----------------------------------------------------------------------------
-- 1. TABLE: users
-- ----------------------------------------------------------------------------
CREATE TABLE users (
    user_id INT AUTO_INCREMENT PRIMARY KEY COMMENT 'Unique identifier for each user or entity',
    full_name VARCHAR(100) NOT NULL COMMENT 'Full name of customer, merchant, agent, or service',
    phone_number VARCHAR(15) NULL COMMENT 'Phone number (may be masked, e.g., *****013 or 250795963036)',
    merchant_code VARCHAR(10) NULL COMMENT 'Merchant code if applicable (e.g., 12845)',
    account_number VARCHAR(20) NULL COMMENT 'MoMo account number (e.g., 36521838)',
    user_type ENUM('account_owner', 'individual', 'merchant', 'agent', 'business', 'service') NOT NULL COMMENT 'Role/category of the user entity',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'Timestamp when the user record was created'
) ENGINE=InnoDB COMMENT='Stores account owners, individuals, merchants, agents, and services';

-- ----------------------------------------------------------------------------
-- 2. TABLE: transaction_categories
-- ----------------------------------------------------------------------------
CREATE TABLE transaction_categories (
    category_id INT AUTO_INCREMENT PRIMARY KEY COMMENT 'Unique identifier for transaction category',
    category_name VARCHAR(50) UNIQUE NOT NULL COMMENT 'Unique name of the transaction category',
    ussd_code VARCHAR(10) NULL COMMENT 'USSD prefix code from SMS (e.g., 165, 113, 162, 164)',
    direction ENUM('incoming', 'outgoing') NOT NULL COMMENT 'Flow of funds relative to account owner',
    description VARCHAR(255) NULL COMMENT 'Description of the transaction category'
) ENGINE=InnoDB COMMENT='Classifies MoMo transactions by type and fund direction';

-- ----------------------------------------------------------------------------
-- 3. TABLE: transactions
-- ----------------------------------------------------------------------------
CREATE TABLE transactions (
    transaction_id INT AUTO_INCREMENT PRIMARY KEY COMMENT 'Internal auto-incrementing primary key',
    category_id INT NOT NULL COMMENT 'Foreign key referencing transaction_categories',
    financial_tx_id VARCHAR(20) UNIQUE NULL COMMENT 'MTN MoMo Financial Transaction Id or TxId (e.g., 76662021700)',
    external_tx_id VARCHAR(20) NULL COMMENT 'External transaction reference ID (e.g., 47842929)',
    amount DECIMAL(12, 2) NOT NULL COMMENT 'Principal transaction amount',
    fee DECIMAL(10, 2) NOT NULL DEFAULT 0.00 COMMENT 'Transaction fee charged',
    balance_after DECIMAL(12, 2) NULL COMMENT 'Account balance immediately after transaction',
    currency CHAR(3) NOT NULL DEFAULT 'RWF' COMMENT 'Three-letter currency code',
    transaction_datetime DATETIME NOT NULL COMMENT 'Exact transaction timestamp parsed from SMS message text',
    sms_received_at DATETIME NOT NULL COMMENT 'Timestamp from XML date attribute when SMS was received',
    sender_message VARCHAR(255) NULL COMMENT 'Optional message attached by sender',
    status ENUM('completed', 'pending', 'failed') NOT NULL DEFAULT 'completed' COMMENT 'Execution status of the transaction',
    raw_sms_body TEXT NOT NULL COMMENT 'Original unedited SMS body kept for audit',

    -- Foreign Keys & Constraints
    CONSTRAINT fk_transactions_category FOREIGN KEY (category_id) 
        REFERENCES transaction_categories(category_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT chk_amount_positive CHECK (amount > 0),
    CONSTRAINT chk_fee_non_negative CHECK (fee >= 0),
    CONSTRAINT chk_balance_non_negative CHECK (balance_after IS NULL OR balance_after >= 0)
) ENGINE=InnoDB COMMENT='Core table storing all parsed MTN MoMo financial transactions';

-- ----------------------------------------------------------------------------
-- 4. TABLE: transaction_parties (Junction Table resolving M:N between Users & Transactions)
-- ----------------------------------------------------------------------------
CREATE TABLE transaction_parties (
    transaction_id INT NOT NULL COMMENT 'PK, FK referencing transactions',
    party_role ENUM('sender', 'receiver') NOT NULL COMMENT 'One sender and one receiver per transaction',
    user_id INT NOT NULL COMMENT 'FK referencing users',

    PRIMARY KEY (transaction_id, party_role),
    CONSTRAINT fk_parties_transaction FOREIGN KEY (transaction_id) 
        REFERENCES transactions(transaction_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_parties_user FOREIGN KEY (user_id) 
        REFERENCES users(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Associative table linking sender and receiver users to each transaction';

-- ----------------------------------------------------------------------------
-- 5. TABLE: system_logs
-- ----------------------------------------------------------------------------
CREATE TABLE system_logs (
    log_id INT AUTO_INCREMENT PRIMARY KEY COMMENT 'Unique identifier for each system log entry',
    transaction_id INT NULL COMMENT 'FK referencing transactions (failed parses may have no transaction)',
    log_level ENUM('INFO', 'WARNING', 'ERROR') NOT NULL COMMENT 'Severity level of the log event',
    event_type VARCHAR(50) NOT NULL COMMENT 'Event classification (PARSED, INSERTED, DUPLICATE, PARSE_FAILED)',
    message TEXT NOT NULL COMMENT 'Detailed log message or error description',
    source_sms_date BIGINT NULL COMMENT 'Raw SMS epoch millisecond date attribute for tracing',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'Timestamp when the log was recorded',

    CONSTRAINT fk_logs_transaction FOREIGN KEY (transaction_id) 
        REFERENCES transactions(transaction_id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Tracks XML parsing, database insertion, duplicates, and errors';

-- ============================================================================
-- INDEXES FOR QUERY PERFORMANCE
-- ============================================================================
CREATE INDEX idx_transactions_datetime ON transactions(transaction_datetime);
CREATE INDEX idx_transactions_status ON transactions(status);
CREATE INDEX idx_parties_user_id ON transaction_parties(user_id);
CREATE INDEX idx_users_phone ON users(phone_number);
CREATE INDEX idx_logs_event_level ON system_logs(event_type, log_level);
