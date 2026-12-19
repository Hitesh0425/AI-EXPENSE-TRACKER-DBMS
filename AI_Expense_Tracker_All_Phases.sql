-- AI Expense Tracker: consolidated MySQL project script
-- Based on the supplied Phase 2 schema, Phase 3 normalization report,
-- and Phase 4 stored-program report. Requires MySQL 8.0.16+.
-- Run on a fresh/demo database. This reset removes existing project tables.

CREATE DATABASE IF NOT EXISTS ai_expense_tracker;
USE ai_expense_tracker;

SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS MONTHLY_REPORT;
DROP TABLE IF EXISTS AI_INSIGHT;
DROP TABLE IF EXISTS BUDGET;
DROP TABLE IF EXISTS EXPENSE;
DROP TABLE IF EXISTS CATEGORY;
DROP TABLE IF EXISTS `USER`;
SET FOREIGN_KEY_CHECKS = 1;

CREATE TABLE `USER` (
    user_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE CATEGORY (
    category_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NULL,
    name VARCHAR(80) NOT NULL,
    type ENUM('Expense', 'Income', 'Both') NOT NULL DEFAULT 'Expense',
    color CHAR(7) NULL,
    CONSTRAINT fk_category_user FOREIGN KEY (user_id)
        REFERENCES `USER`(user_id) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT uq_category_owner_name UNIQUE (user_id, name)
) ENGINE=InnoDB;

CREATE TABLE EXPENSE (
    expense_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    category_id BIGINT UNSIGNED NOT NULL,
    amount DECIMAL(12,2) NOT NULL,
    description VARCHAR(255) NOT NULL,
    expense_date DATE NOT NULL,
    payment_method ENUM('Cash', 'Card', 'UPI', 'Bank Transfer', 'Other') NOT NULL DEFAULT 'Other',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_expense_amount CHECK (amount > 0),
    CONSTRAINT fk_expense_user FOREIGN KEY (user_id)
        REFERENCES `USER`(user_id) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_expense_category FOREIGN KEY (category_id)
        REFERENCES CATEGORY(category_id) ON UPDATE CASCADE ON DELETE RESTRICT,
    INDEX idx_expense_user_date (user_id, expense_date),
    INDEX idx_expense_category_date (category_id, expense_date)
) ENGINE=InnoDB;

CREATE TABLE BUDGET (
    budget_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    category_id BIGINT UNSIGNED NULL,
    amount_limit DECIMAL(12,2) NOT NULL,
    budget_month TINYINT UNSIGNED NOT NULL,
    budget_year SMALLINT UNSIGNED NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_budget_amount CHECK (amount_limit > 0),
    CONSTRAINT chk_budget_month CHECK (budget_month BETWEEN 1 AND 12),
    CONSTRAINT fk_budget_user FOREIGN KEY (user_id)
        REFERENCES `USER`(user_id) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_budget_category FOREIGN KEY (category_id)
        REFERENCES CATEGORY(category_id) ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT uq_user_category_month_year UNIQUE (user_id, category_id, budget_month, budget_year),
    INDEX idx_budget_user_period (user_id, budget_year, budget_month)
) ENGINE=InnoDB;

CREATE TABLE AI_INSIGHT (
    insight_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    period_start DATE NOT NULL,
    period_end DATE NOT NULL,
    summary TEXT NOT NULL,
    recommendations TEXT NULL,
    generated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_insight_period CHECK (period_end >= period_start),
    CONSTRAINT fk_insight_user FOREIGN KEY (user_id)
        REFERENCES `USER`(user_id) ON UPDATE CASCADE ON DELETE CASCADE,
    INDEX idx_insight_user_generated (user_id, generated_at)
) ENGINE=InnoDB;

CREATE TABLE MONTHLY_REPORT (
    report_id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,
    report_month TINYINT UNSIGNED NOT NULL,
    report_year SMALLINT UNSIGNED NOT NULL,
    total_spent DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_report_month CHECK (report_month BETWEEN 1 AND 12),
    CONSTRAINT chk_report_total CHECK (total_spent >= 0),
    CONSTRAINT fk_report_user FOREIGN KEY (user_id)
        REFERENCES `USER`(user_id) ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT uq_report_user_month UNIQUE (user_id, report_month, report_year)
) ENGINE=InnoDB;

-- Demonstration data. Replace sample credentials with real password hashes in production.
INSERT INTO `USER` (user_id, name, email, password_hash) VALUES
(1, 'Hitesh', 'hitesh@example.com', '$2y$10$replace_with_real_password_hash'),
(2, 'Aarav', 'aarav@example.com', '$2y$10$replace_with_real_password_hash');

INSERT INTO CATEGORY (category_id, user_id, name, type, color) VALUES
(1, NULL, 'Food', 'Expense', '#E57373'),
(2, NULL, 'Groceries', 'Expense', '#81C784'),
(3, 1, 'Salary', 'Income', '#64B5F6'),
(4, 2, 'Transport', 'Expense', '#FFB74D');

INSERT INTO EXPENSE (expense_id, user_id, category_id, amount, description, expense_date, payment_method) VALUES
(1, 1, 2, 1250.00, 'Monthly groceries', '2026-10-05', 'UPI'),
(2, 1, 1, 450.00, 'Dinner', '2026-10-12', 'Card'),
(3, 2, 4, 300.00, 'Metro pass', '2026-10-08', 'Cash');

INSERT INTO BUDGET (budget_id, user_id, category_id, amount_limit, budget_month, budget_year) VALUES
(1, 1, 2, 5000.00, 10, 2026),
(2, 1, NULL, 10000.00, 10, 2026),
(3, 2, 4, 2000.00, 10, 2026);

INSERT INTO AI_INSIGHT (insight_id, user_id, period_start, period_end, summary, recommendations) VALUES
(1, 1, '2026-10-01', '2026-10-31', 'Food spending is within the monthly plan.', 'Continue tracking dining expenses.'),
(2, 2, '2026-10-01', '2026-10-31', 'Transport spending remains below budget.', 'Review travel frequency at month end.');

INSERT INTO MONTHLY_REPORT (report_id, user_id, report_month, report_year, total_spent) VALUES
(1, 1, 10, 2026, 1700.00),
(2, 2, 10, 2026, 300.00);

DELIMITER $$

DROP PROCEDURE IF EXISTS sp_cursor_monthly_expense_summary$$
CREATE PROCEDURE sp_cursor_monthly_expense_summary(IN p_month TINYINT UNSIGNED, IN p_year SMALLINT UNSIGNED)
BEGIN
    DECLARE v_done BOOLEAN DEFAULT FALSE;
    DECLARE v_user_id BIGINT UNSIGNED;
    DECLARE v_user_name VARCHAR(100);
    DECLARE v_total DECIMAL(12,2);
    DECLARE cur_users CURSOR FOR
        SELECT u.user_id, u.name, COALESCE(SUM(e.amount), 0.00)
        FROM `USER` u LEFT JOIN EXPENSE e
          ON e.user_id = u.user_id AND MONTH(e.expense_date) = p_month AND YEAR(e.expense_date) = p_year
        GROUP BY u.user_id, u.name ORDER BY u.user_id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;
    IF p_month NOT BETWEEN 1 AND 12 OR p_year < 2000 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Month must be 1-12 and year must be at least 2000';
    END IF;
    DROP TEMPORARY TABLE IF EXISTS tmp_monthly_expense_summary;
    CREATE TEMPORARY TABLE tmp_monthly_expense_summary
        (user_id BIGINT UNSIGNED, user_name VARCHAR(100), month_total DECIMAL(12,2));
    OPEN cur_users;
    read_loop: LOOP
        FETCH cur_users INTO v_user_id, v_user_name, v_total;
        IF v_done THEN LEAVE read_loop; END IF;
        INSERT INTO tmp_monthly_expense_summary VALUES (v_user_id, v_user_name, v_total);
    END LOOP;
    CLOSE cur_users;
    SELECT user_id, user_name, month_total FROM tmp_monthly_expense_summary ORDER BY user_id;
END$$

DROP PROCEDURE IF EXISTS sp_cursor_budget_review$$
CREATE PROCEDURE sp_cursor_budget_review(IN p_month TINYINT UNSIGNED, IN p_year SMALLINT UNSIGNED)
BEGIN
    DECLARE v_done BOOLEAN DEFAULT FALSE;
    DECLARE v_budget_id BIGINT UNSIGNED;
    DECLARE v_user_id BIGINT UNSIGNED;
    DECLARE v_user_name VARCHAR(100);
    DECLARE v_category_name VARCHAR(100);
    DECLARE v_limit DECIMAL(12,2);
    DECLARE v_spent DECIMAL(12,2);
    DECLARE cur_budgets CURSOR FOR
        SELECT b.budget_id, u.user_id, u.name, COALESCE(c.name, 'Overall Budget'), b.amount_limit,
               COALESCE(SUM(e.amount), 0.00)
        FROM BUDGET b JOIN `USER` u ON u.user_id = b.user_id
        LEFT JOIN CATEGORY c ON c.category_id = b.category_id
        LEFT JOIN EXPENSE e ON e.user_id = b.user_id
          AND (b.category_id IS NULL OR e.category_id = b.category_id)
          AND MONTH(e.expense_date) = p_month AND YEAR(e.expense_date) = p_year
        WHERE b.budget_month = p_month AND b.budget_year = p_year
        GROUP BY b.budget_id, u.user_id, u.name, c.name, b.amount_limit ORDER BY b.budget_id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;
    IF p_month NOT BETWEEN 1 AND 12 OR p_year < 2000 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Month must be 1-12 and year must be at least 2000';
    END IF;
    DROP TEMPORARY TABLE IF EXISTS tmp_budget_review;
    CREATE TEMPORARY TABLE tmp_budget_review (
        budget_id BIGINT UNSIGNED, user_id BIGINT UNSIGNED, user_name VARCHAR(100),
        budget_category VARCHAR(100), amount_limit DECIMAL(12,2), actual_spending DECIMAL(12,2),
        budget_status VARCHAR(20));
    OPEN cur_budgets;
    budget_loop: LOOP
        FETCH cur_budgets INTO v_budget_id, v_user_id, v_user_name, v_category_name, v_limit, v_spent;
        IF v_done THEN LEAVE budget_loop; END IF;
        INSERT INTO tmp_budget_review VALUES (v_budget_id, v_user_id, v_user_name, v_category_name,
            v_limit, v_spent, IF(v_spent > v_limit, 'EXCEEDED', 'WITHIN LIMIT'));
    END LOOP;
    CLOSE cur_budgets;
    SELECT * FROM tmp_budget_review ORDER BY budget_id;
END$$

DROP PROCEDURE IF EXISTS sp_add_expense$$
CREATE PROCEDURE sp_add_expense(
    IN p_user_id BIGINT UNSIGNED, IN p_category_id BIGINT UNSIGNED, IN p_amount DECIMAL(12,2),
    IN p_description VARCHAR(255), IN p_expense_date DATE, IN p_payment_method VARCHAR(50),
    OUT p_expense_id BIGINT UNSIGNED, OUT p_status VARCHAR(100))
BEGIN
    DECLARE v_owner_id BIGINT UNSIGNED DEFAULT NULL;
    DECLARE v_category_type VARCHAR(30) DEFAULT NULL;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN ROLLBACK; SET p_expense_id = NULL; SET p_status = 'FAILED: expense was not saved'; RESIGNAL; END;
    SET p_expense_id = NULL;
    IF p_amount IS NULL OR p_amount <= 0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expense amount must be positive'; END IF;
    IF p_expense_date IS NULL OR p_expense_date > CURRENT_DATE() THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expense date is required and cannot be in the future'; END IF;
    IF p_payment_method IS NULL OR TRIM(p_payment_method) = '' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Payment method is required'; END IF;
    SELECT MAX(user_id) INTO v_owner_id FROM `USER` WHERE user_id = p_user_id;
    IF v_owner_id IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'User does not exist'; END IF;
    SELECT MAX(type) INTO v_category_type FROM CATEGORY
      WHERE category_id = p_category_id AND (user_id = p_user_id OR user_id IS NULL);
    IF v_category_type IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Category does not exist or is not available to this user'; END IF;
    IF UPPER(v_category_type) NOT IN ('EXPENSE', 'BOTH') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'An expense must use an Expense or Both category'; END IF;
    START TRANSACTION;
    INSERT INTO EXPENSE (user_id, category_id, amount, description, expense_date, payment_method)
    VALUES (p_user_id, p_category_id, p_amount, p_description, p_expense_date, p_payment_method);
    SET p_expense_id = LAST_INSERT_ID();
    COMMIT;
    SET p_status = 'SUCCESS: expense recorded';
END$$

DROP PROCEDURE IF EXISTS sp_refresh_monthly_report$$
CREATE PROCEDURE sp_refresh_monthly_report(
    IN p_user_id BIGINT UNSIGNED, IN p_month TINYINT UNSIGNED, IN p_year SMALLINT UNSIGNED,
    OUT p_total_spent DECIMAL(12,2), OUT p_status VARCHAR(100))
BEGIN
    DECLARE v_user_id BIGINT UNSIGNED DEFAULT NULL;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN ROLLBACK; SET p_status = 'FAILED: report was not refreshed'; RESIGNAL; END;
    IF p_month NOT BETWEEN 1 AND 12 OR p_year < 2000 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Month must be 1-12 and year at least 2000'; END IF;
    SELECT MAX(user_id) INTO v_user_id FROM `USER` WHERE user_id = p_user_id;
    IF v_user_id IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'User does not exist'; END IF;
    SELECT COALESCE(SUM(amount), 0.00) INTO p_total_spent FROM EXPENSE
      WHERE user_id = p_user_id AND MONTH(expense_date) = p_month AND YEAR(expense_date) = p_year;
    START TRANSACTION;
    INSERT INTO MONTHLY_REPORT (user_id, report_month, report_year, total_spent)
    VALUES (p_user_id, p_month, p_year, p_total_spent)
    ON DUPLICATE KEY UPDATE total_spent = VALUES(total_spent), created_at = CURRENT_TIMESTAMP;
    COMMIT;
    SET p_status = 'SUCCESS: monthly report refreshed';
END$$

DROP FUNCTION IF EXISTS fn_monthly_spending$$
CREATE FUNCTION fn_monthly_spending(p_user_id BIGINT UNSIGNED, p_month TINYINT UNSIGNED, p_year SMALLINT UNSIGNED)
RETURNS DECIMAL(12,2) READS SQL DATA
BEGIN
    DECLARE v_total DECIMAL(12,2) DEFAULT 0.00;
    DECLARE v_user_id BIGINT UNSIGNED DEFAULT NULL;
    IF p_user_id IS NULL OR p_month NOT BETWEEN 1 AND 12 OR p_year < 2000 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Valid user, month (1-12), and year (>=2000) are required';
    END IF;
    SELECT MAX(user_id) INTO v_user_id FROM `USER` WHERE user_id = p_user_id;
    IF v_user_id IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'User does not exist'; END IF;
    SELECT COALESCE(SUM(amount), 0.00) INTO v_total FROM EXPENSE
      WHERE user_id = p_user_id AND MONTH(expense_date) = p_month AND YEAR(expense_date) = p_year;
    RETURN v_total;
END$$

DROP FUNCTION IF EXISTS fn_budget_utilization$$
CREATE FUNCTION fn_budget_utilization(p_user_id BIGINT UNSIGNED, p_month TINYINT UNSIGNED, p_year SMALLINT UNSIGNED)
RETURNS DECIMAL(7,2) READS SQL DATA
BEGIN
    DECLARE v_limit DECIMAL(12,2) DEFAULT 0.00;
    DECLARE v_spent DECIMAL(12,2) DEFAULT 0.00;
    DECLARE v_user_id BIGINT UNSIGNED DEFAULT NULL;
    IF p_user_id IS NULL OR p_month NOT BETWEEN 1 AND 12 OR p_year < 2000 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Valid user, month (1-12), and year (>=2000) are required';
    END IF;
    SELECT MAX(user_id) INTO v_user_id FROM `USER` WHERE user_id = p_user_id;
    IF v_user_id IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'User does not exist'; END IF;
    SELECT COALESCE(SUM(amount_limit), 0.00) INTO v_limit FROM BUDGET
      WHERE user_id = p_user_id AND budget_month = p_month AND budget_year = p_year;
    IF v_limit = 0 THEN RETURN 0.00; END IF;
    SELECT COALESCE(SUM(amount), 0.00) INTO v_spent FROM EXPENSE
      WHERE user_id = p_user_id AND MONTH(expense_date) = p_month AND YEAR(expense_date) = p_year;
    RETURN ROUND((v_spent / v_limit) * 100, 2);
END$$

DROP TRIGGER IF EXISTS trg_expense_before_insert$$
CREATE TRIGGER trg_expense_before_insert BEFORE INSERT ON EXPENSE FOR EACH ROW
BEGIN
    DECLARE v_category_type VARCHAR(30) DEFAULT NULL;
    DECLARE v_category_owner BIGINT UNSIGNED DEFAULT NULL;
    DECLARE v_category_found BOOLEAN DEFAULT TRUE;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_category_found = FALSE;
    IF NEW.amount IS NULL OR NEW.amount <= 0 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expense amount must be greater than zero'; END IF;
    IF NEW.expense_date IS NULL OR NEW.expense_date > CURRENT_DATE() THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expense date cannot be NULL or in the future'; END IF;
    IF NEW.payment_method IS NULL OR TRIM(NEW.payment_method) = '' THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Payment method cannot be empty'; END IF;
    SELECT type, user_id INTO v_category_type, v_category_owner FROM CATEGORY WHERE category_id = NEW.category_id;
    IF NOT v_category_found THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expense category does not exist'; END IF;
    IF UPPER(v_category_type) NOT IN ('EXPENSE', 'BOTH') THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expense must use an Expense or Both category'; END IF;
    IF v_category_owner IS NOT NULL AND v_category_owner <> NEW.user_id THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Personal category belongs to another user'; END IF;
END$$

DROP TRIGGER IF EXISTS trg_expense_after_insert_report$$
CREATE TRIGGER trg_expense_after_insert_report AFTER INSERT ON EXPENSE FOR EACH ROW
BEGIN
    DECLARE v_month TINYINT UNSIGNED;
    DECLARE v_year SMALLINT UNSIGNED;
    SET v_month = MONTH(NEW.expense_date);
    SET v_year = YEAR(NEW.expense_date);
    INSERT INTO MONTHLY_REPORT (user_id, report_month, report_year, total_spent)
    SELECT NEW.user_id, v_month, v_year, SUM(e.amount) FROM EXPENSE e
      WHERE e.user_id = NEW.user_id AND MONTH(e.expense_date) = v_month AND YEAR(e.expense_date) = v_year
      GROUP BY e.user_id
    ON DUPLICATE KEY UPDATE total_spent = VALUES(total_spent), created_at = CURRENT_TIMESTAMP;
END$$

DELIMITER ;

-- Sample relationship queries
SELECT e.expense_id, u.name AS user_name, c.name AS category_name, e.amount, e.expense_date, e.payment_method
FROM EXPENSE e JOIN `USER` u ON u.user_id = e.user_id JOIN CATEGORY c ON c.category_id = e.category_id;

SELECT b.budget_id, u.name AS user_name, COALESCE(c.name, 'Overall Budget') AS budget_category,
       b.amount_limit, b.budget_month, b.budget_year
FROM BUDGET b JOIN `USER` u ON u.user_id = b.user_id LEFT JOIN CATEGORY c ON c.category_id = b.category_id;

SELECT mr.*, u.name AS user_name FROM MONTHLY_REPORT mr JOIN `USER` u ON u.user_id = mr.user_id;
SELECT ai.*, u.name AS user_name FROM AI_INSIGHT ai JOIN `USER` u ON u.user_id = ai.user_id;

-- Phase 4 demonstrations (change sample IDs and period as needed)
CALL sp_cursor_monthly_expense_summary(10, 2026);
CALL sp_cursor_budget_review(10, 2026);
SET @new_expense_id = NULL, @expense_status = NULL;
CALL sp_add_expense(1, 2, 250.00, 'Groceries', '2026-10-15', 'UPI', @new_expense_id, @expense_status);
SELECT @new_expense_id AS expense_id, @expense_status AS status;
SET @report_total = NULL, @report_status = NULL;
CALL sp_refresh_monthly_report(1, 10, 2026, @report_total, @report_status);
SELECT @report_total AS total_spent, @report_status AS status;
SELECT fn_monthly_spending(1, 10, 2026) AS october_spending;
SELECT fn_budget_utilization(1, 10, 2026) AS budget_utilization_percent;
