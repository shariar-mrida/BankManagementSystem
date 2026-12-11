-- =====================================================================
-- CSE311L Group 4 — Banking Account & Transaction Management System
-- Complete SQL Queries & Test Suite for All 15 Questions (Part 1 & Part 2)
-- Written strictly following CSE311L Lab Manuals 01 - 07
-- Run AFTER importing database/group4_banking.sql
-- =====================================================================

USE group4_banking;

-- =====================================================================
-- PART 1 — CORE DATABASE QUESTIONS (Q1 - Q10)
-- =====================================================================

-- ---------------------------------------------------------------------
-- Q1: How will you represent customers having multiple accounts?
-- (1-to-Many relationship: CUSTOMER.CustomerID -> ACCOUNT.CustomerID)
-- ---------------------------------------------------------------------
-- Q1a: Count of accounts and total balance per customer (Lab 04 LEFT JOIN)
SELECT
    c.CustomerID,
    CONCAT(c.FirstName, ' ', c.LastName) AS CustomerName,
    COUNT(a.AccountID) AS TotalAccounts,
    COALESCE(SUM(a.Balance), 0.00) AS CombinedBalance
FROM CUSTOMER c
LEFT JOIN ACCOUNT a ON c.CustomerID = a.CustomerID
GROUP BY c.CustomerID, c.FirstName, c.LastName
ORDER BY TotalAccounts DESC, CombinedBalance DESC;

-- Q1b: Individual accounts belonging to each customer (Lab 04 JOIN)
SELECT
    c.CustomerID,
    CONCAT(c.FirstName, ' ', c.LastName) AS CustomerName,
    a.AccountNumber,
    a.AccountType,
    a.Balance,
    a.Status
FROM CUSTOMER c
JOIN ACCOUNT a ON c.CustomerID = a.CustomerID
ORDER BY c.CustomerID, a.AccountID;

-- ---------------------------------------------------------------------
-- Q2: How will you maintain accurate account balances?
-- Demonstrates balance tracking against deposits, withdrawals, and transfers
-- using correlated subqueries in SELECT (Lab 05 Task 14).
-- ---------------------------------------------------------------------
SELECT
    a.AccountID,
    a.AccountNumber,
    a.AccountType,
    a.Status,
    a.Balance AS StoredBalance,
    COALESCE((SELECT SUM(d.Amount)
              FROM DEPOSIT d
              WHERE d.AccountID = a.AccountID), 0.00) AS TotalDeposits,
    COALESCE((SELECT SUM(w.Amount)
              FROM WITHDRAWAL w
              WHERE w.AccountID = a.AccountID), 0.00) AS TotalWithdrawals,
    COALESCE((SELECT SUM(t.Amount)
              FROM TRANSFER t
              WHERE t.ToAccountID = a.AccountID
                AND t.Status = 'Completed'), 0.00) AS TransfersIn,
    COALESCE((SELECT SUM(t.Amount)
              FROM TRANSFER t
              WHERE t.FromAccountID = a.AccountID
                AND t.Status = 'Completed'), 0.00) AS TransfersOut
FROM ACCOUNT a
ORDER BY a.AccountID;

-- ---------------------------------------------------------------------
-- Q3: How will you perform a money transfer using a transaction?
-- Uses START TRANSACTION, SELECT ... FOR UPDATE, UPDATE, INSERT, COMMIT
-- (Lab 07 Tasks 1 & 7).
-- ---------------------------------------------------------------------
START TRANSACTION;
SELECT AccountID, Balance FROM ACCOUNT WHERE AccountID IN (1, 3) FOR UPDATE;
UPDATE ACCOUNT SET Balance = Balance - 5000.00 WHERE AccountID = 1 AND Status = 'Active' AND Balance >= 5000.00;
UPDATE ACCOUNT SET Balance = Balance + 5000.00 WHERE AccountID = 3 AND Status = 'Active';
INSERT INTO TRANSFER (FromAccountID, ToAccountID, Amount, TransferDate, Status)
VALUES (1, 3, 5000.00, NOW(), 'Completed');
COMMIT;

-- Verify:
SELECT AccountID, AccountNumber, Balance FROM ACCOUNT WHERE AccountID IN (1, 3) ORDER BY AccountID;

