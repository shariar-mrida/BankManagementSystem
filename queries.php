<?php
/**
 * All 15 SQL Questions Showcase (Part 1: Q1-Q10 & Part 2: Q11-Q15)
 * CSE311L Group 4: Banking Account & Transaction Management System
 * Executes live queries directly against MySQL via PDO (no hardcoded outputs).
 */
$pageTitle = 'All 15 SQL Questions';
require_once __DIR__ . '/config/db.php';

$pdo = getDBConnection();
$q = isset($_GET['q']) ? (int)$_GET['q'] : 1;
if ($q < 1 || $q > 15) {
    $q = 1;
}

// Helper to render any result set as a clean HTML table
function renderResultTable(array $rows, string $emptyMsg = 'No rows returned.'): void {
    if (empty($rows)) {
        echo '<p style="padding: 16px; color: #64748b; font-size: 13.5px;">' . htmlspecialchars($emptyMsg) . '</p>';
        return;
    }
    $cols = array_keys($rows[0]);
    echo '<div class="table-responsive"><table class="data-table"><thead><tr>';
    foreach ($cols as $col) {
        echo '<th>' . htmlspecialchars($col) . '</th>';
    }
    echo '</tr></thead><tbody>';
    foreach ($rows as $row) {
        echo '<tr>';
        foreach ($cols as $col) {
            $val = $row[$col];
            if ($val === null) {
                echo '<td><span style="color:#94a3b8;font-style:italic;">NULL</span></td>';
            } else {
                echo '<td>' . htmlspecialchars((string)$val) . '</td>';
            }
        }
        echo '</tr>';
    }
    echo '</tbody></table></div>';
}

// Helper to run a SELECT query safely
function runLiveQuery(?PDO $pdo, string $sql): array {
    if (!$pdo) {
        return ['error' => 'Database is not connected.', 'rows' => []];
    }
    try {
        $stmt = $pdo->query($sql);
        $rows = $stmt->fetchAll(PDO::FETCH_ASSOC);
        $stmt->closeCursor();
        return ['error' => null, 'rows' => $rows];
    } catch (PDOException $e) {
        return ['error' => $e->getMessage(), 'rows' => []];
    }
}

