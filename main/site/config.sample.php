<?php
/**
 * config.sample.php — copy to config.php and fill in. config.php is NOT in git (it holds the DB password).
 *   dev (Mac):  dev/mac/setup.sh writes config.php for you (DB on 127.0.0.1:3307, user rohangma_databaseadmin / localtest).
 *   staging / prod: use the cPanel database name, user and password of that environment.
 * NOTE: auth.php derives the key that encrypts the "viewable" passwords from DB_USER / DB_PASS / DB_NAME:
 *       changing any of them makes the stored readable passwords unreadable ("Not recorded").
 */
/**
 * config.php â€” HPCL DEF Dashboard Database Configuration
 *
 * HOW TO FILL THIS IN:
 *  1. Log into cPanel â†’ MySQL Databases
 *  2. Note your database name (e.g. rohane5_defdb), username, and password
 *  3. In phpMyAdmin, click your table and run:
 *       SHOW COLUMNS FROM `your_table_name`;
 *     Copy the "Field" column values â€” paste them into COL_MAP below.
 *
 * IMPORTANT: Add a primary key to your imported table if you haven't already.
 * Run this in phpMyAdmin > SQL tab:
 *       ALTER TABLE `your_table_name`
 *         ADD `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY FIRST;
 */

// â”€â”€ Database credentials â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
define('DB_HOST', 'localhost');                   // usually localhost on cPanel; dev on the Mac: '127.0.0.1;port=3307'
define('DB_NAME', 'rohangma_DEF_Database_Sheet');  // e.g. rohane5_defdb
define('DB_USER', 'CHANGE_ME');        // e.g. rohane5_defuser
define('DB_PASS', 'CHANGE_ME');

// â”€â”€ Table name â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
define('DB_TABLE', 'def_database_sheet_final');

// â”€â”€ RO Reference Sheet (separate database) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// The RO reference sheet was imported into a different database.
// Same DB user/password â€” just a different database name.
define('RO_REF_DB', 'rohangma_Ro_Reference_Sheet');
define('RO_REF_TABLE', 'ro_reference_sheet');

// â”€â”€ Pending entries table â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
define('PENDING_TABLE', 'pending_entries');

// â”€â”€ Column name mapping â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// phpMyAdmin named the columns COL 1 â€¦ COL 13 because the CSV header row
// was imported as data rather than column names.
define('DB_COL_MAP', [
    'id'              => 'id',        // added via ALTER TABLE
    'date'            => 'COL 1',
    'sale_type'       => 'COL 2',
    'outlet'          => 'COL 3',
    'ro_code'         => 'COL 4',
    'location'        => 'COL 5',
    'district'        => 'COL 6',
    'state'           => 'COL 7',
    'sales_area'      => 'COL 8',
    'ro'              => 'COL 9',
    'zone'            => 'COL 10',
    'item'            => 'COL 11',
    'ea'              => 'COL 12',
    'vol'             => 'COL 13',
    'order_status'    => 'COL 14',
    'invoice_no'      => 'COL 15',
    'invoice_amount'  => 'COL 16',
    'submitted_hpcl'  => 'COL 17',
    'email_date'      => 'COL 18',
    'vss_date'        => 'COL 19',
    'payment_status'  => 'COL 20',
    'tata_pay_date'   => 'COL 21',
]);

// Mobile app push notifications: the Firebase service-account key file, kept OUTSIDE public_html. Leave out to send nothing.
// define('FCM_SERVICE_ACCOUNT', '/home/CPANELUSER/rohan-secrets/firebase-service-account.json');

// Dev only: lets tools/contract_check ask for short-lived app tokens (to test expiry). NEVER set this on staging or production.
// define('APP_TEST_HOOKS', true);