-- ---------------------------------------------------------------------
-- Q4: What happens if the transfer fails halfway?
-- Demonstrates ROLLBACK restoring the debited account (Lab 07 Task 2).
-- ---------------------------------------------------------------------
START TRANSACTION;
-- Step 1: Debit sender Account #1
UPDATE ACCOUNT SET Balance = Balance - 10000.00 WHERE AccountID = 1;
-- Step 2: Failure occurs before crediting destination -> undo everything
ROLLBACK;

-- Verify Account #1 balance is unchanged:
SELECT AccountID, AccountNumber, Balance FROM ACCOUNT WHERE AccountID = 1;

-- ---------------------------------------------------------------------
-- Q5: How will you prevent invalid transactions?
-- Enforced via CHECK constraints (Amount > 0, Balance >= 0,
-- FromAccountID <> ToAccountID), FOREIGN KEY constraints,
-- sp_MakeDeposit validation, and trg_PreventNegativeBalance trigger.
-- Constraint violation tests (Lab 02 Practice 1e & Lab 07 Task 4):
-- ---------------------------------------------------------------------
-- Test 1: Negative deposit amount -> Fails CHECK (chk_deposit_amount)
-- INSERT INTO DEPOSIT (AccountID, BranchID, Amount, PaymentMethod) VALUES (1, 1, -500.00, 'Cash');

-- Test 2: Self-transfer -> Fails CHECK (chk_transfer_distinct_accounts)
-- INSERT INTO TRANSFER (FromAccountID, ToAccountID, Amount, Status) VALUES (1, 1, 1000.00, 'Completed');

-- Test 3: Unknown account -> Fails FOREIGN KEY constraint (Error 1452)
-- INSERT INTO DEPOSIT (AccountID, BranchID, Amount, PaymentMethod) VALUES (999, 1, 1000.00, 'Cash');

-- Test 4: Overdraw account -> Blocked by trigger trg_PreventNegativeBalance (Error 1644)
-- UPDATE ACCOUNT SET Balance = Balance - 999999.00 WHERE AccountID = 5;

-- Check valid accounts currently protected:
SELECT AccountID, AccountNumber, AccountType, Balance, Status
FROM ACCOUNT
ORDER BY AccountID;

-- ---------------------------------------------------------------------
-- Q6: Queries for transaction history, customer accounts, loan status,
--     and suspicious transactions.
-- ---------------------------------------------------------------------

-- Q6.1: Unified Transaction History for Account #1 (Lab 05 Derived Table + UNION ALL)
SELECT AccountID, TxnDate, TransactionType, Amount, Details
FROM (
    SELECT AccountID, DepositDate AS TxnDate, 'Deposit' AS TransactionType, Amount, PaymentMethod AS Details
    FROM DEPOSIT
    UNION ALL
    SELECT AccountID, WithdrawalDate, 'Withdrawal', Amount, PaymentMethod
    FROM WITHDRAWAL
    UNION ALL
    SELECT FromAccountID, TransferDate, 'Transfer Sent', Amount, CONCAT('To Account #', ToAccountID)
    FROM TRANSFER
    WHERE Status = 'Completed'
    UNION ALL
    SELECT ToAccountID, TransferDate, 'Transfer Received', Amount, CONCAT('From Account #', FromAccountID)
    FROM TRANSFER
    WHERE Status = 'Completed'
) AS History
WHERE AccountID = 1
ORDER BY TxnDate DESC;

-- Q6.2: All Customer Accounts (Lab 04 3-table JOIN)
SELECT
    c.CustomerID,
    CONCAT(c.FirstName, ' ', c.LastName) AS CustomerName,
    a.AccountNumber,
    a.AccountType,
    a.Balance,
    a.Status,
    b.BranchName
FROM CUSTOMER c
JOIN ACCOUNT a ON c.CustomerID = a.CustomerID
JOIN BRANCH b ON a.BranchID = b.BranchID
ORDER BY c.CustomerID, a.AccountID;

-- Q6.3: Loan Status Summary (using View from Lab 06)
SELECT * FROM v_OutstandingLoanReport ORDER BY DueDate;

-- Q6.4: Suspicious / High-Value Transactions (>= BDT 20,000) (Lab 05 UNION ALL)
SELECT 'Deposit' AS TxnType, AccountID, Amount, DepositDate AS TxnDate, PaymentMethod AS Details
FROM DEPOSIT
WHERE Amount >= 20000
UNION ALL
SELECT 'Withdrawal', AccountID, Amount, WithdrawalDate, PaymentMethod
FROM WITHDRAWAL
WHERE Amount >= 20000
UNION ALL
SELECT 'Transfer', FromAccountID, Amount, TransferDate, CONCAT('To Account #', ToAccountID)
FROM TRANSFER
WHERE Amount >= 20000 AND Status = 'Completed'
ORDER BY TxnDate DESC;

