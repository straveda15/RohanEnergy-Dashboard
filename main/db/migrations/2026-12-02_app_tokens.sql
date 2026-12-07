-- Phase 1 (mobile app): two NEW tables. No existing table or row is changed.
-- app-auth.php also creates them by itself on first use (like the other portal tables); running this file once by hand in phpMyAdmin
-- is the same thing and safe to repeat (IF NOT EXISTS).

CREATE TABLE IF NOT EXISTS `portal_app_tokens` (
  `id`              BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  `family`          CHAR(32)     NOT NULL,              -- one app sign-in (all tokens made by refreshing it)
  `user_key`        VARCHAR(100) NOT NULL,              -- username (users.php) or SAP number (outlet login)
  `is_outlet`       TINYINT(1)   NOT NULL DEFAULT 0,
  `access_hash`     CHAR(64)     NOT NULL,              -- SHA-256 of the access token (the token itself is never stored)
  `refresh_hash`    CHAR(64)     NOT NULL,              -- SHA-256 of the refresh token
  `access_expires`  DATETIME     NOT NULL,
  `refresh_expires` DATETIME     NOT NULL,
  `pass_fp`         CHAR(64)     NOT NULL,              -- fingerprint of the password at sign-in: a password change ends the sign-in
  `must_change`     TINYINT(1)   NOT NULL DEFAULT 0,    -- signed in with a default / rule password: the app asks for a new one
  `device`          VARCHAR(150) NOT NULL DEFAULT '',
  `platform`        VARCHAR(10)  NOT NULL DEFAULT '',
  `created_at`      DATETIME     NOT NULL,
  `last_used_at`    DATETIME     NULL,
  `revoked_at`      DATETIME     NULL,
  `revoked_reason`  VARCHAR(20)  NULL,                  -- signed_out | rotated | reuse_detected | password_changed | account_gone | signed_out_all
  UNIQUE KEY `uq_access` (`access_hash`),
  UNIQUE KEY `uq_refresh` (`refresh_hash`),
  KEY `idx_user` (`user_key`),
  KEY `idx_family` (`family`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `portal_app_devices` (
  `id`           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  `token_hash`   CHAR(64)     NOT NULL,                 -- SHA-256 of fcm_token (unique key; the token itself is too long to index)
  `fcm_token`    TEXT         NOT NULL,                 -- Firebase push token of the phone
  `user_key`     VARCHAR(100) NOT NULL,
  `is_outlet`    TINYINT(1)   NOT NULL DEFAULT 0,
  `family`       CHAR(32)     NOT NULL,                 -- the app sign-in it was registered with (signing out removes it)
  `platform`     VARCHAR(10)  NOT NULL DEFAULT '',
  `app_version`  VARCHAR(20)  NOT NULL DEFAULT '',
  `created_at`   DATETIME     NOT NULL,
  `last_seen_at` DATETIME     NOT NULL,
  UNIQUE KEY `uq_token` (`token_hash`),
  KEY `idx_user` (`user_key`),
  KEY `idx_family` (`family`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
