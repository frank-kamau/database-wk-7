-- answers.sql
-- Assignment: Database Design and Normalization
-- Save and run this file in your SQL client (MySQL 8+ recommended).
-- The file demonstrates:
--   Q1: Transform ProductDetail (Products column contains comma-separated values) into 1NF.
--   Q2: Transform OrderDetails into 2NF by removing partial dependency (CustomerName depends only on OrderID).

/* -------------------------------------------------------------------------
   NOTE:
   - If you already have your ProductDetail and OrderDetails tables, run only
     the relevant sections (remove or comment out the demo CREATE/INSERTs).
   - JSON_TABLE approach requires MySQL 8.0.4+. If you don't have JSON_TABLE,
     use the recursive CTE alternative included below (also for MySQL 8+).
   ------------------------------------------------------------------------- */


-- =========================================================================
-- DEMO SETUP (optional) - create sample tables with the data from the problem
-- =========================================================================
DROP TABLE IF EXISTS ProductDetail;
CREATE TABLE ProductDetail (
  OrderID INT,
  CustomerName VARCHAR(100),
  Products TEXT
);

INSERT INTO ProductDetail (OrderID, CustomerName, Products) VALUES
(101, 'John Doe',   'Laptop, Mouse'),
(102, 'Jane Smith', 'Tablet, Keyboard, Mouse'),
(103, 'Emily Clark', 'Phone');


-- For Q2 demo: OrderDetails table (already in 1NF but with partial dependency)
DROP TABLE IF EXISTS OrderDetailsOriginal;
CREATE TABLE OrderDetailsOriginal (
  OrderID INT,
  CustomerName VARCHAR(100),
  Product VARCHAR(100),
  Quantity INT
);

INSERT INTO OrderDetailsOriginal (OrderID, CustomerName, Product, Quantity) VALUES
(101, 'John Doe', 'Laptop', 2),
(101, 'John Doe', 'Mouse', 1),
(102, 'Jane Smith', 'Tablet', 3),
(102, 'Jane Smith', 'Keyboard', 1),
(102, 'Jane Smith', 'Mouse', 2),
(103, 'Emily Clark', 'Phone', 1);


-- =========================================================================
-- QUESTION 1 — Achieving 1NF
-- Transform ProductDetail so each row contains a single product per order.
-- We'll build a new table OrderProducts(OrderID, CustomerName, Product).
-- Two options shown:
--   A) JSON_TABLE method (concise, MySQL 8+)
--   B) Recursive CTE method (MySQL 8+)
-- Choose one to run. Both produce the same normalized output.
-- =========================================================================

DROP TABLE IF EXISTS OrderProducts;
CREATE TABLE OrderProducts (
  OrderID INT,
  CustomerName VARCHAR(100),
  Product VARCHAR(255)
);

-- ------------------------
-- Option A: JSON_TABLE (recommended if available)
-- Converts "Laptop, Mouse" -> JSON array ["Laptop","Mouse"] then expands.
-- ------------------------
INSERT INTO OrderProducts (OrderID, CustomerName, Product)
SELECT
  pd.OrderID,
  pd.CustomerName,
  TRIM(jt.product) AS product
FROM
  ProductDetail pd
  JOIN JSON_TABLE(
    CONCAT('["', REPLACE(pd.Products, ', ', '","'), '"]'),
    "$[*]" COLUMNS (product VARCHAR(255) PATH "$")
  ) AS jt;

-- Verify result
SELECT 'Q1_OPTION_A' AS method, * FROM OrderProducts ORDER BY OrderID, Product;


-- If JSON_TABLE is not supported on your server, comment out Option A and use Option B.
-- ------------------------
-- Option B: Recursive CTE to split comma-separated values (alternative)
-- Note: this is a general splitting technique that handles values separated by commas.
-- ------------------------
DROP TABLE IF EXISTS OrderProducts_CTE;
CREATE TABLE OrderProducts_CTE (
  OrderID INT,
  CustomerName VARCHAR(100),
  Product VARCHAR(255)
);