-- ---------------------------------------------------------------------
-- Q7: Demonstrate COMMIT and ROLLBACK with a realistic example (Lab 07).
-- ---------------------------------------------------------------------
-- Example A (COMMIT): Valid BDT 2,500 transfer from Account #1 to Account #5
START TRANSACTION;
UPDATE ACCOUNT SET Balance = Balance - 2500.00 WHERE AccountID = 1;
UPDATE ACCOUNT SET Balance = Balance + 2500.00 WHERE AccountID = 5;
INSERT INTO TRANSFER (FromAccountID, ToAccountID, Amount, TransferDate, Status)
VALUES (1, 5, 2500.00, NOW(), 'Completed');
COMMIT;

-- Example B (ROLLBACK): Attempted BDT 50,000 transfer from Account #5 (insufficient funds)
START TRANSACTION;
UPDATE ACCOUNT SET Balance = Balance + 50000.00 WHERE AccountID = 1;
-- Insufficient funds detected on Account #5 -> undo entire transaction
ROLLBACK;

-- ---------------------------------------------------------------------
-- Q8: Identify customers with unusually frequent or high-value transactions
--     (October 2026: >= 5 outgoing txns OR >= BDT 50,000 total outgoing)
--     (Lab 04 GROUP BY/HAVING + Lab 05 Derived Table + Lab 06 BETWEEN)
-- ---------------------------------------------------------------------
SELECT
    c.CustomerID,
    CONCAT(c.FirstName, ' ', c.LastName) AS CustomerName,
    COUNT(*) AS OutgoingTransactionCount,
    SUM(t.Amount) AS TotalOutgoing
FROM CUSTOMER c
JOIN ACCOUNT a ON a.CustomerID = c.CustomerID
JOIN (
    SELECT AccountID, Amount, WithdrawalDate AS TxnDate
    FROM WITHDRAWAL
    UNION ALL
    SELECT FromAccountID, Amount, TransferDate
    FROM TRANSFER
    WHERE Status = 'Completed'
) AS t ON t.AccountID = a.AccountID
WHERE t.TxnDate BETWEEN '2026-10-01 00:00:00' AND '2026-10-31 23:59:59'
GROUP BY c.CustomerID, c.FirstName, c.LastName
HAVING COUNT(*) >= 5 OR SUM(t.Amount) >= 50000
ORDER BY TotalOutgoing DESC;

-- ---------------------------------------------------------------------
-- Q9: Identify customers with outstanding loans and overdue payments
--     (Lab 04 LEFT JOIN + GROUP BY + HAVING + Lab 06 Function)
-- ---------------------------------------------------------------------
-- Q9a: All outstanding loans with Overdue / Not Overdue status
SELECT
    l.LoanID,
    c.CustomerID,
    CONCAT(c.FirstName, ' ', c.LastName) AS BorrowerName,
    l.LoanType,
    l.LoanAmount,
    COALESCE(SUM(p.Amount), 0.00) AS TotalPaid,
    l.LoanAmount - COALESCE(SUM(p.Amount), 0.00) AS OutstandingAmount,
    l.DueDate,
    fn_LoanDueStatus(l.DueDate, l.LoanAmount - COALESCE(SUM(p.Amount), 0.00)) AS PaymentStatus
FROM LOAN l
JOIN CUSTOMER c ON c.CustomerID = l.CustomerID
LEFT JOIN PAYMENT p ON p.LoanID = l.LoanID
WHERE l.LoanStatus IN ('Active', 'Defaulted')
GROUP BY l.LoanID, c.CustomerID, c.FirstName, c.LastName, l.LoanType, l.LoanAmount, l.DueDate
HAVING l.LoanAmount - COALESCE(SUM(p.Amount), 0.00) > 0
ORDER BY l.DueDate;

-- Q9b: Only overdue loans (DueDate earlier than NOW())
SELECT
    l.LoanID,
    c.CustomerID,
    CONCAT(c.FirstName, ' ', c.LastName) AS BorrowerName,
    l.LoanType,
    l.LoanAmount,
    COALESCE(SUM(p.Amount), 0.00) AS TotalPaid,
    l.LoanAmount - COALESCE(SUM(p.Amount), 0.00) AS OutstandingAmount,
    l.DueDate
