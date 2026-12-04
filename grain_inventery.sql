-- Grain Store mini project - database schema (5 tables + audit triggers)
-- Run once:  mysql -u root -p < schema.sql

CREATE DATABASE IF NOT EXISTS grain_store;
USE grain_store;

DROP TABLE IF EXISTS audit_log;
DROP TABLE IF EXISTS bill_items;
DROP TABLE IF EXISTS bills;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS users;

-- 1) who can log in
CREATE TABLE users (
    id        INT AUTO_INCREMENT PRIMARY KEY,
    username  VARCHAR(50)  NOT NULL UNIQUE,
    password  VARCHAR(64)  NOT NULL,                 -- SHA-256 hash, never plain text
    role      ENUM('owner','cashier') NOT NULL
);

-- 2) what the shop sells (price per kg, stock in kg)
CREATE TABLE products (
    id        INT AUTO_INCREMENT PRIMARY KEY,
    name      VARCHAR(100) NOT NULL UNIQUE,
    category  VARCHAR(50)  NOT NULL,                 -- Rice, Wheat, Pulses ...
    price     DECIMAL(10,2) NOT NULL CHECK (price > 0),
    stock     DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (stock >= 0)
);

-- 3) one row per bill
CREATE TABLE bills (
    id             INT AUTO_INCREMENT PRIMARY KEY,
    bill_date      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    customer_name  VARCHAR(100) NOT NULL DEFAULT 'Walk-in',
    total          DECIMAL(10,2) NOT NULL,
    cashier_id     INT NOT NULL,
    FOREIGN KEY (cashier_id) REFERENCES users(id)
);

-- 4) the products inside each bill
CREATE TABLE bill_items (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    bill_id     INT NOT NULL,
    product_id  INT NOT NULL,
    qty         DECIMAL(10,2) NOT NULL CHECK (qty > 0),
    price       DECIMAL(10,2) NOT NULL,              -- price at the time of sale
    FOREIGN KEY (bill_id)    REFERENCES bills(id),
    FOREIGN KEY (product_id) REFERENCES products(id)
);

-- starter data. Passwords: owner / admin123  and  cashier / cash123
INSERT INTO users (username, password, role) VALUES
 ('owner',   SHA2('admin123', 256), 'owner'),
 ('cashier', SHA2('cash123', 256),  'cashier');

INSERT INTO products (name, category, price, stock) VALUES
 ('Basmati Rice',  'Rice',   110, 200),
 ('Sona Masoori',  'Rice',    62, 300),
 ('Wheat',         'Wheat',   32, 400),
 ('Atta (Flour)',  'Wheat',   40, 250),
 ('Toor Dal',      'Pulses', 150, 120),
 ('Moong Dal',     'Pulses', 120,  90),
 ('Chana Dal',     'Pulses',  95,  15),
 ('Sugar',         'Others',  45, 180);

-- ============================================================ audit log (written by triggers)

CREATE TABLE audit_log (
    id        INT AUTO_INCREMENT PRIMARY KEY,
    log_time  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    username  VARCHAR(50)  NOT NULL,        -- who did it (the backend tells MySQL via @app_user)
    action    VARCHAR(30)  NOT NULL,        -- ADD_PRODUCT, PRICE_CHANGE, RESTOCK, CREATE_BILL, LOW_STOCK, LOGIN ...
    details   VARCHAR(255) NOT NULL,
    INDEX (log_time), INDEX (username), INDEX (action)
);

DELIMITER $$

-- a product is added
CREATE TRIGGER trg_product_added AFTER INSERT ON products FOR EACH ROW
BEGIN
    INSERT INTO audit_log (username, action, details)
    VALUES (COALESCE(@app_user, 'system'), 'ADD_PRODUCT',
            CONCAT(NEW.name, ' (', NEW.category, ') - Rs.', NEW.price, '/kg, stock ', NEW.stock, ' kg'));
END$$

-- price changed / stock added / stock getting low
CREATE TRIGGER trg_product_changed AFTER UPDATE ON products FOR EACH ROW
BEGIN
    IF NEW.price <> OLD.price THEN
        INSERT INTO audit_log (username, action, details)
        VALUES (COALESCE(@app_user, 'system'), 'PRICE_CHANGE', CONCAT(NEW.name, ': Rs.', OLD.price, ' -> Rs.', NEW.price));
    END IF;
    IF NEW.stock > OLD.stock THEN
        INSERT INTO audit_log (username, action, details)
        VALUES (COALESCE(@app_user, 'system'), 'RESTOCK',
                CONCAT(NEW.name, ': +', (NEW.stock - OLD.stock), ' kg (now ', NEW.stock, ' kg)'));
    END IF;
    IF NEW.stock < 20 AND OLD.stock >= 20 THEN
        INSERT INTO audit_log (username, action, details)
        VALUES (COALESCE(@app_user, 'system'), 'LOW_STOCK', CONCAT(NEW.name, ' fell below 20 kg (', NEW.stock, ' kg left)'));
    END IF;
END$$

-- a bill is issued
CREATE TRIGGER trg_bill_created AFTER INSERT ON bills FOR EACH ROW
BEGIN
    INSERT INTO audit_log (username, action, details)
    VALUES (COALESCE(@app_user, 'system'), 'CREATE_BILL',
            CONCAT('Bill #', NEW.id, ' for ', NEW.customer_name, ', total Rs.', NEW.total));
END$$

-- nobody (not even the owner) can edit or delete the log
CREATE TRIGGER trg_audit_no_update BEFORE UPDATE ON audit_log FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The audit log cannot be changed.';
END$$

CREATE TRIGGER trg_audit_no_delete BEFORE DELETE ON audit_log FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The audit log cannot be deleted.';
END$$

DELIMITER ;
