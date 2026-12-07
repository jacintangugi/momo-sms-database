## MoMo SMS Data Processing System  Group D

A normalized MySQL relational database and JSON serialization layer designed to parse, store, secure, and query MTN Mobile Money (MoMo) SMS transaction records.

* **GitHub Repository:** [jacintangugi/momo-sms-database](https://github.com/jacintangugi/momo-sms-database)
* **Scrum Board:** [Group D Sprint Board](PASTE_YOUR_SCRUM_BOARD_LINK_HERE)
* **Team Participation Sheet:** [Group D Participation & Meeting Log](https://docs.google.com/spreadsheets/d/1PtXsLqdAocMlh30LwCBjuB82w9SY7z2gVWfdy02zTrM/edit?gid=0#gid=0)

---

## Project Structure

```text
momo-sms-database/
├── database/
│   └── database_setup.sql          # MySQL DDL, constraints, indexes, sample DML, triggers & RBAC
├── docs/
│   ├── erd_diagram.pdf             # Entity Relationship Diagram (5-table 3NF schema)
│   └── database_design.pdf         # Full design rationale, data dictionary & test screenshots
├── examples/
│   └── json_schemas.json           # Entity JSON schemas & nested API response examples
└── README.md                       # Project documentation, setup guide & team contributions
```

---

## Quick Start

### 1. Clone the Repository
```bash
git clone https://github.com/jacintangugi/momo-sms-database.git
cd momo-sms-database
```

### 2. Initialize the MySQL Database
Ensure **MySQL 8.0+** is installed and running, then execute the setup script:
```bash
mysql -u root -p < database/database_setup.sql
```
*(Alternatively, open `database/database_setup.sql` in **MySQL Workbench** and click **Execute**.)*

### 3. Verify Installation & Security Views
```sql
USE momo_sms_db;
SHOW TABLES;
SELECT * FROM vw_masked_transactions;
```

---

## Database Architecture & Design Rationale

The `momo_sms_db` database is normalized to **Third Normal Form (3NF)** across **five tables** to eliminate redundancy while accurately modeling incoming/outgoing transfers, merchant code payments, bank cash deposits, utility bills, and ETL processing logs.

### Core Tables & Cardinalities

| Table Name | Primary Key (PK) | Foreign Keys (FK) | Relationship & Purpose |
| :--- | :--- | :--- | :--- |
| **`users`** | `user_id` | — | Stores the account owner, P2P contacts, agents, businesses, and utility services (`1:M` with `transaction_parties`). |
| **`transaction_categories`** | `category_id` | — | Classifies MoMo transactions by USSD prefix (`113`, `162`, `164`, `165`) and fund `direction` (`incoming` / `outgoing`) (`1:M` with `transactions`). |
| **`transactions`** | `transaction_id` | `category_id` | Central financial ledger holding principal `amount`, `fee`, `balance_after`, `currency` (`RWF`), timestamps, and raw SMS text (`1:M` with `transaction_parties` and `system_logs`). |
| **`transaction_parties`** | `(transaction_id, party_role)` | `transaction_id`, `user_id` | **Junction table** resolving the **Many-to-Many (M:N)** relationship between `users` and `transactions`, enforcing one `sender` and one `receiver` per transaction. |
| **`system_logs`** | `log_id` | `transaction_id` (nullable) | Audit log tracking XML ingestion events (`PARSED`, `INSERTED`, `DUPLICATE`, `PARSE_FAILED`) and source SMS timestamps. |

### Data Integrity, Security & Audit Rules

* **Referential Integrity (`ON DELETE` Policies):**
  * `ON DELETE RESTRICT` on `transactions.category_id` and `transaction_parties.user_id` prevents deleting categories or users linked to historical transactions.
  * `ON DELETE CASCADE` on `transaction_parties.transaction_id` cleans up participant links if an uncompleted transaction is removed.
  * `ON DELETE SET NULL` on `system_logs.transaction_id` preserves ETL audit logs even if a transaction record is deleted.
* **Domain & Range Validation:** `CHECK` constraints enforce `amount > 0`, `fee >= 0`, and `balance_after >= 0`, while a `UNIQUE` index on `financial_tx_id` prevents duplicate SMS ingestion during batch re-runs.
* **Database Triggers:**
  * `trg_tx_protect_raw_sms`: Blocks updates to `raw_sms_body` after insertion to maintain an immutable audit trail.
  * `trg_tx_validate_security`: Rejects SMS messages containing One-Time Passwords (`OTP`) and enforces supported currency codes (`RWF`, `USD`, `EUR`).
  * `trg_tx_prevent_delete`: Blocks deletion of transactions with status `'completed'`.
  * `trg_parties_prevent_self_transfer`: Prevents the same `user_id` from being assigned as both `sender` and `receiver` on a single transaction.
* **PII Masking & Role-Based Access Control (RBAC):**
  * `vw_masked_transactions` masks phone numbers (e.g., `250******036`) and omits raw SMS bodies for reporting queries.
  * `momo_reader` is limited to `SELECT` access on `vw_masked_transactions` and `transaction_categories`, while `momo_etl` has `SELECT`, `INSERT`, and `UPDATE` privileges without `DELETE` or `DROP`.

---

## JSON Data Modeling & Serialization

The schemas in [`examples/json_schemas.json`](examples/json_schemas.json) represent each SQL entity and demonstrate how normalized relational records serialize into nested JSON payloads for REST API responses:

* **Data Type Serialization:** Maps SQL `DECIMAL` columns to JSON numbers, `DATETIME` fields to ISO-8601 strings, and `ENUM` types to constrained string values.
* **Nested API Payloads:** Resolves foreign keys (`category_id`, `sender_id`, `receiver_id`) into embedded `category and participants` (`sender` / `receiver`) objects, alongside an array of related `system_logs`, allowing API clients to fetch full transaction context in a single response.

---

## Group D — Team Contributions

| Team Member | Role | Key Contributions |
| :--- | :--- | :--- |
| **Jacinta Wacuka Ngugi** | Repository Lead & JSON Modeling | Repository management, `complete_transaction.json`, `system_log.json`, index optimization & CRUD testing |
| **Hildegardine Ihirwe** | JSON Modeling & Documentation | `transaction.json`, `transaction_category.json`, `README.md` & technical documentation |
| **Divinefavour Joseph Oluwadamilare** | ERD Architecture & Design Report | 3NF entity modeling, `docs/erd_diagram.pdf`, cardinality & junction table design, full PDF design document |
| **Patience Okyere Agyapong** | Database Security  | Security triggers, PII masking view (`vw_masked_transactions`), RBAC permissions, `transaction_party.json`, `user.json`, SQL-to-JSON mapping |
| **Rebecca Adhiambo Oduor** | Database Implementation & Project Tracking | `database/database_setup.sql` DDL/DML & value insertion, data dictionary verification, Scrum board management, team participation sheet & test screenshots |