FROM LOAN l
JOIN CUSTOMER c ON c.CustomerID = l.CustomerID
LEFT JOIN PAYMENT p ON p.LoanID = l.LoanID
WHERE l.LoanStatus IN ('Active', 'Defaulted')
  AND l.DueDate < NOW()
GROUP BY l.LoanID, c.CustomerID, c.FirstName, c.LastName, l.LoanType, l.LoanAmount, l.DueDate
HAVING l.LoanAmount - COALESCE(SUM(p.Amount), 0.00) > 0
ORDER BY l.DueDate;

-- ---------------------------------------------------------------------
-- Q10: Generate a monthly account statement (October 2026) showing
--      deposits, withdrawals, transfers, and closing balance
--      (Lab 05 Correlated Subqueries + Lab 06 BETWEEN)
-- ---------------------------------------------------------------------
SELECT
    a.AccountID,
    a.AccountNumber,
    CONCAT(c.FirstName, ' ', c.LastName) AS AccountHolder,
    '2026-10' AS StatementMonth,
    COALESCE((SELECT SUM(d.Amount)
              FROM DEPOSIT d
              WHERE d.AccountID = a.AccountID
                AND d.DepositDate BETWEEN '2026-10-01 00:00:00' AND '2026-10-31 23:59:59'), 0.00) AS MonthlyDeposits,
    COALESCE((SELECT SUM(w.Amount)
              FROM WITHDRAWAL w
              WHERE w.AccountID = a.AccountID
                AND w.WithdrawalDate BETWEEN '2026-10-01 00:00:00' AND '2026-10-31 23:59:59'), 0.00) AS MonthlyWithdrawals,
    COALESCE((SELECT SUM(t.Amount)
              FROM TRANSFER t
              WHERE t.ToAccountID = a.AccountID
                AND t.Status = 'Completed'
                AND t.TransferDate BETWEEN '2026-10-01 00:00:00' AND '2026-10-31 23:59:59'), 0.00) AS TransfersReceived,
    COALESCE((SELECT SUM(t.Amount)
              FROM TRANSFER t
              WHERE t.FromAccountID = a.AccountID
                AND t.Status = 'Completed'
                AND t.TransferDate BETWEEN '2026-10-01 00:00:00' AND '2026-10-31 23:59:59'), 0.00) AS TransfersSent,
    a.Balance AS ClosingBalance
FROM ACCOUNT a
JOIN CUSTOMER c ON c.CustomerID = a.CustomerID
ORDER BY a.AccountID;


-- =====================================================================
-- PART 2 — ADVANCED QUERIES & TEST CASES (Q11 - Q15)
-- =====================================================================

-- ---------------------------------------------------------------------
-- Q11: VIEW (v_CustomerAccountSummary — Lab 06 Part 2)
-- ---------------------------------------------------------------------
-- 1) View all customers with their accounts and balances:
SELECT * FROM v_CustomerAccountSummary ORDER BY CustomerID, AccountID;

-- 2) Customers who hold several accounts (2 or more):
SELECT CustomerID, CustomerFullName, COUNT(AccountID) AS AccountCount, SUM(Balance) AS TotalBalance
FROM v_CustomerAccountSummary
WHERE AccountID IS NOT NULL
GROUP BY CustomerID, CustomerFullName
HAVING COUNT(AccountID) > 1
ORDER BY AccountCount DESC;

-- 3) Customers who hold the most money:
SELECT CustomerID, CustomerFullName, COUNT(AccountID) AS AccountCount, SUM(Balance) AS TotalBalance
FROM v_CustomerAccountSummary
GROUP BY CustomerID, CustomerFullName
ORDER BY TotalBalance DESC;

