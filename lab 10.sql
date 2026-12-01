create database lab_10;

drop table accounts;
drop table products;


CREATE TABLE accounts (
                          id SERIAL PRIMARY KEY,
                          name VARCHAR(100) NOT NULL,
                          balance DECIMAL(10, 2) DEFAULT 0.00
);

CREATE TABLE products (
                          id SERIAL PRIMARY KEY,

                          shop VARCHAR(100) NOT NULL,
                          product VARCHAR(100) NOT NULL,
                          price DECIMAL(10, 2) NOT NULL
);

INSERT INTO accounts (name, balance) VALUES
                                         ('Alice', 1000.00),
                                         ('Bob',    500.00),
                                         ('Wally',  750.00);

INSERT INTO products (shop, product, price) VALUES
                                                ('Joe''s Shop', 'Coke',  2.50),
                                                ('Joe''s Shop', 'Pepsi', 3.00);



BEGIN;
UPDATE accounts SET balance = balance - 100.00 WHERE name = 'Alice';
UPDATE accounts SET balance = balance + 100.00 WHERE name = 'Bob';
COMMIT;

SELECT name, balance FROM accounts ORDER BY id;


-- a) After the transfer, Alice has 900.00 and Bob has 600.00.
-- b) Both UPDATE statements must be in the same transaction so that
--    the debit and credit are either both committed or both rolled back.
-- c) With autocommit, a crash between the two UPDATE statements could
--    leave Alice debited by 100.00 without Bob receiving the money.

BEGIN;
UPDATE accounts SET balance = balance - 500.00 WHERE name = 'Alice';
SELECT name, balance FROM accounts WHERE name = 'Alice';  -- 400.00
ROLLBACK;

SELECT name, balance FROM accounts WHERE name = 'Alice';  -- 900.00

-- a) After the UPDATE but before ROLLBACK, Alice had 400.00.
-- b) After ROLLBACK, Alice had 900.00 again.
-- c) Use ROLLBACK when an operation cannot be completed. For example,
--    roll back a transfer if the recipient's account does not exist.

-- Task 3. SAVEPOINT

BEGIN;

UPDATE accounts
SET balance = balance - 100.00
WHERE name = 'Alice';

SAVEPOINT my_savepoint;

UPDATE accounts
SET balance = balance + 100.00
WHERE name = 'Bob';

SELECT name, balance FROM accounts WHERE name = 'Bob';

ROLLBACK TO SAVEPOINT my_savepoint;

UPDATE accounts
SET balance = balance + 100.00
WHERE name = 'Wally';

COMMIT;

SELECT name, balance FROM accounts ORDER BY id;

-- a) After COMMIT: Alice has 800.00, Bob has 600.00, and Wally has 850.00.
-- b) Bob's balance temporarily reached 700.00 inside the transaction,
--    but ROLLBACK TO undid the credit. His final balance is 600.00.
-- c) A SAVEPOINT lets you undo only the incorrect part of a transaction.
--    Here, it lets you change the recipient without repeating Alice's debit.


--step 1 t1
BEGIN ISOLATION LEVEL READ COMMITTED;

SELECT product, price
FROM products
WHERE shop = 'Joe''s Shop'
ORDER BY product;

-- Step 2: T2. i used separate terminal and marked them t1 t 2.
BEGIN;

DELETE FROM products WHERE shop = 'Joe''s Shop';

INSERT INTO products (shop, product, price)
VALUES ('Joe''s Shop', 'Fanta', 3.50);

COMMIT;

-- Step 3: T1. Run this block after T2 commits.
SELECT product, price
FROM products
WHERE shop = 'Joe''s Shop'
ORDER BY product;

COMMIT;


-- a) The first SELECT sees Coke (2.50) and Pepsi (3.00).
--    After T2 commits, the second SELECT sees only Fanta (3.50).

--i will just reset my tables

-- Step 1: T1. Run this block and leave the transaction open.
BEGIN ISOLATION LEVEL SERIALIZABLE;

SELECT product, price
FROM products
WHERE shop = 'Joe''s Shop'
ORDER BY product;

-- Step 2: T2. Run this block and commit.
BEGIN;

DELETE FROM products WHERE shop = 'Joe''s Shop';

INSERT INTO products (shop, product, price)
VALUES ('Joe''s Shop', 'Fanta', 3.50);

COMMIT;

-- Step 3: T1. Run this block after T2 commits.
SELECT product, price
FROM products
WHERE shop = 'Joe''s Shop'
ORDER BY product;

COMMIT;

-- b) Both SELECT statements in T1 see Coke (2.50) and Pepsi (3.00).
-- c) READ COMMITTED uses a new snapshot for each SELECT. In this example,
--    SERIALIZABLE uses the same snapshot for both SELECT statements.

