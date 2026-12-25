-- 21 Dec 2026: the mobile app's notification history (app-push.php). app-auth.php also creates it on first use.
CREATE TABLE IF NOT EXISTS `portal_app_notifications` (
    `id`         BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    `user_key`   VARCHAR(100) NOT NULL,
    `is_outlet`  TINYINT(1)   NOT NULL DEFAULT 0,
    `title`      VARCHAR(150) NOT NULL,
    `body`       VARCHAR(500) NOT NULL,
    `type`       VARCHAR(20)  NOT NULL,
    `ref_id`     INT          NOT NULL DEFAULT 0,
    `created_at` DATETIME     NOT NULL,
    `read_at`    DATETIME     NULL,
    KEY `idx_user` (`user_key`, `is_outlet`, `id`),
    KEY `idx_created` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
