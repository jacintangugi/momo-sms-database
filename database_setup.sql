
DROP DATABASE IF EXISTS momo_sms_db;
CREATE DATABASE momo_sms_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE momo_sms_db;


-- 1. TABLE: users
CREATE TABLE IF NOT EXISTS users (
    user_id INT AUTO_INCREMENT PRIMARY KEY COMMENT 'Unique identifier for each user or entity',
    full_name VARCHAR(100) NOT NULL COMMENT 'Full name of customer, merchant, agent, or service',
    phone_number VARCHAR(15) NULL COMMENT 'Phone number (may be masked, e.g., *****013 or 250795963036)',
    merchant_code VARCHAR(10) NULL COMMENT 'Merchant code if applicable (e.g., 12845)',
    account_number VARCHAR(20) NULL COMMENT 'MoMo account number (e.g., 36521838)',
    user_type ENUM('account_owner', 'individual', 'merchant', 'agent', 'business', 'service') NOT NULL COMMENT 'Role/category of the user entity',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'Timestamp when the user record was created'
) ENGINE=InnoDB COMMENT='Stores account owners, individuals, merchants, agents, and services';

    
-- 2. TABLE: transaction_categories
CREATE TABLE IF NOT EXISTS transaction_categories (
    category_id INT AUTO_INCREMENT PRIMARY KEY COMMENT 'Unique identifier for transaction category',
    category_name VARCHAR(50) UNIQUE NOT NULL COMMENT 'Unique name of the transaction category',
    ussd_code VARCHAR(10) NULL COMMENT 'USSD prefix code from SMS (e.g., 165, 113, 162, 164)',
    direction ENUM('incoming', 'outgoing') NOT NULL COMMENT 'Flow of funds relative to account owner',
    description VARCHAR(255) NULL COMMENT 'Description of the transaction category'
) ENGINE=InnoDB COMMENT='Classifies MoMo transactions by type and fund direction';


