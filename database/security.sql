USE momo_sms_db;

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
  IDENTIFIED BY 'REPLACE_WITH_A_UNIQUE_STRONG_READER_PASSWORD';
GRANT SELECT ON momo_sms_db.vw_masked_transactions TO 'momo_reader'@'localhost';
GRANT SELECT ON momo_sms_db.transaction_categories TO 'momo_reader'@'localhost';


CREATE USER IF NOT EXISTS 'momo_etl'@'localhost'
  IDENTIFIED BY 'REPLACE_WITH_A_UNIQUE_STRONG_ETL_PASSWORD';
GRANT SELECT, INSERT, UPDATE ON momo_sms_db.* TO 'momo_etl'@'localhost';
