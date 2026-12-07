-- Mobile app, Phase 8: one bulk order upload per client_ref (orders.php action=bulk with client_ref). A retry with the same client_ref (double tap, dropped
-- connection) gets the first answer back instead of creating the orders again. orders.php creates this table itself on first use; this file is for a manual setup.
CREATE TABLE IF NOT EXISTS `portal_bulk_refs` (
  `username`   VARCHAR(100) NOT NULL,
  `ref`        VARCHAR(64)  NOT NULL,
  `result`     MEDIUMTEXT   NULL,
  `created_at` DATETIME     NOT NULL,
  PRIMARY KEY (`username`, `ref`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