// Handle interactive POST demonstrations for Q3, Q4, Q7, Q12, Q14, Q15
$actionResults = [];
if ($_SERVER['REQUEST_METHOD'] === 'POST' && isset($_POST['demo_action']) && $pdo) {
    $action = $_POST['demo_action'];

    // Q3 / Q7 COMMIT transfer demo
    if ($action === 'q3_commit_transfer' || $action === 'q7_commit') {
        try {
            $before = $pdo->query("SELECT AccountID, AccountNumber, Balance FROM ACCOUNT WHERE AccountID IN (1, 3) ORDER BY AccountID")->fetchAll();
            $pdo->beginTransaction();
            $pdo->exec("UPDATE ACCOUNT SET Balance = Balance - 500.00 WHERE AccountID = 1 AND Status = 'Active' AND Balance >= 500.00");
            $pdo->exec("UPDATE ACCOUNT SET Balance = Balance + 500.00 WHERE AccountID = 3 AND Status = 'Active'");
            $pdo->exec("INSERT INTO TRANSFER (FromAccountID, ToAccountID, Amount, TransferDate, Status) VALUES (1, 3, 500.00, NOW(), 'Completed')");
            $pdo->commit();
            $after = $pdo->query("SELECT AccountID, AccountNumber, Balance FROM ACCOUNT WHERE AccountID IN (1, 3) ORDER BY AccountID")->fetchAll();
            $actionResults[] = [
                'type' => 'success',
                'title' => 'COMMIT Executed: Transferred BDT 500.00 from Account #1 to Account #3',
                'detail' => 'Both accounts were updated and a Completed TRANSFER record was inserted atomically.',
                'before' => $before,
                'after' => $after,
            ];
        } catch (PDOException $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            $actionResults[] = ['type' => 'danger', 'title' => 'Transfer Failed', 'detail' => $e->getMessage()];
        }
    }

    // Q4 / Q7 ROLLBACK demo (halfway failure)
    if ($action === 'q4_rollback_transfer' || $action === 'q7_rollback') {
        try {
            $before = $pdo->query("SELECT AccountID, AccountNumber, Balance FROM ACCOUNT WHERE AccountID IN (1, 5) ORDER BY AccountID")->fetchAll();
            $pdo->beginTransaction();
            // Step 1: Debit Account #1 by 10,000
            $pdo->exec("UPDATE ACCOUNT SET Balance = Balance - 10000.00 WHERE AccountID = 1");
            // Step 2: Simulate failure on second leg (e.g., overdrawing Account #5 by 999,999 triggers rollback)
            try {
                $pdo->exec("UPDATE ACCOUNT SET Balance = Balance - 999999.00 WHERE AccountID = 5");
                $pdo->commit();
            } catch (PDOException $inner) {
                $pdo->rollBack();
                $after = $pdo->query("SELECT AccountID, AccountNumber, Balance FROM ACCOUNT WHERE AccountID IN (1, 5) ORDER BY AccountID")->fetchAll();
                $actionResults[] = [
                    'type' => 'warning',
                    'title' => 'Halfway Failure Caught -> ROLLBACK Executed',
                    'detail' => 'MySQL error on step 2: "' . $inner->getMessage() . '". The BDT 10,000 debit on Account #1 was completely undone; both balances remain identical.',
                    'before' => $before,
                    'after' => $after,
                ];
            }
        } catch (PDOException $e) {
            if ($pdo->inTransaction()) $pdo->rollBack();
            $actionResults[] = ['type' => 'danger', 'title' => 'Error', 'detail' => $e->getMessage()];
        }
    }

    // Q12 Stored Procedure sp_MakeDeposit tests
    if ($action === 'q12_valid_deposit') {
        try {
            $before = $pdo->query("SELECT AccountID, AccountNumber, Balance, Status FROM ACCOUNT WHERE AccountID = 1")->fetchAll();
            $stmt = $pdo->prepare("CALL sp_MakeDeposit(?, ?, ?, ?)");
            $stmt->execute([1, 1, 500.00, 'Cash']);
            $after = $stmt->fetchAll(PDO::FETCH_ASSOC);
            $stmt->closeCursor();
            $latestDep = $pdo->query("SELECT DepositID, AccountID, Amount, DepositDate, PaymentMethod FROM DEPOSIT WHERE AccountID = 1 ORDER BY DepositID DESC LIMIT 1")->fetchAll();
            $actionResults[] = [
                'type' => 'success',
                'title' => 'Successful Test: CALL sp_MakeDeposit(1, 1, 500.00, "Cash")',
                'detail' => 'Balance increased by BDT 500.00 and a matching DEPOSIT record was created atomically.',
                'before' => $before,
                'after' => $after,
                'extra' => $latestDep,
            ];
        } catch (PDOException $e) {
            $actionResults[] = ['type' => 'danger', 'title' => 'Deposit Error', 'detail' => $e->getMessage()];
        }
    }

    if ($action === 'q12_invalid_tests') {
        $cases = [
            ['label' => 'Failed Test 1: Negative Amount (-500.00 on Account #1)', 'params' => [1, 1, -500.00, 'Cash']],
            ['label' => 'Failed Test 2: Closed Account (Account #10, Status = Closed)', 'params' => [10, 4, 1000.00, 'Cash']],
            ['label' => 'Failed Test 3: Unknown Account (Account #999)', 'params' => [999, 1, 1000.00, 'Cash']],
        ];
        foreach ($cases as $c) {
            try {
                $stmt = $pdo->prepare("CALL sp_MakeDeposit(?, ?, ?, ?)");
                $stmt->execute($c['params']);
                $stmt->closeCursor();
                $actionResults[] = ['type' => 'danger', 'title' => $c['label'], 'detail' => 'Unexpectedly succeeded!'];
            } catch (PDOException $e) {
                $actionResults[] = [
                    'type' => 'success',
                    'title' => $c['label'] . ' -> Refused as Expected',
                    'detail' => 'MySQL Response: ' . $e->getMessage(),
                ];
            }
        }
    }

    // Q14 Trigger trg_PreventNegativeBalance tests
    if ($action === 'q14_valid_withdraw') {
        try {
            $before = $pdo->query("SELECT AccountID, AccountNumber, Balance FROM ACCOUNT WHERE AccountID = 5")->fetchAll();
            $pdo->exec("UPDATE ACCOUNT SET Balance = Balance - 100.00 WHERE AccountID = 5");
            $after = $pdo->query("SELECT AccountID, AccountNumber, Balance FROM ACCOUNT WHERE AccountID = 5")->fetchAll();
            $actionResults[] = [
                'type' => 'success',
                'title' => 'Successful Test: Withdraw BDT 100.00 from Account #5 (Less than Balance)',
                'detail' => 'Trigger allowed the update because the resulting balance remains >= 0.00.',
                'before' => $before,
                'after' => $after,
            ];
        } catch (PDOException $e) {
            $actionResults[] = ['type' => 'danger', 'title' => 'Error', 'detail' => $e->getMessage()];
        }
    }

    if ($action === 'q14_overdraw_withdraw') {
        $before = $pdo->query("SELECT AccountID, AccountNumber, Balance FROM ACCOUNT WHERE AccountID = 5")->fetchAll();
        try {
            $pdo->exec("UPDATE ACCOUNT SET Balance = Balance - 999999.00 WHERE AccountID = 5");
            $actionResults[] = ['type' => 'danger', 'title' => 'Overdraw Test', 'detail' => 'Unexpectedly succeeded!'];
        } catch (PDOException $e) {
            $after = $pdo->query("SELECT AccountID, AccountNumber, Balance FROM ACCOUNT WHERE AccountID = 5")->fetchAll();
            $actionResults[] = [
                'type' => 'success',
                'title' => 'Failed Test: Attempted Overdraw (-999,999.00 on Account #5) -> Rejected as Expected',
                'detail' => 'MySQL Trigger Error: ' . $e->getMessage() . ' Balance remained unchanged.',
                'before' => $before,
                'after' => $after,
            ];
        }
    }

    // Q15 GRANT Live Role Tests (connects as bank_teller & loan_officer)
    if ($action === 'q15_run_grant_tests') {
        $cfg = getDatabaseConfig();
        $dsn = "mysql:host={$cfg['host']};port={$cfg['port']};dbname={$cfg['name']};charset=utf8mb4";
        $opts = [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC];

        // Teller tests
        try {
            $tellerPdo = new PDO($dsn, 'bank_teller', 'TellerPass2026!', $opts);
            // Successful test: Teller makes a deposit using INSERT + UPDATE in a transaction (Lab 07)
            try {
                $tellerPdo->beginTransaction();
                $tellerPdo->exec("INSERT INTO DEPOSIT (AccountID, BranchID, Amount, DepositDate, PaymentMethod) VALUES (1, 1, 100.00, NOW(), 'Cash')");
                $tellerPdo->exec("UPDATE ACCOUNT SET Balance = Balance + 100.00 WHERE AccountID = 1");
                $tellerPdo->commit();
                $rows = $tellerPdo->query("SELECT AccountID, AccountNumber, Balance, Status FROM ACCOUNT WHERE AccountID = 1")->fetchAll(PDO::FETCH_ASSOC);
                $actionResults[] = [
                    'type' => 'success',
                    'title' => 'Successful Test 1 (bank_teller): Make a Deposit (INSERT DEPOSIT + UPDATE ACCOUNT)',
                    'detail' => 'SUCCEEDED — bank_teller deposited BDT 100.00 into Account #1.',
                    'after' => $rows,
                ];
            } catch (PDOException $e) {
                if ($tellerPdo->inTransaction()) $tellerPdo->rollBack();
                $actionResults[] = ['type' => 'danger', 'title' => 'Successful Test 1 (bank_teller): Deposit', 'detail' => $e->getMessage()];
            }

            // Failed test: Teller tries to read LOAN
            try {
                $tellerPdo->query("SELECT * FROM LOAN LIMIT 1");
                $actionResults[] = ['type' => 'danger', 'title' => 'Failed Test 1 (bank_teller): SELECT * FROM LOAN', 'detail' => 'Unexpectedly allowed!'];
            } catch (PDOException $e) {
                $actionResults[] = [
                    'type' => 'success',
                    'title' => 'Failed Test 1 (bank_teller): Read LOAN Table -> Denied as Expected',
                    'detail' => 'MySQL Refused: ' . $e->getMessage(),
                ];
            }
        } catch (PDOException $e) {
            $actionResults[] = ['type' => 'warning', 'title' => 'Could not connect as bank_teller', 'detail' => $e->getMessage()];
        }

        // Loan Officer tests
        try {
            $loanPdo = new PDO($dsn, 'loan_officer', 'LoanPass2026!', $opts);
            // Successful test: Loan Officer reads LOAN data
            try {
                $rows = $loanPdo->query("SELECT LoanID, CustomerID, LoanType, LoanAmount, LoanStatus FROM LOAN LIMIT 3")->fetchAll();
                $actionResults[] = [
                    'type' => 'success',
                    'title' => 'Successful Test 2 (loan_officer): Read LOAN Data',
                    'detail' => 'SUCCEEDED — loan_officer retrieved loan records.',
                    'after' => $rows,
                ];
            } catch (PDOException $e) {
                $actionResults[] = ['type' => 'danger', 'title' => 'Successful Test 2 (loan_officer): Read LOAN', 'detail' => $e->getMessage()];
            }

            // Failed test: Loan Officer tries to delete a transaction
            try {
                $loanPdo->exec("DELETE FROM DEPOSIT WHERE DepositID = 1");
                $actionResults[] = ['type' => 'danger', 'title' => 'Failed Test 2 (loan_officer): DELETE FROM DEPOSIT', 'detail' => 'Unexpectedly allowed!'];
            } catch (PDOException $e) {
                $actionResults[] = [
                    'type' => 'success',
                    'title' => 'Failed Test 2 (loan_officer): Delete a Transaction -> Denied as Expected',
                    'detail' => 'MySQL Refused: ' . $e->getMessage(),
                ];
            }
        } catch (PDOException $e) {
            $actionResults[] = ['type' => 'warning', 'title' => 'Could not connect as loan_officer', 'detail' => $e->getMessage()];
        }
    }
}

