-- =====================================================================
-- North South University
-- Department of Electrical and Computer Engineering
-- Course: CSE311L - Database Management Systems Lab
-- Group 4: Banking Account & Transaction Management System
-- Database Name: group4_banking
-- Written strictly following CSE311L Lab Manuals 01 - 07
-- =====================================================================

DROP DATABASE IF EXISTS group4_banking;
CREATE DATABASE group4_banking;
USE group4_banking;

-- =====================================================================
-- 1. TABLE CREATION & INTEGRITY CONSTRAINTS (Lab 01, Lab 02, Lab 07)
-- =====================================================================

-- Table 1: CUSTOMER
CREATE TABLE CUSTOMER (
    CustomerID INT AUTO_INCREMENT PRIMARY KEY,
    FirstName VARCHAR(50) NOT NULL,
    LastName VARCHAR(50) NOT NULL,
    Email VARCHAR(100) NOT NULL UNIQUE,
    PhoneNumber VARCHAR(20) NOT NULL,
    Address VARCHAR(255) NOT NULL,
    CreatedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- Table 2: BRANCH
CREATE TABLE BRANCH (
    BranchID INT AUTO_INCREMENT PRIMARY KEY,
    BranchName VARCHAR(100) NOT NULL UNIQUE,
    Location VARCHAR(100) NOT NULL,
    Address VARCHAR(255) NOT NULL,
    PhoneNumber VARCHAR(20) NOT NULL
) ENGINE=InnoDB;

-- Table 3: ACCOUNT
CREATE TABLE ACCOUNT (
    AccountID INT AUTO_INCREMENT PRIMARY KEY,
    AccountNumber VARCHAR(20) NOT NULL UNIQUE,
    AccountType VARCHAR(30) NOT NULL DEFAULT 'Savings',
    Balance DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    OpenDate DATE NOT NULL,
    Status VARCHAR(20) NOT NULL DEFAULT 'Active',
    CustomerID INT NOT NULL,
    BranchID INT NOT NULL,
    CONSTRAINT chk_account_type CHECK (AccountType IN ('Savings', 'Checking', 'Fixed Deposit')),
    CONSTRAINT chk_account_status CHECK (Status IN ('Active', 'Inactive', 'Frozen', 'Closed')),
    CONSTRAINT chk_account_balance CHECK (Balance >= 0.00),
    FOREIGN KEY (CustomerID) REFERENCES CUSTOMER(CustomerID),
    FOREIGN KEY (BranchID) REFERENCES BRANCH(BranchID)
) ENGINE=InnoDB;

-- Table 4: DEPOSIT
CREATE TABLE DEPOSIT (
    DepositID INT AUTO_INCREMENT PRIMARY KEY,
    AccountID INT NOT NULL,
    BranchID INT NOT NULL,
    Amount DECIMAL(15,2) NOT NULL,
    DepositDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PaymentMethod VARCHAR(30) NOT NULL DEFAULT 'Cash',
    CONSTRAINT chk_deposit_amount CHECK (Amount > 0.00),
    CONSTRAINT chk_deposit_method CHECK (PaymentMethod IN ('Cash', 'Cheque', 'Online', 'Wire Transfer')),
    FOREIGN KEY (AccountID) REFERENCES ACCOUNT(AccountID),
    FOREIGN KEY (BranchID) REFERENCES BRANCH(BranchID)
) ENGINE=InnoDB;

-- Table 5: WITHDRAWAL
CREATE TABLE WITHDRAWAL (
    WithdrawalID INT AUTO_INCREMENT PRIMARY KEY,
    AccountID INT NOT NULL,
    BranchID INT NOT NULL,
    Amount DECIMAL(15,2) NOT NULL,
    WithdrawalDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PaymentMethod VARCHAR(30) NOT NULL DEFAULT 'Cash Counter',
    CONSTRAINT chk_withdrawal_amount CHECK (Amount > 0.00),
    CONSTRAINT chk_withdrawal_method CHECK (PaymentMethod IN ('ATM', 'Cash Counter', 'Online', 'Cheque')),
    FOREIGN KEY (AccountID) REFERENCES ACCOUNT(AccountID),
    FOREIGN KEY (BranchID) REFERENCES BRANCH(BranchID)
) ENGINE=InnoDB;

-- Table 6: TRANSFER
CREATE TABLE TRANSFER (
    TransferID INT AUTO_INCREMENT PRIMARY KEY,
    FromAccountID INT NOT NULL,
    ToAccountID INT NOT NULL,
    Amount DECIMAL(15,2) NOT NULL,
    TransferDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Status VARCHAR(20) NOT NULL DEFAULT 'Completed',
    CONSTRAINT chk_transfer_amount CHECK (Amount > 0.00),
    CONSTRAINT chk_transfer_status CHECK (Status IN ('Pending', 'Completed', 'Failed', 'Cancelled')),
    CONSTRAINT chk_transfer_distinct_accounts CHECK (FromAccountID <> ToAccountID),
    FOREIGN KEY (FromAccountID) REFERENCES ACCOUNT(AccountID),
    FOREIGN KEY (ToAccountID) REFERENCES ACCOUNT(AccountID)
) ENGINE=InnoDB;

-- Table 7: LOAN
CREATE TABLE LOAN (
    LoanID INT AUTO_INCREMENT PRIMARY KEY,
    CustomerID INT NOT NULL,
    BranchID INT NOT NULL,
    LoanType VARCHAR(30) NOT NULL,
    LoanAmount DECIMAL(15,2) NOT NULL,
    InterestRate DECIMAL(5,2) NOT NULL,
    StartDate DATE NOT NULL,
    DueDate DATE NOT NULL,
    LoanStatus VARCHAR(20) NOT NULL DEFAULT 'Active',
    CONSTRAINT chk_loan_type CHECK (LoanType IN ('Home Loan', 'Car Loan', 'Personal Loan', 'Business Loan', 'Education Loan')),
    CONSTRAINT chk_loan_status CHECK (LoanStatus IN ('Active', 'Paid Off', 'Defaulted', 'Under Review')),
    CONSTRAINT chk_loan_amount CHECK (LoanAmount > 0.00),
    CONSTRAINT chk_interest_rate CHECK (InterestRate >= 0.00),
    CONSTRAINT chk_loan_dates CHECK (DueDate > StartDate),
    FOREIGN KEY (CustomerID) REFERENCES CUSTOMER(CustomerID),
    FOREIGN KEY (BranchID) REFERENCES BRANCH(BranchID)
) ENGINE=InnoDB;

-- Table 8: PAYMENT (Loan Repayment)
CREATE TABLE PAYMENT (
    PaymentID INT AUTO_INCREMENT PRIMARY KEY,
    LoanID INT NOT NULL,
    AccountID INT NOT NULL,
    Amount DECIMAL(15,2) NOT NULL,
    PaymentDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PaymentMethod VARCHAR(30) NOT NULL DEFAULT 'Auto-Debit',
    CONSTRAINT chk_payment_amount CHECK (Amount > 0.00),
    CONSTRAINT chk_payment_method CHECK (PaymentMethod IN ('Auto-Debit', 'Cheque', 'Online', 'Cash')),
    FOREIGN KEY (LoanID) REFERENCES LOAN(LoanID),
    FOREIGN KEY (AccountID) REFERENCES ACCOUNT(AccountID)
) ENGINE=InnoDB;

-- Table 9: ACCOUNT_AUDIT_LOG (Audit log for balance changes, Lab 06 Part 5)
CREATE TABLE ACCOUNT_AUDIT_LOG (
    LogID INT AUTO_INCREMENT PRIMARY KEY,
    AccountID INT NOT NULL,
    OldBalance DECIMAL(15,2) NOT NULL,
    NewBalance DECIMAL(15,2) NOT NULL,
    ChangeAmount DECIMAL(15,2) NOT NULL,
    ChangeType VARCHAR(20) NOT NULL,
    ChangedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (AccountID) REFERENCES ACCOUNT(AccountID)
) ENGINE=InnoDB;

-- =====================================================================
-- 2. SAMPLE DATA INSERTION (Parent tables first, then child tables)
-- =====================================================================

-- Insert Branches
INSERT INTO BRANCH (BranchID, BranchName, Location, Address, PhoneNumber) VALUES
(1, 'Dhaka Main Corporate Branch', 'Motijheel', '12 Motijheel C/A, Dhaka-1000', '+880-2-9561234'),
(2, 'Gulshan Premier Branch', 'Gulshan-2', 'Plot 45, Road 11, Gulshan-2, Dhaka', '+880-2-9884567'),
(3, 'Dhanmondi Retail Branch', 'Dhanmondi', 'House 27, Road 4, Dhanmondi, Dhaka', '+880-2-9117890'),
(4, 'Uttara Commercial Branch', 'Uttara', 'Sector 3, Jashimuddin Ave, Uttara, Dhaka', '+880-2-8951122');

-- Insert Customers (Customer #7 intentionally has NO account for Q11 failed/edge test)
INSERT INTO CUSTOMER (CustomerID, FirstName, LastName, Email, PhoneNumber, Address) VALUES
(1, 'Tanvir', 'Hossain', 'tanvir.hossain@email.com', '+8801711000001', 'House 14, Road 5, Bashundhara R/A, Dhaka'),
(2, 'Farhana', 'Rahman', 'farhana.rahman@email.com', '+8801811000002', 'Flat 4B, Sector 7, Uttara, Dhaka'),
(3, 'Tahmid', 'Chowdhury', 'tahmid.c@email.com', '+8801911000003', 'Road 12, Banani DOHS, Dhaka'),
(4, 'Sadia', 'Islam', 'sadia.islam@email.com', '+8801611000004', 'Block C, Lalmatia, Dhaka'),
(5, 'Mahir', 'Kamal', 'mahir.kamal@email.com', '+8801511000005', 'Road 8, Dhanmondi, Dhaka'),
(6, 'Nusrat', 'Jahan', 'nusrat.jahan@email.com', '+8801311000006', 'Plot 9, Mirpur DOHS, Dhaka'),
(7, 'Rafiq', 'Ahmed', 'rafiq.ahmed@email.com', '+8801711000007', 'House 22, Road 9, Baridhara, Dhaka');

-- Insert Accounts (Includes multi-account customers, Frozen #8, and Closed #10 for Q12 test)
INSERT INTO ACCOUNT (AccountID, AccountNumber, AccountType, Balance, OpenDate, Status, CustomerID, BranchID) VALUES
(1, 'AC-1001-01', 'Savings', 75000.00, '2024-01-15', 'Active', 1, 1),
(2, 'AC-1001-02', 'Checking', 120000.00, '2024-03-20', 'Active', 1, 1),
(3, 'AC-1002-01', 'Savings', 45000.00, '2024-02-10', 'Active', 2, 2),
(4, 'AC-1002-02', 'Fixed Deposit', 250000.00, '2024-05-01', 'Active', 2, 2),
(5, 'AC-1003-01', 'Checking', 18000.00, '2024-04-12', 'Active', 3, 3),
(6, 'AC-1004-01', 'Savings', 92000.00, '2024-06-18', 'Active', 4, 3),
(7, 'AC-1004-02', 'Checking', 3500.00, '2024-07-22', 'Active', 4, 1),
(8, 'AC-1005-01', 'Savings', 500.00, '2024-08-05', 'Frozen', 5, 4),
(9, 'AC-1006-01', 'Savings', 110000.00, '2024-09-10', 'Active', 6, 4),
(10, 'AC-1006-02', 'Checking', 0.00, '2024-09-15', 'Closed', 6, 4);

-- Insert Deposits
INSERT INTO DEPOSIT (DepositID, AccountID, BranchID, Amount, DepositDate, PaymentMethod) VALUES
(1, 1, 1, 25000.00, '2026-10-02 10:15:00', 'Cash'),
(2, 1, 1, 30000.00, '2026-10-15 14:30:00', 'Online'),
(3, 1, 1, 15000.00, '2026-10-28 11:00:00', 'Cheque'),
(4, 2, 1, 50000.00, '2026-10-05 09:45:00', 'Wire Transfer'),
(5, 2, 1, 22000.00, '2026-10-20 16:15:00', 'Cash'),
(6, 3, 2, 12000.00, '2026-10-10 12:00:00', 'Cash'),
(7, 4, 2, 100000.00, '2026-10-01 10:00:00', 'Online'),
(8, 5, 3, 5000.00, '2026-10-12 11:30:00', 'Cash'),
(9, 6, 3, 40000.00, '2026-10-14 15:00:00', 'Online'),
(10, 9, 4, 65000.00, '2026-10-18 13:20:00', 'Cheque'),
(11, 1, 1, 5000.00, '2026-11-05 10:30:00', 'Online');

-- Insert Withdrawals
INSERT INTO WITHDRAWAL (WithdrawalID, AccountID, BranchID, Amount, WithdrawalDate, PaymentMethod) VALUES
(1, 1, 1, 5000.00, '2026-10-04 11:30:00', 'ATM'),
(2, 1, 1, 20000.00, '2026-10-18 15:45:00', 'Cash Counter'),
(3, 2, 1, 25000.00, '2026-10-08 12:10:00', 'Cheque'),
(4, 2, 1, 28000.00, '2026-10-22 14:00:00', 'Online'),
(5, 3, 2, 8000.00, '2026-10-15 16:30:00', 'ATM'),
(6, 5, 3, 3000.00, '2026-10-16 10:00:00', 'ATM'),
(7, 6, 3, 2000.00, '2026-10-25 11:15:00', 'ATM'),
(8, 7, 1, 1500.00, '2026-10-26 13:40:00', 'ATM');

-- Insert Transfers
INSERT INTO TRANSFER (TransferID, FromAccountID, ToAccountID, Amount, TransferDate, Status) VALUES
(1, 1, 3, 4000.00, '2026-10-06 14:00:00', 'Completed'),
(2, 2, 5, 10000.00, '2026-10-12 11:20:00', 'Completed'),
(3, 3, 1, 2500.00, '2026-10-16 10:15:00', 'Completed'),
(4, 2, 6, 15000.00, '2026-10-24 16:00:00', 'Completed'),
(5, 6, 1, 3000.00, '2026-10-27 12:45:00', 'Completed'),
(6, 1, 2, 8000.00, '2026-10-30 09:30:00', 'Completed'),
(7, 1, 3, 1200.00, '2026-11-08 11:00:00', 'Completed');

-- Insert Loans
INSERT INTO LOAN (LoanID, CustomerID, BranchID, LoanType, LoanAmount, InterestRate, StartDate, DueDate, LoanStatus) VALUES
(1, 1, 1, 'Home Loan', 2500000.00, 8.50, '2024-01-01', '2034-01-01', 'Active'),
(2, 2, 2, 'Car Loan', 800000.00, 9.00, '2024-03-01', '2029-03-01', 'Active'),
(3, 3, 3, 'Personal Loan', 150000.00, 11.50, '2024-05-15', '2025-05-15', 'Defaulted'),
(4, 4, 3, 'Business Loan', 1200000.00, 10.00, '2023-06-01', '2026-06-01', 'Active'),
(5, 5, 4, 'Education Loan', 300000.00, 7.50, '2023-01-10', '2025-01-10', 'Active'),
(6, 6, 4, 'Personal Loan', 50000.00, 12.00, '2024-08-01', '2025-02-01', 'Active');

-- Insert Payments (Loan Repayments)
INSERT INTO PAYMENT (PaymentID, LoanID, AccountID, Amount, PaymentDate, PaymentMethod) VALUES
(1, 1, 1, 35000.00, '2026-10-05 10:00:00', 'Auto-Debit'),
(2, 1, 1, 35000.00, '2026-11-05 10:00:00', 'Auto-Debit'),
(3, 2, 3, 18000.00, '2026-10-10 11:00:00', 'Auto-Debit'),
(4, 3, 5, 20000.00, '2024-08-20 14:00:00', 'Cash'),
(5, 4, 6, 50000.00, '2026-10-15 12:00:00', 'Online'),
(6, 5, 8, 40000.00, '2024-02-15 09:30:00', 'Cheque');

-- =====================================================================
-- 3. STORED FUNCTIONS (Question 13 Requirement + Supporting Functions)
-- Written using Lab 06 Part 4 syntax (READS SQL DATA / DETERMINISTIC)
-- =====================================================================

DELIMITER $$

-- Q13 Function: Total withdrawn from an account in a given month
-- Reads only WITHDRAWAL (never counts DEPOSIT); returns 0.00 if no withdrawals.
DROP FUNCTION IF EXISTS fn_MonthlyWithdrawalTotal$$
CREATE FUNCTION fn_MonthlyWithdrawalTotal(p_AccountID INT, p_Month INT)
RETURNS DECIMAL(15,2)
READS SQL DATA
BEGIN
    DECLARE v_TotalWithdrawn DECIMAL(15,2);

    SELECT SUM(Amount) INTO v_TotalWithdrawn
    FROM WITHDRAWAL
    WHERE AccountID = p_AccountID
      AND MONTH(WithdrawalDate) = p_Month;

    RETURN IFNULL(v_TotalWithdrawn, 0.00);
END$$

-- Q13 Helper Function (Pure Calculation, Lab 06 Task 19 style):
-- Flags monthly withdrawals >= 25,000.00 as 'UNUSUAL', otherwise 'NORMAL'.
DROP FUNCTION IF EXISTS fn_WithdrawalStatus$$
CREATE FUNCTION fn_WithdrawalStatus(p_Total DECIMAL(15,2))
RETURNS VARCHAR(20)
DETERMINISTIC
BEGIN
    DECLARE v_Status VARCHAR(20);

    IF p_Total >= 25000.00 THEN
        SET v_Status = 'UNUSUAL';
    ELSE
        SET v_Status = 'NORMAL';
    END IF;

    RETURN v_Status;
END$$

-- Supporting Function (Lab 06 Task 19 style):
-- Checks whether an unpaid loan is past its DueDate.
DROP FUNCTION IF EXISTS fn_LoanDueStatus$$
CREATE FUNCTION fn_LoanDueStatus(p_DueDate DATE, p_Outstanding DECIMAL(15,2))
RETURNS VARCHAR(20)
READS SQL DATA
BEGIN
    DECLARE v_Status VARCHAR(20);

    IF p_DueDate < NOW() AND p_Outstanding > 0.00 THEN
        SET v_Status = 'Overdue';
    ELSE
        SET v_Status = 'Not Overdue';
    END IF;

    RETURN v_Status;
END$$

-- Supporting Function: Calculate outstanding loan balance for a specific loan
DROP FUNCTION IF EXISTS fn_CalculateOutstandingLoan$$
CREATE FUNCTION fn_CalculateOutstandingLoan(p_LoanID INT)
RETURNS DECIMAL(15,2)
READS SQL DATA
BEGIN
    DECLARE v_LoanAmount DECIMAL(15,2);
    DECLARE v_TotalPaid DECIMAL(15,2);
    DECLARE v_Outstanding DECIMAL(15,2);

    SELECT LoanAmount INTO v_LoanAmount
    FROM LOAN
    WHERE LoanID = p_LoanID;

    IF v_LoanAmount IS NULL THEN
        RETURN 0.00;
    END IF;

    SELECT IFNULL(SUM(Amount), 0.00) INTO v_TotalPaid
    FROM PAYMENT
    WHERE LoanID = p_LoanID;

    SET v_Outstanding = v_LoanAmount - v_TotalPaid;
    IF v_Outstanding < 0.00 THEN
        SET v_Outstanding = 0.00;
    END IF;

    RETURN v_Outstanding;
END$$

-- Supporting Function: Total active balance across all accounts of a customer
DROP FUNCTION IF EXISTS fn_GetCustomerTotalBalance$$
CREATE FUNCTION fn_GetCustomerTotalBalance(p_CustomerID INT)
RETURNS DECIMAL(15,2)
READS SQL DATA
BEGIN
    DECLARE v_TotalBal DECIMAL(15,2);

    SELECT SUM(Balance) INTO v_TotalBal
    FROM ACCOUNT
    WHERE CustomerID = p_CustomerID
      AND Status = 'Active';

    RETURN IFNULL(v_TotalBal, 0.00);
END$$

DELIMITER ;

-- =====================================================================
-- 4. VIEWS (Question 11 Requirement — Lab 06 Part 2)
-- =====================================================================

-- Q11 View: Customers together with their accounts and balances.
-- Uses LEFT JOIN so customers with NO account (Customer #7 Rafiq Ahmed)
-- still appear to tellers with 'No Account' and 0.00 balance.
CREATE OR REPLACE VIEW v_CustomerAccountSummary AS
SELECT
    c.CustomerID,
    CONCAT(c.FirstName, ' ', c.LastName) AS CustomerFullName,
    c.Email,
    c.PhoneNumber,
    a.AccountID,
    a.AccountNumber,
    a.AccountType,
    COALESCE(a.Balance, 0.00) AS Balance,
    COALESCE(a.Status, 'No Account') AS AccountStatus,
    b.BranchName,
    b.Location AS BranchLocation
FROM CUSTOMER c
LEFT JOIN ACCOUNT a ON c.CustomerID = a.CustomerID
LEFT JOIN BRANCH b ON a.BranchID = b.BranchID;

-- Supporting View: Outstanding Loan & Repayment Status (supports Q6.3, Q9, Q15)
CREATE OR REPLACE VIEW v_OutstandingLoanReport AS
SELECT
    l.LoanID,
    c.CustomerID,
    CONCAT(c.FirstName, ' ', c.LastName) AS BorrowerName,
    c.PhoneNumber,
    l.LoanType,
    l.LoanAmount,
    COALESCE(SUM(p.Amount), 0.00) AS TotalPaid,
    l.LoanAmount - COALESCE(SUM(p.Amount), 0.00) AS OutstandingBalance,
    l.DueDate,
    l.LoanStatus,
    fn_LoanDueStatus(l.DueDate, l.LoanAmount - COALESCE(SUM(p.Amount), 0.00)) AS DueStatus
FROM LOAN l
JOIN CUSTOMER c ON l.CustomerID = c.CustomerID
LEFT JOIN PAYMENT p ON l.LoanID = p.LoanID
GROUP BY l.LoanID, c.CustomerID, c.FirstName, c.LastName, c.PhoneNumber,
         l.LoanType, l.LoanAmount, l.DueDate, l.LoanStatus;

-- =====================================================================
-- 5. STORED PROCEDURES (Question 12 Requirement — Lab 06 Part 3 & Lab 07)
-- =====================================================================

DELIMITER $$

-- Q12 Stored Procedure: Atomic Deposit with Validation
-- Inserts into DEPOSIT and updates ACCOUNT.Balance together in one transaction.
-- Refuses negative/zero amounts, closed/inactive accounts, and unknown accounts.
DROP PROCEDURE IF EXISTS sp_MakeDeposit$$
CREATE PROCEDURE sp_MakeDeposit(
    IN p_AccountID INT,
    IN p_BranchID INT,
    IN p_Amount DECIMAL(15,2),
    IN p_PaymentMethod VARCHAR(30)
)
BEGIN
    DECLARE v_AccountStatus VARCHAR(20);
    DECLARE v_BranchCount INT DEFAULT 0;

    -- 1. Refuse zero or negative deposit amounts
    IF p_Amount IS NULL OR p_Amount <= 0.00 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Deposit refused: Amount must be greater than zero.';
    END IF;

    START TRANSACTION;

    -- 2. Lock and verify account exists and is Active (Lab 07 FOR UPDATE)
    SELECT Status INTO v_AccountStatus
    FROM ACCOUNT
    WHERE AccountID = p_AccountID
    FOR UPDATE;

    IF v_AccountStatus IS NULL THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Deposit refused: Unknown account ID.';
    END IF;

    IF v_AccountStatus <> 'Active' THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Deposit refused: Account is not Active (Closed, Frozen, or Inactive).';
    END IF;

    -- 3. Verify branch exists
    SELECT COUNT(*) INTO v_BranchCount
    FROM BRANCH
    WHERE BranchID = p_BranchID;

    IF v_BranchCount = 0 THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Deposit refused: Unknown branch ID.';
    END IF;

    -- 4. Insert deposit record and update account balance together
    INSERT INTO DEPOSIT (AccountID, BranchID, Amount, DepositDate, PaymentMethod)
    VALUES (p_AccountID, p_BranchID, p_Amount, NOW(), p_PaymentMethod);

    UPDATE ACCOUNT
    SET Balance = Balance + p_Amount
    WHERE AccountID = p_AccountID;

    COMMIT;

    -- 5. Show updated account row
    SELECT AccountID, AccountNumber, Balance, Status
    FROM ACCOUNT
    WHERE AccountID = p_AccountID;
END$$

-- Supporting Stored Procedure (Q3 & Q4): Atomic Fund Transfer
DROP PROCEDURE IF EXISTS sp_PerformFundTransfer$$
CREATE PROCEDURE sp_PerformFundTransfer(
    IN p_FromAccountID INT,
    IN p_ToAccountID INT,
    IN p_Amount DECIMAL(15,2)
)
BEGIN
    DECLARE v_SenderStatus VARCHAR(20);
    DECLARE v_ReceiverStatus VARCHAR(20);
    DECLARE v_SenderBalance DECIMAL(15,2);

    IF p_FromAccountID = p_ToAccountID THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Transfer refused: Origin and destination accounts cannot be the same.';
    END IF;

    IF p_Amount IS NULL OR p_Amount <= 0.00 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Transfer refused: Amount must be greater than zero.';
    END IF;

    START TRANSACTION;

    SELECT Balance, Status INTO v_SenderBalance, v_SenderStatus
    FROM ACCOUNT
    WHERE AccountID = p_FromAccountID
    FOR UPDATE;

    IF v_SenderStatus IS NULL OR v_SenderStatus <> 'Active' THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Transfer refused: Sender account is invalid or not Active.';
    END IF;

    IF v_SenderBalance < p_Amount THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Transfer refused: Insufficient funds in sender account.';
    END IF;

    SELECT Status INTO v_ReceiverStatus
    FROM ACCOUNT
    WHERE AccountID = p_ToAccountID
    FOR UPDATE;

    IF v_ReceiverStatus IS NULL OR v_ReceiverStatus <> 'Active' THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Transfer refused: Receiver account is invalid or not Active.';
    END IF;

    UPDATE ACCOUNT SET Balance = Balance - p_Amount WHERE AccountID = p_FromAccountID;
    UPDATE ACCOUNT SET Balance = Balance + p_Amount WHERE AccountID = p_ToAccountID;

    INSERT INTO TRANSFER (FromAccountID, ToAccountID, Amount, TransferDate, Status)
    VALUES (p_FromAccountID, p_ToAccountID, p_Amount, NOW(), 'Completed');

    COMMIT;
END$$

DELIMITER ;

-- =====================================================================
-- 6. TRIGGERS (Question 14 Requirement — Lab 06 Part 5)
-- =====================================================================

DELIMITER $$

-- Q14 Trigger: Prevent any account balance from going below zero
DROP TRIGGER IF EXISTS trg_PreventNegativeBalance$$
CREATE TRIGGER trg_PreventNegativeBalance
BEFORE UPDATE ON ACCOUNT
FOR EACH ROW
BEGIN
    IF NEW.Balance < 0.00 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Overdraw rejected: Account balance cannot go below zero.';
    END IF;
END$$

-- Supporting Trigger: Audit account balance changes into ACCOUNT_AUDIT_LOG
DROP TRIGGER IF EXISTS trg_AuditAccountBalanceChange$$
CREATE TRIGGER trg_AuditAccountBalanceChange
AFTER UPDATE ON ACCOUNT
FOR EACH ROW
BEGIN
    DECLARE v_ChangeType VARCHAR(20);

    IF OLD.Balance <> NEW.Balance THEN
        IF NEW.Balance > OLD.Balance THEN
            SET v_ChangeType = 'CREDIT';
        ELSE
            SET v_ChangeType = 'DEBIT';
        END IF;

        INSERT INTO ACCOUNT_AUDIT_LOG (
            AccountID,
            OldBalance,
            NewBalance,
            ChangeAmount,
            ChangeType,
            ChangedAt
        ) VALUES (
            NEW.AccountID,
            OLD.Balance,
            NEW.Balance,
            NEW.Balance - OLD.Balance,
            v_ChangeType,
            NOW()
        );
    END IF;
END$$

DELIMITER ;

-- =====================================================================
-- 7. GRANT AND USER PRIVILEGES (Question 15 Requirement — Lab 07 Part 6)
-- Roles required by Group 4: bank_teller & loan_officer
-- =====================================================================

DROP USER IF EXISTS 'bank_teller'@'localhost';
DROP USER IF EXISTS 'loan_officer'@'localhost';

CREATE USER 'bank_teller'@'localhost' IDENTIFIED BY 'TellerPass2026!';
CREATE USER 'loan_officer'@'localhost' IDENTIFIED BY 'LoanPass2026!';

-- Bank Teller: Can view customers/accounts/branches and record deposits/withdrawals.
-- CANNOT read or modify LOAN or PAYMENT data.
GRANT SELECT ON group4_banking.CUSTOMER TO 'bank_teller'@'localhost';
GRANT SELECT, UPDATE ON group4_banking.ACCOUNT TO 'bank_teller'@'localhost';
GRANT SELECT ON group4_banking.BRANCH TO 'bank_teller'@'localhost';
GRANT SELECT, INSERT ON group4_banking.DEPOSIT TO 'bank_teller'@'localhost';
GRANT SELECT, INSERT ON group4_banking.WITHDRAWAL TO 'bank_teller'@'localhost';
GRANT SELECT ON group4_banking.v_CustomerAccountSummary TO 'bank_teller'@'localhost';

-- Loan Officer: Can read/manage LOAN and PAYMENT records and view customers/branches.
-- CANNOT delete transactions (DEPOSIT, WITHDRAWAL, TRANSFER, PAYMENT) or modify accounts.
GRANT SELECT ON group4_banking.CUSTOMER TO 'loan_officer'@'localhost';
GRANT SELECT ON group4_banking.BRANCH TO 'loan_officer'@'localhost';
GRANT SELECT, INSERT, UPDATE ON group4_banking.LOAN TO 'loan_officer'@'localhost';
GRANT SELECT, INSERT ON group4_banking.PAYMENT TO 'loan_officer'@'localhost';
GRANT SELECT ON group4_banking.v_OutstandingLoanReport TO 'loan_officer'@'localhost';

FLUSH PRIVILEGES;

-- =====================================================================
-- END OF DATABASE SCRIPT
-- =====================================================================
