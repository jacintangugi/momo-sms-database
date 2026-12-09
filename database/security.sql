USE momo_sms_db;
-- Every statement below is EXPECTED TO FAIL. Each error proves one rule works.


-- Rule 1a: negative amount (CHECK constraint)
INSERT INTO transactions (category_id, amount, transaction_datetime, sms_received_at, raw_sms_body)
VALUES (1, -50, '2024-05-12 10:00:00', '2024-05-12 10:00:05', 'test');

-- Rule 1b: invalid currency (trigger)
INSERT INTO transactions (category_id, amount, currency, transaction_datetime, sms_received_at, raw_sms_body)
VALUES (1, 50, 'XYZ', '2024-05-12 10:00:00', '2024-05-12 10:00:05', 'test');

-- Rule 2: a second sender for the same transaction (primary key)
INSERT INTO transaction_parties (transaction_id, user_id, party_role) VALUES (1, 2, 'sender');

-- Rule 3: editing the original SMS text (trigger)
UPDATE transactions SET raw_sms_body = 'changed' WHERE transaction_id = 1;

-- Rule 5: storing an OTP message (trigger)
INSERT INTO transactions (category_id, amount, transaction_datetime, sms_received_at, raw_sms_body)
VALUES (1, 100, '2024-05-12 10:00:00', '2024-05-12 10:00:05', 'Your OTP is 123456');

-- Rule 6: deleting a completed transaction (trigger)
DELETE FROM transactions WHERE transaction_id = 1;

-- Rule 7: same user as sender and receiver (trigger)
-- the first two statements succeed, the third one fails
INSERT INTO transactions (category_id, amount, transaction_datetime, sms_received_at, status, raw_sms_body)
VALUES (1, 10, '2024-05-12 10:00:00', '2024-05-12 10:00:05', 'pending', 'self test');
INSERT INTO transaction_parties (transaction_id, user_id, party_role)
VALUES ((SELECT MAX(transaction_id) FROM transactions), 1, 'sender');
INSERT INTO transaction_parties (transaction_id, user_id, party_role)
VALUES ((SELECT MAX(transaction_id) FROM transactions), 1, 'receiver');

-- Clean-up of the helper row from the Rule 7 test (pending, so it may be deleted)
DELETE FROM transactions WHERE raw_sms_body = 'self test';