-- Task 5. Phantom Read

-- Step 1: T1. Run this block and leave the transaction open.
BEGIN ISOLATION LEVEL REPEATABLE READ;

SELECT MAX(price) AS max_price, MIN(price) AS min_price
FROM products
WHERE shop = 'Joe''s Shop';

-- Step 2: T2. Insert Sprite and commit.
BEGIN;

INSERT INTO products (shop, product, price)
VALUES ('Joe''s Shop', 'Sprite', 4.00);

COMMIT;

-- Step 3: T1. Repeat the query after T2 commits.
SELECT MAX(price) AS max_price, MIN(price) AS min_price
FROM products
WHERE shop = 'Joe''s Shop';

COMMIT;

-- Step 4: T1. Run a check outside the original transaction.
SELECT MAX(price) AS max_price, MIN(price) AS min_price
FROM products
WHERE shop = 'Joe''s Shop';

-- a) T1 does not see Sprite inside the transaction. Both queries return
--    MAX = 3.50 and MIN = 3.50. After COMMIT, MAX becomes 4.00.
-- b) A phantom read occurs when the same query returns a different set
--    of matching rows after another transaction commits changes.
-- c) In PostgreSQL, REPEATABLE READ and SERIALIZABLE both prevent
--    phantom reads.


-- Task 6. Dirty Read

-- Step 1: T1. Run this block and leave the transaction open.
BEGIN ISOLATION LEVEL READ UNCOMMITTED;

SELECT product, price
FROM products
WHERE shop = 'Joe''s Shop'
ORDER BY product;

-- Step 2: T2. Change the price, but do not commit or roll back yet.
BEGIN;

UPDATE products
SET price = 99.99
WHERE shop = 'Joe''s Shop' AND product = 'Fanta';

-- Step 3: T1. Read while the update in T2 is still uncommitted.
SELECT product, price
FROM products
WHERE shop = 'Joe''s Shop'
ORDER BY product;

-- Step 4: T2. Undo the price change.
ROLLBACK;

-- Step 5: T1. Read again and end the transaction.
SELECT product, price
FROM products
WHERE shop = 'Joe''s Shop'
ORDER BY product;

COMMIT;

-- a) T1 sees Fanta at 3.50 in all three queries, not 99.99.
--    If T1 could see 99.99, it might use a price that T2 later rolls back.
-- b) A dirty read occurs when a transaction reads another transaction's
--    changes before they are committed.
-- c) Where dirty reads are allowed, READ UNCOMMITTED can cause
--    applications to act on changes that never commit. In PostgreSQL,
--    READ UNCOMMITTED behaves like READ COMMITTED, so this cannot happen.



-- 1. ACID properties:
--    Atomicity: A transfer's debit and credit either both happen or neither does.
--    Consistency: A valid transaction preserves database constraints and rules.
--    For example, a withdrawal must not violate a nonnegative balance rule.
--    Isolation: Another session cannot see an uncommitted transfer.
--    Durability: A committed transfer survives a crash under normal
--    durability settings.

-- 2. COMMIT saves a transaction's changes. ROLLBACK discards them.

-- 3. Use SAVEPOINT to undo only part of a transaction. For example,
--    undo a credit to the wrong account without undoing the original debit.

-- 4. In PostgreSQL, READ UNCOMMITTED behaves like READ COMMITTED.
--    READ COMMITTED uses a new snapshot for each statement.
--    REPEATABLE READ uses a stable snapshot but can still allow results
--    that do not match any sequential execution of the transactions.
--    SERIALIZABLE ensures that successfully committed transactions produce
--    a result equivalent to running them one at a time in some order.

-- 5. A dirty read means reading another transaction's uncommitted changes.
--    The SQL standard allows it under READ UNCOMMITTED. PostgreSQL does not.

-- 6. A non-repeatable read occurs when reading the same row twice returns
--    different values. For example, under READ COMMITTED, the first SELECT
--    sees Fanta at 3.50, another transaction commits a price of 4.00,
--    and the second SELECT sees 4.00.

-- 7. A phantom read occurs when repeating a query returns a different set
--    of matching rows. In PostgreSQL, REPEATABLE READ and SERIALIZABLE prevent it.

-- 8. READ COMMITTED is a good choice when a consistent snapshot per
--    statement is enough. It avoids the extra checks and potential
--    serialization retries associated with SERIALIZABLE.

-- 9. Transactions commit related changes together, while isolation controls
--    what concurrent sessions can see. For example, an UPDATE with a balance
--    check in its WHERE clause prevents a second withdrawal under
--    READ COMMITTED if the first leaves insufficient funds.

-- 10. Uncommitted changes do not become visible as committed data after
--     a crash. PostgreSQL uses write-ahead logging (WAL) to recover
--     committed changes.