-- 3. TABLE: transactions
CREATE TABLE IF NOT EXISTS transactions (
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


-- 4. TABLE: transaction_parties (Junction Table resolving M:N between Users & Transactions)
CREATE TABLE IF NOT EXISTS transaction_parties (
    transaction_id INT NOT NULL COMMENT 'PK, FK referencing transactions',
    party_role ENUM('sender', 'receiver') NOT NULL COMMENT 'One sender and one receiver per transaction',
    user_id INT NOT NULL COMMENT 'FK referencing users',

    PRIMARY KEY (transaction_id, party_role),
    CONSTRAINT fk_parties_transaction FOREIGN KEY (transaction_id) 
        REFERENCES transactions(transaction_id) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_parties_user FOREIGN KEY (user_id) 
        REFERENCES users(user_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Associative table linking sender and receiver users to each transaction';

-- 5. TABLE: system_logs
CREATE TABLE IF NOT EXISTS system_logs (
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

-- INDEXES FOR QUERY PERFORMANCE
CREATE INDEX idx_transactions_datetime ON transactions(transaction_datetime);
CREATE INDEX idx_transactions_status ON transactions(status);
CREATE INDEX idx_parties_user_id ON transaction_parties(user_id);
CREATE INDEX idx_users_phone ON users(phone_number);
CREATE INDEX idx_logs_event_level ON system_logs(event_type, log_level);


INSERT INTO users (full_name, phone_number, merchant_code, account_number, user_type) VALUES 
('Abebe Chala CHEBUDIE', '250795963036', NULL, '36521838', 'account_owner'), 
('Jane Smith', '*********013', '12845', NULL, 'individual'), 
('Samuel Carter', '250791666666', '95464', NULL, 'individual'), 
('Agent Sophia', '250790777777', NULL, NULL, 'agent'), 
('DIRECT PAYMENT LTD', NULL, NULL, NULL, 'business'), 
('MTN Cash Power', NULL, NULL, NULL, 'service'); 


INSERT INTO transaction_categories (category_name, ussd_code, direction, description) VALUES 
('P2P Incoming Transfer', '165', 'incoming', 'Money received from another MoMo user'), 
('P2P Outgoing Transfer', '165', 'outgoing', 'Money transferred to another MoMo user'), 
('Merchant Code Payment', NULL, 'outgoing', 'Payment made to a MoMo merchant code'), 
('Bank Cash Deposit', '113', 'incoming', 'Cash deposit added via bank integration'), 
('Utility & Bill Payment', '162', 'outgoing', 'Payments for electricity tokens or airtime');

INSERT INTO transactions ( category_id, financial_tx_id, external_tx_id, amount, fee, balance_after, currency, transaction_datetime, sms_received_at, sender_message, status, raw_sms_body ) VALUES 
(1, '76662021700', NULL, 2000.00, 0.00, 2000.00, 'RWF', '2024-05-10 16:30:51', '2024-05-10 16:30:58', NULL, 'completed', 'You have received 2000 RWF from Jane Smith (*********013) on your mobile money account at 2024-05-10 16:30:51. Message from sender: . Your new balance:2000 RWF. Financial Transaction Id: 76662021700.'), 
(3, '73214484437', NULL, 1000.00, 0.00, 1000.00, 'RWF', '2024-05-10 16:31:39', '2024-05-10 16:31:46', NULL, 'completed', 'TxId: 73214484437. Your payment of 1,000 RWF to Jane Smith 12845 has been completed at 2024-05-10 16:31:39. Your new balance: 1,000 RWF. Fee was 0 RWF.'), 
(4, '11300000001', NULL, 40000.00, 0.00, 40400.00, 'RWF', '2024-05-11 18:43:49', '2024-05-11 18:45:36', NULL, 'completed', '*113*R*A bank deposit of 40000 RWF has been added to your mobile money account at 2024-05-11 18:43:49. Your NEW BALANCE :40400 RWF. Cash Deposit::CASH::::0::250795963036.Thank you for using MTN MobileMoney.*EN#'), 
(2, '16500000001', NULL, 10000.00, 100.00, 28300.00, 'RWF', '2024-05-11 20:34:47', '2024-05-11 20:34:55', NULL, 'completed', '*165*S*10000 RWF transferred to Samuel Carter (250791666666) from 36521838 at 2024-05-11 20:34:47 . Fee was: 100 RWF. New balance: 28300 RWF.'), 
(5, '14103506143', NULL, 4000.00, 0.00, 800.00, 'RWF', '2024-05-26 13:31:00', '2024-05-26 13:31:07', NULL, 'completed', '*162*TxId:14103506143*S*Your payment of 4000 RWF to MTN Cash Power with token 72962-79980-44699-06073 has been completed at 2024-05-26 13:31:00. Fee was 0 RWF. Your new balance: 800 RWF . Message: - -. *EN#'); 

INSERT INTO transaction_parties (transaction_id, party_role, user_id) VALUES
(1, 'sender', 2), -- Jane Smith sent 2000 RWF
(1, 'receiver', 1), -- Abebe Chala CHEBUDIE received
(2, 'sender', 1), -- Abebe Chala CHEBUDIE sent 1000 RWF
(2, 'receiver', 2), -- Jane Smith received
(3, 'sender', 5), -- Bank / External entity deposited
(3, 'receiver', 1), -- Abebe Chala CHEBUDIE received
(4, 'sender', 1), -- Abebe Chala CHEBUDIE sent 10000 RWF
(4, 'receiver', 3), -- Samuel Carter received
(5, 'sender', 1), -- Abebe Chala CHEBUDIE paid 4000 RWF
(5, 'receiver', 6); -- MTN Cash Power received 

INSERT INTO system_logs (transaction_id, log_level, event_type, message, source_sms_date) VALUES
(1, 'INFO', 'INSERTED', 'Successfully parsed and inserted incoming P2P transfer 76662021700', 1715351458724),
(2, 'INFO', 'INSERTED', 'Successfully parsed and inserted merchant payment 73214484437', 1715351506754),
(3, 'INFO', 'INSERTED', 'Bank deposit of 40000 RWF recorded', 1715445936412),
(4, 'WARNING', 'DUPLICATE', 'Duplicate SMS skipped during batch re-run check', 1715452495316),
(NULL, 'ERROR', 'PARSE_FAILED', 'OTP verification SMS ignored (not a financial transaction)', 1716722251279); 


-- Part 4: Trigger that protects the original SMS text

DROP TRIGGER IF EXISTS trg_tx_protect_raw_sms;
DELIMITER //
CREATE TRIGGER trg_tx_protect_raw_sms
BEFORE UPDATE ON transactions
FOR EACH ROW
BEGIN
  IF NEW.raw_sms_body <> OLD.raw_sms_body THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'raw_sms_body is read-only';
  END IF;
END//
DELIMITER ;

-- Part 5: Triggers for validating transaction security and accuracy
DROP TRIGGER IF EXISTS trg_tx_validate_security;
DELIMITER //
CREATE TRIGGER trg_tx_validate_security
BEFORE INSERT ON transactions
FOR EACH ROW
BEGIN
  IF LOWER(NEW.raw_sms_body) LIKE '%one-time password%' OR LOWER(NEW.raw_sms_body) LIKE '%otp%' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'SECURITY VIOLATION: OTP messages cannot be stored in transactions';
  END IF;


  IF NEW.currency NOT IN ('RWF', 'USD', 'EUR') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'ACCURACY VIOLATION: Invalid currency code';
  END IF;
END//
DELIMITER ;

-- Part 4: Trigger that protects the original SMS text
DROP TRIGGER IF EXISTS trg_tx_protect_raw_sms;
DELIMITER //
CREATE TRIGGER trg_tx_protect_raw_sms
BEFORE UPDATE ON transactions
FOR EACH ROW
BEGIN
  IF NEW.raw_sms_body <> OLD.raw_sms_body THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'raw_sms_body is read-only';
  END IF;
END//
DELIMITER ;


DROP TRIGGER IF EXISTS trg_tx_validate_security;
DELIMITER //
CREATE TRIGGER trg_tx_validate_security
BEFORE INSERT ON transactions
FOR EACH ROW
BEGIN
  IF LOWER(NEW.raw_sms_body) LIKE '%one-time password%' OR LOWER(NEW.raw_sms_body) LIKE '%otp%' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'SECURITY VIOLATION: OTP messages cannot be stored in transactions';
  END IF;


  IF NEW.currency NOT IN ('RWF', 'USD', 'EUR') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'ACCURACY VIOLATION: Invalid currency code';
  END IF;
END//
DELIMITER ;


DROP TRIGGER IF EXISTS trg_tx_prevent_delete;
DELIMITER //
CREATE TRIGGER trg_tx_prevent_delete
BEFORE DELETE ON transactions
FOR EACH ROW
BEGIN
  IF OLD.status = 'completed' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'AUDIT VIOLATION: Completed transactions cannot be deleted';
  END IF;
END//
DELIMITER ;


DROP TRIGGER IF EXISTS trg_parties_prevent_self_transfer;
DELIMITER //
CREATE TRIGGER trg_parties_prevent_self_transfer
BEFORE INSERT ON transaction_parties
FOR EACH ROW
BEGIN
  DECLARE existing_user_id INT;
  SELECT user_id INTO existing_user_id
  FROM transaction_parties
  WHERE transaction_id = NEW.transaction_id
    AND party_role <> NEW.party_role
  LIMIT 1;


  IF existing_user_id IS NOT NULL AND existing_user_id = NEW.user_id THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'ACCURACY VIOLATION: Sender and receiver cannot be the same user';
  END IF;
END//
DELIMITER ;


CREATE OR REPLACE VIEW vw_masked_transactions AS
SELECT 
    t.transaction_id,
    t.financial_tx_id,
    tc.category_name,
    tc.direction,
    s.full_name AS sender_name,
    CASE 
        WHEN s.phone_number IS NULL THEN 'N/A'
        WHEN s.phone_number LIKE '*%' THEN s.phone_number
        ELSE CONCAT(LEFT(s.phone_number, 3), '******', RIGHT(s.phone_number, 3))
    END AS masked_sender_phone,
    r.full_name AS receiver_name,
    CASE 
        WHEN r.phone_number IS NULL THEN 'N/A'
        WHEN r.phone_number LIKE '*%' THEN r.phone_number
        ELSE CONCAT(LEFT(r.phone_number, 3), '******', RIGHT(r.phone_number, 3))
    END AS masked_receiver_phone,
    t.amount,
    t.fee,
    t.balance_after,
    t.currency,
    t.status,
    t.transaction_datetime
FROM transactions t
JOIN transaction_categories tc ON t.category_id = tc.category_id
JOIN transaction_parties tp_s ON t.transaction_id = tp_s.transaction_id AND tp_s.party_role = 'sender'
JOIN users s ON tp_s.user_id = s.user_id
JOIN transaction_parties tp_r ON t.transaction_id = tp_r.transaction_id AND tp_r.party_role = 'receiver'
JOIN users r ON tp_r.user_id = r.user_id;


CREATE USER IF NOT EXISTS 'momo_reader'@'localhost'
  IDENTIFIED BY 'Change_This_Password1';
GRANT SELECT ON momo_sms_db.vw_masked_transactions TO 'momo_reader'@'localhost';
GRANT SELECT ON momo_sms_db.transaction_categories TO 'momo_reader'@'localhost';


CREATE USER IF NOT EXISTS 'momo_etl'@'localhost'
  IDENTIFIED BY 'Change_This_EtlPass2';
GRANT SELECT, INSERT, UPDATE ON momo_sms_db.* TO 'momo_etl'@'localhost';





