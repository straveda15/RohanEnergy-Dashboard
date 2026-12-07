-- Phase 3 (mobile app): one NEW table. No existing table or row is changed.
-- orders.php also creates it by itself the first time the app saves an order with a client_ref; running this once in phpMyAdmin is the same thing.
CREATE TABLE IF NOT EXISTS `portal_order_refs` (
  `username`   VARCHAR(100) NOT NULL,              -- who saved the order
  `client_ref` VARCHAR(64)  NOT NULL,              -- the app's id of one order form (a double tap / retry sends the same one)
  `order_id`   INT          NOT NULL DEFAULT 0,    -- the order it made
  `created_at` DATETIME     NOT NULL,
  PRIMARY KEY (`username`, `client_ref`),
  KEY `idx_order` (`order_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
