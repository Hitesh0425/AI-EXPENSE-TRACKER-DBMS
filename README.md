# AI Expense Tracker — DBMS Project

A MySQL database project for organizing users' income/expense categories, transactions, budgets, AI-generated insights, and monthly spending reports.

## Project overview

The database is designed to support an expense-tracking application. It stores user accounts, categories, expenses, budgets, AI insight summaries, and monthly reports in a relational schema.

## Database objects

| Table | Purpose |
|---|---|
| `USER` | Stores user account details |
| `CATEGORY` | Stores shared and user-specific income/expense categories |
| `EXPENSE` | Stores individual expense transactions |
| `BUDGET` | Stores monthly overall or category budgets |
| `AI_INSIGHT` | Stores summaries and recommendations for a user and period |
| `MONTHLY_REPORT` | Stores monthly spending totals per user |

## DBMS concepts present in the SQL script

- Relational schema and primary/foreign-key relationships
- Constraints: `PRIMARY KEY`, `FOREIGN KEY`, `UNIQUE`, and `CHECK`
- Joins and aggregate queries
- Indexes for common user/date, category/date, and budget-period lookups
- Stored procedures for expense entry, monthly report refresh, and cursor-based reports
- Stored functions for monthly spending and budget utilization
- Triggers for expense validation and monthly report updates
- Cursors for monthly expense summaries and budget reviews
- Transactions using `START TRANSACTION`, `COMMIT`, and `ROLLBACK`

**Note:** The supplied SQL script does not define any `CREATE VIEW` statements. Add views only if they are implemented separately in your project.

## Requirements

- MySQL 8.0.16 or later
- MySQL Workbench or another MySQL client

## How to run

1. Open MySQL Workbench and connect to your MySQL server.
2. Open `AI_Expense_Tracker_All_Phases.sql`.
3. Review the reset section first. It drops the project tables in the `ai_expense_tracker` database.
4. Execute the script from top to bottom.
5. Review the sample relationship queries and Phase 4 demonstration calls at the end.

The script creates and selects the `ai_expense_tracker` database. It also inserts demonstration records. Replace the sample account data and placeholder password hashes before using this schema in a real application.

## Repository contents

- `AI_Expense_Tracker_All_Phases.sql` — consolidated schema, sample data, stored procedures, functions, triggers, and demonstration queries.

## Author / team

Add your team members' names and contribution details here before submitting, if required by your instructor.