-- Successful Test (Customer #1 with two accounts appears with both and correct balances):
SELECT * FROM v_CustomerAccountSummary WHERE CustomerID = 1;

-- Failed / Edge Test (Customer #7 with NO account still appears with 'No Account' and 0.00):
SELECT * FROM v_CustomerAccountSummary WHERE CustomerID = 7;

-- ---------------------------------------------------------------------
-- Q12: STORED PROCEDURE (sp_MakeDeposit — Lab 06 Part 3 & Lab 07)
-- ---------------------------------------------------------------------
-- Successful Test: Deposit BDT 5,000 into Active Account #1
SELECT AccountID, Balance FROM ACCOUNT WHERE AccountID = 1;
CALL sp_MakeDeposit(1, 1, 5000.00, 'Cash');
SELECT * FROM DEPOSIT WHERE AccountID = 1 ORDER BY DepositID DESC LIMIT 1;

-- Failed Test 1: Negative amount (MUST be refused; nothing changes)
-- CALL sp_MakeDeposit(1, 1, -500.00, 'Cash');

-- Failed Test 2: Closed account #10 (MUST be refused; nothing changes)
-- CALL sp_MakeDeposit(10, 4, 1000.00, 'Cash');

-- Failed Test 3: Unknown account #999 (MUST be refused; nothing changes)
-- CALL sp_MakeDeposit(999, 1, 1000.00, 'Cash');

-- ---------------------------------------------------------------------
-- Q13: FUNCTION (fn_MonthlyWithdrawalTotal & fn_WithdrawalStatus — Lab 06 Part 4)
-- Threshold for "Unusual": Monthly withdrawals >= BDT 25,000.00
-- ---------------------------------------------------------------------
-- Flag unusual accounts in October (month 10):
SELECT
    a.AccountID,
    a.AccountNumber,
    CONCAT(c.FirstName, ' ', c.LastName) AS CustomerName,
    fn_MonthlyWithdrawalTotal(a.AccountID, 10) AS OctWithdrawn,
    fn_WithdrawalStatus(fn_MonthlyWithdrawalTotal(a.AccountID, 10)) AS WithdrawalFlag
FROM ACCOUNT a
JOIN CUSTOMER c ON c.CustomerID = a.CustomerID
ORDER BY OctWithdrawn DESC;

-- Successful Test: Account #2 has 25,000 + 28,000 = 53,000.00 in October (month 10)
SELECT fn_MonthlyWithdrawalTotal(2, 10) AS Account2_Oct_Total;

-- Failed / Edge Test: Account #4 has a 100,000.00 DEPOSIT in October and 0 withdrawals -> MUST return 0.00
SELECT fn_MonthlyWithdrawalTotal(4, 10) AS Account4_Oct_NoWithdrawals;

-- ---------------------------------------------------------------------
-- Q14: TRIGGER (trg_PreventNegativeBalance — Lab 06 Part 5)
-- ---------------------------------------------------------------------
-- Inspect installed triggers (Lab 06 Task 25):
SHOW TRIGGERS;

-- Successful Test: Withdraw less than balance (Account #5 -> withdraw 2,000)
UPDATE ACCOUNT SET Balance = Balance - 2000.00 WHERE AccountID = 5;
SELECT AccountID, AccountNumber, Balance FROM ACCOUNT WHERE AccountID = 5;

-- Failed Test: Withdraw more than balance (Account #5 -> attempt -50,000 -> REJECTED)
-- UPDATE ACCOUNT SET Balance = Balance - 50000.00 WHERE AccountID = 5;
-- SELECT AccountID, AccountNumber, Balance FROM ACCOUNT WHERE AccountID = 5; -- Unchanged!

-- ---------------------------------------------------------------------
-- Q15: GRANT & USER PRIVILEGES (bank_teller & loan_officer — Lab 07 Part 6)
-- ---------------------------------------------------------------------
-- Inspect granted privileges:
SHOW GRANTS FOR 'bank_teller'@'localhost';
SHOW GRANTS FOR 'loan_officer'@'localhost';

-- Successful Test 1 (Run while logged in as bank_teller):
--   START TRANSACTION;
--   INSERT INTO group4_banking.DEPOSIT (AccountID, BranchID, Amount, DepositDate, PaymentMethod)
--   VALUES (1, 1, 1000.00, NOW(), 'Cash');
--   UPDATE group4_banking.ACCOUNT SET Balance = Balance + 1000.00 WHERE AccountID = 1;
--   COMMIT;                                                      -- SUCCEEDS

-- Successful Test 2 (Run while logged in as loan_officer):
--   SELECT * FROM group4_banking.LOAN;                           -- SUCCEEDS

-- Failed Test 1 (Run while logged in as bank_teller):
--   SELECT * FROM group4_banking.LOAN;                           -- DENIED (Error 1142)

-- Failed Test 2 (Run while logged in as loan_officer):
--   DELETE FROM group4_banking.DEPOSIT WHERE DepositID = 1;      -- DENIED (Error 1142)