// Metadata for all 15 CSE311L Group 4 questions
$questions = [
    1 => [
        'part' => 'Part 1',
        'short' => 'Multiple Accounts',
        'title' => 'Q1. How will you represent customers having multiple accounts?',
        'explanation' => 'A 1-to-Many relationship is modeled via the foreign key ACCOUNT.CustomerID referencing CUSTOMER.CustomerID. One customer can hold multiple accounts (Savings, Checking, Fixed Deposit) across branches, while each account belongs to exactly one customer.',
        'queries' => [
            [
                'label' => 'Q1a — Customers & Total Accounts Held (LEFT JOIN + GROUP BY)',
                'sql' => "SELECT c.CustomerID, CONCAT(c.FirstName, ' ', c.LastName) AS CustomerName,\n       COUNT(a.AccountID) AS TotalAccounts,\n       COALESCE(SUM(a.Balance), 0.00) AS CombinedBalance\nFROM CUSTOMER c\nLEFT JOIN ACCOUNT a ON c.CustomerID = a.CustomerID\nGROUP BY c.CustomerID, c.FirstName, c.LastName\nORDER BY TotalAccounts DESC, CombinedBalance DESC;",
            ],
            [
                'label' => 'Q1b — Individual Accounts Belonging to Each Customer (JOIN)',
                'sql' => "SELECT c.CustomerID, CONCAT(c.FirstName, ' ', c.LastName) AS CustomerName,\n       a.AccountNumber, a.AccountType, a.Balance, a.Status\nFROM CUSTOMER c\nJOIN ACCOUNT a ON c.CustomerID = a.CustomerID\nORDER BY c.CustomerID, a.AccountID;",
            ],
        ],
    ],
    2 => [
        'part' => 'Part 1',
        'short' => 'Accurate Balances',
        'title' => 'Q2. How will you maintain accurate account balances?',
        'explanation' => 'Account balances are protected by DECIMAL(15,2) precision, CHECK (Balance >= 0.00), atomic transactions in stored procedures (sp_MakeDeposit, sp_PerformFundTransfer), a BEFORE UPDATE trigger (trg_PreventNegativeBalance), and an audit log trigger (trg_AuditAccountBalanceChange).',
        'queries' => [
            [
                'label' => 'Live Account Balances & Activity Summary',
                'sql' => "SELECT a.AccountID, a.AccountNumber, a.AccountType, a.Status,\n       a.Balance AS StoredBalance,\n       COALESCE((SELECT SUM(d.Amount) FROM DEPOSIT d WHERE d.AccountID = a.AccountID), 0.00) AS TotalDeposits,\n       COALESCE((SELECT SUM(w.Amount) FROM WITHDRAWAL w WHERE w.AccountID = a.AccountID), 0.00) AS TotalWithdrawals,\n       COALESCE((SELECT SUM(t.Amount) FROM TRANSFER t WHERE t.ToAccountID = a.AccountID AND t.Status = 'Completed'), 0.00) AS TransfersIn,\n       COALESCE((SELECT SUM(t.Amount) FROM TRANSFER t WHERE t.FromAccountID = a.AccountID AND t.Status = 'Completed'), 0.00) AS TransfersOut\nFROM ACCOUNT a\nORDER BY a.AccountID;",
            ],
        ],
    ],
    3 => [
        'part' => 'Part 1',
        'short' => 'Money Transfer (TXN)',
        'title' => 'Q3. How will you perform a money transfer using a transaction?',
        'explanation' => 'Fund transfers execute inside START TRANSACTION ... COMMIT with row-level locks (FOR UPDATE) inside sp_PerformFundTransfer so debiting the sender, crediting the receiver, and logging into TRANSFER succeed together as one atomic unit.',
        'queries' => [
            [
                'label' => 'Recorded Inter-Account Transfers',
                'sql' => "SELECT t.TransferID, t.FromAccountID, t.ToAccountID, t.Amount, t.TransferDate, t.Status\nFROM TRANSFER t\nORDER BY t.TransferDate DESC;",
            ],
        ],
        'extra_sql' => "START TRANSACTION;\nSELECT AccountID, Balance FROM ACCOUNT WHERE AccountID IN (1, 3) FOR UPDATE;\nUPDATE ACCOUNT SET Balance = Balance - 500.00 WHERE AccountID = 1 AND Status = 'Active' AND Balance >= 500.00;\nUPDATE ACCOUNT SET Balance = Balance + 500.00 WHERE AccountID = 3 AND Status = 'Active';\nINSERT INTO TRANSFER (FromAccountID, ToAccountID, Amount, TransferDate, Status)\nVALUES (1, 3, 500.00, NOW(), 'Completed');\nCOMMIT;",
        'buttons' => [
            ['action' => 'q3_commit_transfer', 'label' => 'Run Live Transfer (BDT 500: AC #1 -> AC #3)', 'class' => 'btn-primary'],
        ],
    ],
    4 => [
        'part' => 'Part 1',
        'short' => 'Transfer Failure',
        'title' => 'Q4. What happens if the transfer fails halfway?',
        'explanation' => 'Because InnoDB enforces ACID atomicity, any error after debiting the sender is undone by running ROLLBACK (and sp_PerformFundTransfer checks conditions inside START TRANSACTION and runs ROLLBACK + SIGNAL if anything is invalid). No partial debit can persist.',
        'queries' => [
            [
                'label' => 'Current Balances of Test Accounts (#1 and #5)',
                'sql' => "SELECT AccountID, AccountNumber, Balance, Status\nFROM ACCOUNT\nWHERE AccountID IN (1, 5)\nORDER BY AccountID;",
            ],
        ],
        'extra_sql' => "START TRANSACTION;\nUPDATE ACCOUNT SET Balance = Balance - 10000.00 WHERE AccountID = 1;\n-- Step 2 fails (e.g., overdraw / invalid account) -> ROLLBACK restores Account #1!\nUPDATE ACCOUNT SET Balance = Balance - 999999.00 WHERE AccountID = 5;\nROLLBACK;",
        'buttons' => [
            ['action' => 'q4_rollback_transfer', 'label' => 'Simulate Halfway Failure & ROLLBACK', 'class' => 'btn-accent'],
        ],
    ],
    5 => [
        'part' => 'Part 1',
        'short' => 'Invalid Transactions',
        'title' => 'Q5. How will you prevent invalid transactions?',
        'explanation' => 'Invalid transactions are blocked at multiple layers: CHECK constraints (Amount > 0, Balance >= 0, FromAccountID <> ToAccountID, DueDate > StartDate), Foreign Keys, Stored Procedure validation (sp_MakeDeposit / sp_PerformFundTransfer), and the trg_PreventNegativeBalance trigger.',
        'queries' => [
            [
                'label' => 'Protected Accounts (Enforced by CHECK, FOREIGN KEY & Trigger)',
                'sql' => "SELECT AccountID, AccountNumber, AccountType, Balance, Status\nFROM ACCOUNT\nORDER BY AccountID;",
            ],
        ],
        'extra_sql' => "-- Invalid Transaction Tests (all rejected by MySQL constraints / trigger):\n-- 1) Negative deposit amount -> violates CHECK (chk_deposit_amount)\nINSERT INTO DEPOSIT (AccountID, BranchID, Amount, PaymentMethod) VALUES (1, 1, -500.00, 'Cash');\n\n-- 2) Self-transfer -> violates CHECK (chk_transfer_distinct_accounts)\nINSERT INTO TRANSFER (FromAccountID, ToAccountID, Amount, Status) VALUES (1, 1, 1000.00, 'Completed');\n\n-- 3) Unknown account -> violates FOREIGN KEY (Error 1452)\nINSERT INTO DEPOSIT (AccountID, BranchID, Amount, PaymentMethod) VALUES (999, 1, 1000.00, 'Cash');\n\n-- 4) Overdraw account -> rejected by trg_PreventNegativeBalance (Error 1644)\nUPDATE ACCOUNT SET Balance = Balance - 999999.00 WHERE AccountID = 5;",
    ],
    6 => [
        'part' => 'Part 1',
        'short' => 'Core Bank Queries',
        'title' => 'Q6. Write queries for transaction history, customer accounts, loan status, and suspicious transactions.',
        'explanation' => 'Four operational SQL queries covering: (6.1) Unified transaction history for an account, (6.2) Customer accounts directory, (6.3) Loan status report, and (6.4) High-value / suspicious transactions (>= BDT 20,000).',
        'queries' => [
            [
                'label' => 'Q6.1 — Unified Transaction History (Account #1)',
                'sql' => "SELECT AccountID, TxnDate, TransactionType, Amount, Details\nFROM (\n    SELECT AccountID, DepositDate AS TxnDate, 'Deposit' AS TransactionType, Amount, PaymentMethod AS Details FROM DEPOSIT\n    UNION ALL\n    SELECT AccountID, WithdrawalDate, 'Withdrawal', Amount, PaymentMethod FROM WITHDRAWAL\n    UNION ALL\n    SELECT FromAccountID, TransferDate, 'Transfer Sent', Amount, CONCAT('To Account #', ToAccountID) FROM TRANSFER WHERE Status = 'Completed'\n    UNION ALL\n    SELECT ToAccountID, TransferDate, 'Transfer Received', Amount, CONCAT('From Account #', FromAccountID) FROM TRANSFER WHERE Status = 'Completed'\n) AS History\nWHERE AccountID = 1\nORDER BY TxnDate DESC;",
            ],
            [
                'label' => 'Q6.2 — Customer Accounts Directory',
                'sql' => "SELECT c.CustomerID, CONCAT(c.FirstName, ' ', c.LastName) AS CustomerName,\n       a.AccountNumber, a.AccountType, a.Balance, a.Status, b.BranchName\nFROM CUSTOMER c\nJOIN ACCOUNT a ON c.CustomerID = a.CustomerID\nJOIN BRANCH b ON a.BranchID = b.BranchID\nORDER BY c.CustomerID, a.AccountID;",
            ],
            [
                'label' => 'Q6.3 — Loan Status Report',
                'sql' => "SELECT LoanID, BorrowerName, LoanType, LoanAmount, TotalPaid, OutstandingBalance, DueDate, LoanStatus, DueStatus\nFROM v_OutstandingLoanReport\nORDER BY DueDate;",
            ],
            [
                'label' => 'Q6.4 — Suspicious / High-Value Transactions (>= BDT 20,000)',
                'sql' => "SELECT 'Deposit' AS TxnType, AccountID, Amount, DepositDate AS TxnDate, PaymentMethod AS Details\nFROM DEPOSIT WHERE Amount >= 20000\nUNION ALL\nSELECT 'Withdrawal', AccountID, Amount, WithdrawalDate, PaymentMethod\nFROM WITHDRAWAL WHERE Amount >= 20000\nUNION ALL\nSELECT 'Transfer', FromAccountID, Amount, TransferDate, CONCAT('To Account #', ToAccountID)\nFROM TRANSFER WHERE Amount >= 20000 AND Status = 'Completed'\nORDER BY TxnDate DESC;",
            ],
        ],
    ],
    7 => [
        'part' => 'Part 1',
        'short' => 'COMMIT & ROLLBACK',
        'title' => 'Q7. Demonstrate COMMIT and ROLLBACK with a realistic example.',
        'explanation' => 'Use the live buttons below to execute a real COMMIT (BDT 500 transfer from Account #1 to Account #3) and a real ROLLBACK (failed transfer where insufficient funds roll back the initial debit). Both execute directly on MySQL.',
        'queries' => [
            [
                'label' => 'Live Account Audit Log (Latest Balance Changes)',
                'sql' => "SELECT LogID, AccountID, OldBalance, NewBalance, ChangeAmount, ChangeType, ChangedAt\nFROM ACCOUNT_AUDIT_LOG\nORDER BY LogID DESC\nLIMIT 10;",
            ],
        ],
        'extra_sql' => "-- COMMIT Example:\nSTART TRANSACTION;\nUPDATE ACCOUNT SET Balance = Balance - 500.00 WHERE AccountID = 1;\nUPDATE ACCOUNT SET Balance = Balance + 500.00 WHERE AccountID = 3;\nINSERT INTO TRANSFER (FromAccountID, ToAccountID, Amount, TransferDate, Status) VALUES (1, 3, 500.00, NOW(), 'Completed');\nCOMMIT;\n\n-- ROLLBACK Example:\nSTART TRANSACTION;\nUPDATE ACCOUNT SET Balance = Balance - 10000.00 WHERE AccountID = 1;\n-- Failure detected on second leg -> undo all changes:\nROLLBACK;",
        'buttons' => [
            ['action' => 'q7_commit', 'label' => 'Run Live COMMIT Example', 'class' => 'btn-primary'],
            ['action' => 'q7_rollback', 'label' => 'Run Live ROLLBACK Example', 'class' => 'btn-accent'],
        ],
    ],
    8 => [
        'part' => 'Part 1',
        'short' => 'High-Value / Frequent',
        'title' => 'Q8. How will you identify customers with unusually frequent or high-value transactions?',
        'explanation' => 'Aggregates outgoing transactions (withdrawals + completed outbound transfers) per customer for October 2026 and flags customers with >= 5 outgoing operations OR >= BDT 50,000 total outgoing volume.',
        'queries' => [
            [
                'label' => 'Flagged Customers (October 2026)',
                'sql' => "SELECT c.CustomerID, CONCAT(c.FirstName, ' ', c.LastName) AS CustomerName,\n       COUNT(*) AS OutgoingTransactionCount,\n       SUM(t.Amount) AS TotalOutgoing\nFROM CUSTOMER c\nJOIN ACCOUNT a ON a.CustomerID = c.CustomerID\nJOIN (\n    SELECT AccountID, Amount, WithdrawalDate AS TxnDate FROM WITHDRAWAL\n    UNION ALL\n    SELECT FromAccountID, Amount, TransferDate FROM TRANSFER WHERE Status = 'Completed'\n) AS t ON t.AccountID = a.AccountID\nWHERE t.TxnDate BETWEEN '2026-10-01 00:00:00' AND '2026-10-31 23:59:59'\nGROUP BY c.CustomerID, c.FirstName, c.LastName\nHAVING COUNT(*) >= 5 OR SUM(t.Amount) >= 50000\nORDER BY TotalOutgoing DESC;",
            ],
        ],
    ],
    9 => [
        'part' => 'Part 1',
        'short' => 'Outstanding Loans',
        'title' => 'Q9. How will you identify customers with outstanding loans and overdue payments?',
        'explanation' => 'Joins LOAN, CUSTOMER, and PAYMENT to compute total repaid vs. principal, filters loans with remaining balance > 0 using HAVING, and uses fn_LoanDueStatus (and DueDate < NOW()) to identify overdue loans.',
        'queries' => [
            [
                'label' => 'Q9a — All Outstanding Loans & Due Status',
                'sql' => "SELECT l.LoanID, c.CustomerID, CONCAT(c.FirstName, ' ', c.LastName) AS BorrowerName,\n       l.LoanType, l.LoanAmount,\n       COALESCE(SUM(p.Amount), 0.00) AS TotalPaid,\n       l.LoanAmount - COALESCE(SUM(p.Amount), 0.00) AS OutstandingAmount,\n       l.DueDate,\n       fn_LoanDueStatus(l.DueDate, l.LoanAmount - COALESCE(SUM(p.Amount), 0.00)) AS PaymentStatus\nFROM LOAN l\nJOIN CUSTOMER c ON c.CustomerID = l.CustomerID\nLEFT JOIN PAYMENT p ON p.LoanID = l.LoanID\nWHERE l.LoanStatus IN ('Active', 'Defaulted')\nGROUP BY l.LoanID, c.CustomerID, c.FirstName, c.LastName, l.LoanType, l.LoanAmount, l.DueDate\nHAVING l.LoanAmount - COALESCE(SUM(p.Amount), 0.00) > 0\nORDER BY l.DueDate;",
            ],
            [
                'label' => 'Q9b — Overdue Loans Only (DueDate < NOW())',
                'sql' => "SELECT l.LoanID, c.CustomerID, CONCAT(c.FirstName, ' ', c.LastName) AS BorrowerName,\n       l.LoanType, l.LoanAmount,\n       COALESCE(SUM(p.Amount), 0.00) AS TotalPaid,\n       l.LoanAmount - COALESCE(SUM(p.Amount), 0.00) AS OutstandingAmount,\n       l.DueDate\nFROM LOAN l\nJOIN CUSTOMER c ON c.CustomerID = l.CustomerID\nLEFT JOIN PAYMENT p ON p.LoanID = l.LoanID\nWHERE l.LoanStatus IN ('Active', 'Defaulted')\n  AND l.DueDate < NOW()\nGROUP BY l.LoanID, c.CustomerID, c.FirstName, c.LastName, l.LoanType, l.LoanAmount, l.DueDate\nHAVING l.LoanAmount - COALESCE(SUM(p.Amount), 0.00) > 0\nORDER BY l.DueDate;",
            ],
        ],
    ],
    10 => [
        'part' => 'Part 1',
        'short' => 'Monthly Statement',
        'title' => 'Q10. How will you generate a monthly account statement showing deposits, withdrawals, transfers, and closing balance?',
        'explanation' => 'Computes per-account monthly totals for October 2026 across DEPOSIT, WITHDRAWAL, inbound TRANSFER, and outbound TRANSFER alongside the account closing balance using correlated subqueries and BETWEEN.',
        'queries' => [
            [
                'label' => 'Monthly Account Statement — October 2026',
                'sql' => "SELECT a.AccountID, a.AccountNumber,\n       CONCAT(c.FirstName, ' ', c.LastName) AS AccountHolder,\n       '2026-10' AS StatementMonth,\n       COALESCE((SELECT SUM(d.Amount) FROM DEPOSIT d WHERE d.AccountID = a.AccountID AND d.DepositDate BETWEEN '2026-10-01 00:00:00' AND '2026-10-31 23:59:59'), 0.00) AS MonthlyDeposits,\n       COALESCE((SELECT SUM(w.Amount) FROM WITHDRAWAL w WHERE w.AccountID = a.AccountID AND w.WithdrawalDate BETWEEN '2026-10-01 00:00:00' AND '2026-10-31 23:59:59'), 0.00) AS MonthlyWithdrawals,\n       COALESCE((SELECT SUM(t.Amount) FROM TRANSFER t WHERE t.ToAccountID = a.AccountID AND t.Status = 'Completed' AND t.TransferDate BETWEEN '2026-10-01 00:00:00' AND '2026-10-31 23:59:59'), 0.00) AS TransfersReceived,\n       COALESCE((SELECT SUM(t.Amount) FROM TRANSFER t WHERE t.FromAccountID = a.AccountID AND t.Status = 'Completed' AND t.TransferDate BETWEEN '2026-10-01 00:00:00' AND '2026-10-31 23:59:59'), 0.00) AS TransfersSent,\n       a.Balance AS ClosingBalance\nFROM ACCOUNT a\nJOIN CUSTOMER c ON c.CustomerID = a.CustomerID\nORDER BY a.AccountID;",
            ],
        ],
    ],
    11 => [
        'part' => 'Part 2',
        'short' => 'View (Accounts)',
        'title' => 'Q11. View — Customer Accounts & Balances (v_CustomerAccountSummary)',
        'explanation' => 'v_CustomerAccountSummary joins CUSTOMER, ACCOUNT, and BRANCH using LEFT JOIN so tellers can see all customers—including those who have not opened an account yet (Customer #7 Rafiq Ahmed appears with AccountStatus = "No Account" and Balance = 0.00). Below are the full view, multi-account holders, top balance holders, and both required tests.',
        'queries' => [
            [
                'label' => 'Full View Output (v_CustomerAccountSummary)',
                'sql' => "SELECT * FROM v_CustomerAccountSummary ORDER BY CustomerID, AccountID;",
            ],
            [
                'label' => 'Customers Holding Several Accounts (2+)',
                'sql' => "SELECT CustomerID, CustomerFullName, COUNT(AccountID) AS AccountCount, SUM(Balance) AS TotalBalance\nFROM v_CustomerAccountSummary\nWHERE AccountID IS NOT NULL\nGROUP BY CustomerID, CustomerFullName\nHAVING COUNT(AccountID) > 1\nORDER BY AccountCount DESC;",
            ],
            [
                'label' => 'Customers Holding the Most Money',
                'sql' => "SELECT CustomerID, CustomerFullName, COUNT(AccountID) AS AccountCount, SUM(Balance) AS TotalBalance\nFROM v_CustomerAccountSummary\nGROUP BY CustomerID, CustomerFullName\nORDER BY TotalBalance DESC;",
            ],
            [
                'label' => 'Successful Test — Customer #1 (Two Accounts)',
                'sql' => "SELECT * FROM v_CustomerAccountSummary WHERE CustomerID = 1;",
            ],
            [
                'label' => 'Failed/Edge Test — Customer #7 (No Account)',
                'sql' => "SELECT * FROM v_CustomerAccountSummary WHERE CustomerID = 7;",
            ],
        ],
    ],
    12 => [
        'part' => 'Part 2',
        'short' => 'Stored Proc (Deposit)',
        'title' => 'Q12. Stored Procedure — Atomic Deposit with Validation (sp_MakeDeposit)',
        'explanation' => 'sp_MakeDeposit inserts the DEPOSIT record and increments ACCOUNT.Balance inside one transaction. It refuses negative/zero amounts, Closed/Frozen/Inactive accounts (e.g., Account #10), and unknown accounts (e.g., Account #999) via SIGNAL SQLSTATE "45000" and ROLLBACK.',
        'queries' => [
            [
                'label' => 'Test Accounts State (Active #1 & Closed #10)',
                'sql' => "SELECT AccountID, AccountNumber, AccountType, Balance, Status\nFROM ACCOUNT\nWHERE AccountID IN (1, 10)\nORDER BY AccountID;",
            ],
        ],
        'extra_sql' => "-- Successful Test:\nCALL sp_MakeDeposit(1, 1, 500.00, 'Cash');\n\n-- Failed Tests (All refused, nothing changes):\nCALL sp_MakeDeposit(1, 1, -500.00, 'Cash');   -- Negative amount\nCALL sp_MakeDeposit(10, 4, 1000.00, 'Cash');  -- Closed account\nCALL sp_MakeDeposit(999, 1, 1000.00, 'Cash'); -- Unknown account",
        'buttons' => [
            ['action' => 'q12_valid_deposit', 'label' => 'Run Successful Test (Deposit BDT 500 -> AC #1)', 'class' => 'btn-primary'],
            ['action' => 'q12_invalid_tests', 'label' => 'Run Failed Tests (Negative, Closed, Unknown)', 'class' => 'btn-accent'],
        ],
    ],
    13 => [
        'part' => 'Part 2',
        'short' => 'Function (Withdrawals)',
        'title' => 'Q13. Function — Monthly Withdrawal Total & Unusual Flagging (fn_MonthlyWithdrawalTotal)',
        'explanation' => 'fn_MonthlyWithdrawalTotal(AccountID, Month) returns total withdrawals from WITHDRAWAL only (never counting DEPOSIT), returning 0.00 if no withdrawals occurred. Accounts with >= BDT 25,000.00 withdrawn in a single month are flagged as UNUSUAL by fn_WithdrawalStatus (based on retail monthly cash-out risk thresholds).',
        'queries' => [
            [
                'label' => 'All Accounts Flagged for Unusual Withdrawals (October / Month 10)',
                'sql' => "SELECT a.AccountID, a.AccountNumber, CONCAT(c.FirstName, ' ', c.LastName) AS CustomerName,\n       fn_MonthlyWithdrawalTotal(a.AccountID, 10) AS OctWithdrawn,\n       fn_WithdrawalStatus(fn_MonthlyWithdrawalTotal(a.AccountID, 10)) AS WithdrawalFlag\nFROM ACCOUNT a\nJOIN CUSTOMER c ON c.CustomerID = a.CustomerID\nORDER BY OctWithdrawn DESC;",
            ],
            [
                'label' => 'Successful Test — Account #2 in Month 10 (25,000 + 28,000 = 53,000.00)',
                'sql' => "SELECT 2 AS AccountID, fn_MonthlyWithdrawalTotal(2, 10) AS FunctionResult,\n       (SELECT COALESCE(SUM(Amount), 0.00) FROM WITHDRAWAL WHERE AccountID = 2 AND MONTH(WithdrawalDate) = 10) AS ManualSumCheck;",
            ],
            [
                'label' => 'Failed/Edge Test — Account #4 in Month 10 (Has BDT 100,000 Deposit, 0 Withdrawals -> Returns 0.00)',
                'sql' => "SELECT 4 AS AccountID,\n       fn_MonthlyWithdrawalTotal(4, 10) AS MonthlyWithdrawn_MustBeZero,\n       (SELECT COALESCE(SUM(Amount), 0.00) FROM DEPOSIT WHERE AccountID = 4 AND MONTH(DepositDate) = 10) AS OctDeposits_Excluded;",
            ],
        ],
    ],
    14 => [
        'part' => 'Part 2',
        'short' => 'Trigger (No Overdraw)',
        'title' => 'Q14. Trigger — Prevent Account Balance Below Zero (trg_PreventNegativeBalance)',
        'explanation' => 'trg_PreventNegativeBalance fires BEFORE UPDATE ON ACCOUNT. If NEW.Balance < 0.00, it raises SQLSTATE "45000" and blocks the update so the account balance remains unchanged.',
        'queries' => [
            [
                'label' => 'Installed Triggers (SHOW TRIGGERS)',
                'sql' => "SHOW TRIGGERS;",
            ],
            [
                'label' => 'Test Account #5 Current Balance',
                'sql' => "SELECT AccountID, AccountNumber, Balance, Status FROM ACCOUNT WHERE AccountID = 5;",
            ],
        ],
        'extra_sql' => "-- Successful Test (Withdraw less than balance):\nUPDATE ACCOUNT SET Balance = Balance - 100.00 WHERE AccountID = 5;\n\n-- Failed Test (Withdraw more than balance -> rejected by trigger):\nUPDATE ACCOUNT SET Balance = Balance - 999999.00 WHERE AccountID = 5;",
        'buttons' => [
            ['action' => 'q14_valid_withdraw', 'label' => 'Run Successful Test (Withdraw BDT 100 from AC #5)', 'class' => 'btn-primary'],
            ['action' => 'q14_overdraw_withdraw', 'label' => 'Run Failed Test (Attempt Overdraw -999,999 on AC #5)', 'class' => 'btn-accent'],
        ],
    ],
    15 => [
        'part' => 'Part 2',
        'short' => 'GRANT & Privileges',
        'title' => 'Q15. GRANT — Bank Teller & Loan Officer Privileges',
        'explanation' => 'Two MySQL users enforce separation of duties: bank_teller can view customers/accounts and make deposits (INSERT on DEPOSIT + UPDATE on ACCOUNT) but CANNOT read LOAN data; loan_officer can read/manage LOAN and PAYMENT records but CANNOT delete transactions.',
        'queries' => [
            [
                'label' => 'SHOW GRANTS FOR bank_teller@localhost',
                'sql' => "SHOW GRANTS FOR 'bank_teller'@'localhost';",
            ],
            [
                'label' => 'SHOW GRANTS FOR loan_officer@localhost',
                'sql' => "SHOW GRANTS FOR 'loan_officer'@'localhost';",
            ],
        ],
        'extra_sql' => "-- Successful Tests:\n-- (As bank_teller)  START TRANSACTION;\n--                   INSERT INTO group4_banking.DEPOSIT (AccountID, BranchID, Amount, DepositDate, PaymentMethod) VALUES (1, 1, 100.00, NOW(), 'Cash');\n--                   UPDATE group4_banking.ACCOUNT SET Balance = Balance + 100.00 WHERE AccountID = 1;\n--                   COMMIT;\n-- (As loan_officer) SELECT * FROM group4_banking.LOAN LIMIT 3;\n\n-- Failed Tests (Both Denied with Error 1142):\n-- (As bank_teller)  SELECT * FROM group4_banking.LOAN;\n-- (As loan_officer) DELETE FROM group4_banking.DEPOSIT WHERE DepositID = 1;",
        'buttons' => [
            ['action' => 'q15_run_grant_tests', 'label' => 'Run Live Role Tests (Teller & Loan Officer)', 'class' => 'btn-primary'],
        ],
    ],
];