WITH RECURSIVE split AS (
  -- Seed: take first token and the rest
  SELECT
    OrderID,
    CustomerName,
    TRIM(SUBSTRING_INDEX(Products, ',', 1)) AS product,
    CASE
      WHEN INSTR(Products, ',') > 0 THEN TRIM(SUBSTRING(Products, INSTR(Products, ',') + 1))
      ELSE ''
    END AS rest
  FROM ProductDetail
  UNION ALL
  -- Recurse while rest is non-empty: extract next token and remaining rest
  SELECT
    OrderID,
    CustomerName,
    TRIM(SUBSTRING_INDEX(rest, ',', 1)) AS product,
    CASE
      WHEN INSTR(rest, ',') > 0 THEN TRIM(SUBSTRING(rest, INSTR(rest, ',') + 1))
      ELSE ''
    END AS rest
  FROM split
  WHERE rest <> ''
)
INSERT INTO OrderProducts_CTE (OrderID, CustomerName, Product)
SELECT OrderID, CustomerName, product
FROM split
ORDER BY OrderID;

-- Verify result
SELECT 'Q1_OPTION_B' AS method, * FROM OrderProducts_CTE ORDER BY OrderID, Product;


-- =========================================================================
-- QUESTION 1 — Explanation / Verification
-- After running either Option A or Option B, the OrderProducts (or OrderProducts_CTE)
-- table is in 1NF: each row has a single product per order.
-- Example expected rows:
-- (101, 'John Doe', 'Laptop')
-- (101, 'John Doe', 'Mouse')
-- (102, 'Jane Smith', 'Tablet')
-- ...
-- =========================================================================


-- =========================================================================
-- QUESTION 2 — Achieving 2NF
-- Problem: OrderDetailsOriginal contains OrderID, CustomerName, Product, Quantity.
-- CustomerName depends on OrderID only → partial dependency (violates 2NF).
-- Solution: split into Orders (OrderID, CustomerName) and OrderItems (OrderID, Product, Quantity).
-- =========================================================================

-- Create Orders table (one row per order; CustomerName stored once)
DROP TABLE IF EXISTS Orders;
CREATE TABLE Orders (
  OrderID INT PRIMARY KEY,
  CustomerName VARCHAR(100)
);

-- Populate Orders from the original table (distinct OrderID rows)
INSERT INTO Orders (OrderID, CustomerName)
SELECT DISTINCT OrderID, CustomerName
FROM OrderDetailsOriginal;

-- Create OrderItems table: composite key (OrderID, Product)
DROP TABLE IF EXISTS OrderItems;
CREATE TABLE OrderItems (
  OrderID INT,
  Product VARCHAR(100),
  Quantity INT,
  PRIMARY KEY (OrderID, Product),
  FOREIGN KEY (OrderID) REFERENCES Orders(OrderID)
);

-- Populate OrderItems from original details
INSERT INTO OrderItems (OrderID, Product, Quantity)
SELECT OrderID, Product, Quantity
FROM OrderDetailsOriginal;

-- Verification: join Orders and OrderItems to get full order lines
SELECT
  o.OrderID,
  o.CustomerName,
  oi.Product,
  oi.Quantity
FROM Orders o
JOIN OrderItems oi ON o.OrderID = oi.OrderID
ORDER BY o.OrderID, oi.Product;


-- =========================================================================
-- QUESTION 2 — Explanation
-- - Orders table now contains attributes that depend only on OrderID (Order-level data).
-- - OrderItems contains attributes that depend on the composite key (OrderID, Product).
-- - No partial dependency remains: non-key columns in OrderItems (Quantity) depend on the entire PK.
-- - This structure satisfies 2NF (and moves toward 3NF if transitive dependencies are absent).
-- =========================================================================


-- OPTIONAL: If you want to remove the original (denormalized) tables after verifying:
-- DROP TABLE IF EXISTS ProductDetail;
-- DROP TABLE IF EXISTS OrderDetailsOriginal;

-- End of answers.sql