$activeQ = $questions[$q];
require_once __DIR__ . '/includes/header.php';
?>

<div style="margin-bottom: 20px; display: flex; justify-content: space-between; align-items: flex-end; flex-wrap: wrap; gap: 12px;">
    <div>
        <h1 style="font-size: 1.5rem; color: #0f3460; font-weight: 700;">CSE311L Group 4 — All 15 SQL Questions</h1>
        <p style="color: #64748b; font-size: 13.5px; margin-top: 4px;">
            Live execution directly against MySQL database <code>group4_banking</code> (Part 1: Q1–Q10 &amp; Part 2: Q11–Q15).
        </p>
    </div>
    <div style="display: flex; gap: 8px;">
        <a href="tables.php" class="btn btn-secondary">Browse Tables</a>
        <button type="button" onclick="window.print()" class="btn btn-secondary">Print / Save PDF</button>
    </div>
</div>

<div class="query-layout">
    <!-- Sidebar Navigation for Q1 - Q15 -->
    <aside>
        <ul class="query-nav-list">
            <li class="query-nav-group-title">Part 1 — Core Questions (Q1–Q10)</li>
            <?php for ($i = 1; $i <= 10; $i++): ?>
                <li class="query-nav-item <?php echo ($q === $i) ? 'active' : ''; ?>">
                    <a href="queries.php?q=<?php echo $i; ?>">
                        <span><strong>Q<?php echo $i; ?>.</strong> <?php echo htmlspecialchars($questions[$i]['short']); ?></span>
                    </a>
                </li>
            <?php endfor; ?>

            <li class="query-nav-group-title">Part 2 — Advanced Queries (Q11–Q15)</li>
            <?php for ($i = 11; $i <= 15; $i++): ?>
                <li class="query-nav-item <?php echo ($q === $i) ? 'active' : ''; ?>">
                    <a href="queries.php?q=<?php echo $i; ?>">
                        <span><strong>Q<?php echo $i; ?>.</strong> <?php echo htmlspecialchars($questions[$i]['short']); ?></span>
                    </a>
                </li>
            <?php endfor; ?>
        </ul>
    </aside>

    <!-- Main Question Display Card -->
    <section class="query-display-card">
        <div class="card">
            <div class="card-header">
                <h3><?php echo htmlspecialchars($activeQ['title']); ?></h3>
                <span class="badge <?php echo ($activeQ['part'] === 'Part 2') ? 'badge-primary' : 'badge-secondary'; ?>">
                    <?php echo htmlspecialchars($activeQ['part']); ?>
                </span>
            </div>
            <div class="card-body">
                <div class="explanation-box">
                    <h4>Design &amp; Verification Notes</h4>
                    <p><?php echo htmlspecialchars($activeQ['explanation']); ?></p>
                </div>

                <?php if (!empty($activeQ['buttons'])): ?>
                    <div style="margin-bottom: 18px; display: flex; flex-wrap: wrap; gap: 10px;">
                        <?php foreach ($activeQ['buttons'] as $btn): ?>
                            <form method="post" action="queries.php?q=<?php echo $q; ?>" style="display:inline;">
                                <input type="hidden" name="demo_action" value="<?php echo htmlspecialchars($btn['action']); ?>">
                                <button type="submit" class="btn <?php echo htmlspecialchars($btn['class']); ?>">
                                    <?php echo htmlspecialchars($btn['label']); ?>
                                </button>
                            </form>
                        <?php endforeach; ?>
                    </div>
                <?php endif; ?>

                <?php if (!empty($actionResults)): ?>
                    <?php foreach ($actionResults as $res): ?>
                        <?php
                        $alertClass = 'alert-info';
                        if ($res['type'] === 'success') $alertClass = 'alert-success';
                        elseif ($res['type'] === 'warning') $alertClass = 'alert-warning';
                        elseif ($res['type'] === 'danger') $alertClass = 'alert-danger';
                        ?>
                        <div class="alert <?php echo $alertClass; ?>" style="margin-bottom: 16px; display: block;">
                            <strong><?php echo htmlspecialchars($res['title']); ?></strong><br>
                            <span><?php echo htmlspecialchars($res['detail']); ?></span>
                            <?php if (!empty($res['before'])): ?>
                                <div style="margin-top: 10px;">
                                    <small style="font-weight: 600; display: block; margin-bottom: 4px;">Before:</small>
                                    <?php renderResultTable($res['before']); ?>
                                </div>
                            <?php endif; ?>
                            <?php if (!empty($res['after'])): ?>
                                <div style="margin-top: 10px;">
                                    <small style="font-weight: 600; display: block; margin-bottom: 4px;">After / Returned Row:</small>
                                    <?php renderResultTable($res['after']); ?>
                                </div>
                            <?php endif; ?>
                            <?php if (!empty($res['extra'])): ?>
                                <div style="margin-top: 10px;">
                                    <small style="font-weight: 600; display: block; margin-bottom: 4px;">Matching Transaction Record:</small>
                                    <?php renderResultTable($res['extra']); ?>
                                </div>
                            <?php endif; ?>
                        </div>
                    <?php endforeach; ?>
                <?php endif; ?>

                <?php if (!empty($activeQ['extra_sql'])): ?>
                    <h4 style="font-size: 13px; color: #0f3460; margin-bottom: 4px;">SQL Demonstration / Test Script</h4>
                    <div class="sql-code-box">
                        <button type="button" class="copy-btn" data-target="extra-sql-<?php echo $q; ?>">Copy SQL</button>
                        <pre id="extra-sql-<?php echo $q; ?>"><?php echo htmlspecialchars($activeQ['extra_sql']); ?></pre>
                    </div>
                <?php endif; ?>

                <?php foreach ($activeQ['queries'] as $idx => $item): ?>
                    <?php $codeId = "sql-q{$q}-{$idx}"; ?>
                    <div style="margin-bottom: 24px;">
                        <h4 style="font-size: 13.5px; color: #0f3460; margin-bottom: 4px;">
                            <?php echo htmlspecialchars($item['label']); ?>
                        </h4>
                        <div class="sql-code-box">
                            <button type="button" class="copy-btn" data-target="<?php echo $codeId; ?>">Copy SQL</button>
                            <pre id="<?php echo $codeId; ?>"><?php echo htmlspecialchars($item['sql']); ?></pre>
                        </div>

                        <?php
                        $res = runLiveQuery($pdo, $item['sql']);
                        if ($res['error']): ?>
                            <div class="alert alert-danger">
                                <strong>SQL Error:</strong> <code><?php echo htmlspecialchars($res['error']); ?></code>
                            </div>
                        <?php else: ?>
                            <div style="border: 1px solid var(--border-color); border-radius: var(--radius); overflow: hidden;">
                                <?php renderResultTable($res['rows']); ?>
                            </div>
                            <p style="font-size: 12px; color: #64748b; margin-top: 6px;">
                                Live MySQL output &bull; <?php echo count($res['rows']); ?> row(s) returned.
                            </p>
                        <?php endif; ?>
                    </div>
                <?php endforeach; ?>

                <div style="display: flex; justify-content: space-between; margin-top: 16px; padding-top: 12px; border-top: 1px solid var(--border-color);">
                    <?php if ($q > 1): ?>
                        <a href="queries.php?q=<?php echo $q - 1; ?>" class="btn btn-secondary">&larr; Previous (Q<?php echo $q - 1; ?>)</a>
                    <?php else: ?>
                        <span></span>
                    <?php endif; ?>
                    <?php if ($q < 15): ?>
                        <a href="queries.php?q=<?php echo $q + 1; ?>" class="btn btn-primary">Next (Q<?php echo $q + 1; ?>) &rarr;</a>
                    <?php endif; ?>
                </div>
            </div>
        </div>
    </section>
</div>

<?php require_once __DIR__ . '/includes/footer.php'; ?>
