<?php
/**
 * setup.php — Diagnostic script for HPCL DEF Dashboard
 *
 * PURPOSE: Run this ONCE after uploading to verify your database columns
 *          and check that config.php is correct.
 *
 * ACCESS:  https://rohanenergy.com/HPCL-DEF-DASHBOARD/setup.php
 *
 * SECURITY: DELETE THIS FILE once setup is confirmed!
 *           Or protect it via cPanel's Password Protect Directories.
 */

// Basic IP whitelist — add your office/home IP(s) here, or leave empty to skip
$allowedIPs = [
    // '203.0.113.10',   // example — replace with your IP
];
if (!empty($allowedIPs) && !in_array($_SERVER['REMOTE_ADDR'], $allowedIPs, true)) {
    http_response_code(403);
    die('Access denied.');
}

require_once __DIR__ . '/config.php';

$errors  = [];
$info    = [];
$colInfo = [];
$sampleRows = [];

// ── 1. Test DB connection ─────────────────────────────────────────────────────
try {
    $pdo = new PDO(
        'mysql:host=' . DB_HOST . ';dbname=' . DB_NAME . ';charset=utf8mb4',
        DB_USER, DB_PASS,
        [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]
    );
    $info[] = 'DB connection: OK';
} catch (Exception $e) {
    $errors[] = 'DB connection FAILED: ' . $e->getMessage();
    $pdo = null;
}

// ── 2. Check table exists ─────────────────────────────────────────────────────
if ($pdo) {
    try {
        $tables = $pdo->query("SHOW TABLES LIKE '" . DB_TABLE . "'")->fetchAll();
        if ($tables) {
            $info[] = 'Table "' . DB_TABLE . '": found';
        } else {
            $errors[] = 'Table "' . DB_TABLE . '" NOT FOUND. Check DB_TABLE in config.php.';
            // List available tables to help
            $allTables = $pdo->query('SHOW TABLES')->fetchAll(PDO::FETCH_COLUMN);
            $info[] = 'Available tables: ' . implode(', ', $allTables);
        }
    } catch (Exception $e) {
        $errors[] = 'Table check failed: ' . $e->getMessage();
    }
}

// ── 3. Show columns ───────────────────────────────────────────────────────────
if ($pdo && !$errors) {
    try {
        $cols = $pdo->query('SHOW COLUMNS FROM `' . DB_TABLE . '`')->fetchAll(PDO::FETCH_ASSOC);
        foreach ($cols as $c) {
            $colInfo[] = [
                'Field'   => $c['Field'],
                'Type'    => $c['Type'],
                'Key'     => $c['Key'],
                'Default' => $c['Default'] ?? '',
            ];
        }

        // Check if there is a primary key
        $hasPK = false;
        foreach ($colInfo as $c) {
            if ($c['Key'] === 'PRI') { $hasPK = true; break; }
        }
        if (!$hasPK) {
            $errors[] = 'No PRIMARY KEY found on table "' . DB_TABLE . '". ' .
                        'Edit/Delete will not work. Run in phpMyAdmin > SQL: ' .
                        'ALTER TABLE `' . DB_TABLE . '` ADD `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY FIRST;';
        }

    } catch (Exception $e) {
        $errors[] = 'SHOW COLUMNS failed: ' . $e->getMessage();
    }
}

// ── 4. Row count + sample ─────────────────────────────────────────────────────
if ($pdo && !$errors) {
    try {
        $count = $pdo->query('SELECT COUNT(*) FROM `' . DB_TABLE . '`')->fetchColumn();
        $info[] = 'Row count: ' . number_format($count);
        $sampleRows = $pdo->query('SELECT * FROM `' . DB_TABLE . '` LIMIT 3')->fetchAll(PDO::FETCH_ASSOC);
    } catch (Exception $e) {
        $errors[] = 'Row count failed: ' . $e->getMessage();
    }
}

// ── 5. Verify config column map ───────────────────────────────────────────────
$configCheck = [];
if ($pdo && $colInfo) {
    $actualFields = array_column($colInfo, 'Field');
    foreach (DB_COL_MAP as $key => $configuredName) {
        if ($key === 'id') continue;
        $found = in_array($configuredName, $actualFields, true);
        $configCheck[] = [
            'config_key'   => $key,
            'configured_as'=> $configuredName,
            'exists'       => $found ? 'YES' : 'NO — UPDATE config.php!',
        ];
    }
}

?><!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<title>DEF Dashboard Setup</title>
<style>
body{font-family:monospace;background:#0f172a;color:#e2e8f0;padding:2rem;font-size:13px}
h1{color:#38bdf8;margin-bottom:1.5rem}
h2{color:#94a3b8;margin:1.5rem 0 .5rem;font-size:14px;text-transform:uppercase;letter-spacing:1px}
.ok{color:#4ade80}.err{color:#f87171}.warn{color:#fbbf24}
table{border-collapse:collapse;width:100%;margin:.5rem 0}
th,td{padding:6px 12px;text-align:left;border:1px solid #334155;font-size:12px}
th{background:#1e293b;color:#94a3b8}
pre{background:#1e293b;padding:1rem;border-radius:6px;overflow-x:auto;color:#86efac}
.box{background:#1e293b;border:1px solid #334155;border-radius:8px;padding:1rem;margin:.5rem 0}
.badge-no{color:#f87171;font-weight:bold}
.badge-yes{color:#4ade80}
</style>
</head>
<body>
<h1>HPCL DEF Dashboard — Setup Diagnostics</h1>

<?php if ($errors): ?>
<h2>Errors</h2>
<?php foreach ($errors as $e): ?>
<div class="box err"><?= htmlspecialchars($e) ?></div>
<?php endforeach; ?>
<?php endif; ?>

<?php if ($info): ?>
<h2>Status</h2>
<?php foreach ($info as $i): ?>
<div class="box ok"><?= htmlspecialchars($i) ?></div>
<?php endforeach; ?>
<?php endif; ?>

<?php if ($colInfo): ?>
<h2>Actual Table Columns — copy these into config.php DB_COL_MAP</h2>
<table>
<tr><th>Field (column name)</th><th>Type</th><th>Key</th></tr>
<?php foreach ($colInfo as $c): ?>
<tr>
<td><strong><?= htmlspecialchars($c['Field']) ?></strong></td>
<td><?= htmlspecialchars($c['Type']) ?></td>
<td><?= $c['Key'] === 'PRI' ? '<span class="ok">PRIMARY</span>' : htmlspecialchars($c['Key']) ?></td>
</tr>
<?php endforeach; ?>
</table>
<?php endif; ?>

<?php if ($configCheck): ?>
<h2>config.php Column Map Verification</h2>
<table>
<tr><th>Dashboard Field</th><th>config.php value</th><th>Exists in table?</th></tr>
<?php foreach ($configCheck as $c): ?>
<tr>
<td><?= htmlspecialchars($c['config_key']) ?></td>
<td><?= htmlspecialchars($c['configured_as']) ?></td>
<td class="<?= $c['exists'] === 'YES' ? 'badge-yes' : 'badge-no' ?>"><?= htmlspecialchars($c['exists']) ?></td>
</tr>
<?php endforeach; ?>
</table>
<?php endif; ?>

<?php if ($sampleRows): ?>
<h2>Sample Rows (first 3)</h2>
<pre><?= htmlspecialchars(json_encode($sampleRows, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE)) ?></pre>
<?php endif; ?>

<?php
// ── 6. Check/create pending_entries table ─────────────────────────────────
$pendingInfo = [];
if ($pdo) {
    try {
        $ptExists = $pdo->query("SHOW TABLES LIKE '" . PENDING_TABLE . "'")->fetch();
        if ($ptExists) {
            $pendingInfo[] = 'Pending entries table: found';
            $pCount = $pdo->query('SELECT COUNT(*) FROM `' . PENDING_TABLE . '`')->fetchColumn();
            $pendingInfo[] = 'Pending entries count: ' . number_format($pCount);
            // Ensure rejection_reason column is present
            $colCheck = $pdo->query("SHOW COLUMNS FROM `" . PENDING_TABLE . "` LIKE 'rejection_reason'")->fetch();
            if (!$colCheck) {
                $pdo->exec("ALTER TABLE `" . PENDING_TABLE . "` ADD `rejection_reason` TEXT DEFAULT NULL");
                $pendingInfo[] = 'Added rejection_reason column to pending table';
            }
        } else {
            // Auto-create the pending_entries table
            $createSQL = "CREATE TABLE `" . PENDING_TABLE . "` (
                `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
                `date` VARCHAR(20),
                `sale_type` VARCHAR(100),
                `outlet` VARCHAR(255),
                `ro_code` VARCHAR(50),
                `location` VARCHAR(255),
                `district` VARCHAR(100),
                `state` VARCHAR(100),
                `sales_area` VARCHAR(100),
                `ro` VARCHAR(100),
                `zone` VARCHAR(100),
                `item` VARCHAR(255),
                `ea` INT DEFAULT 0,
                `vol` INT DEFAULT 0,
                `status` ENUM('pending','approved','rejected') DEFAULT 'pending',
                `submitted_by` VARCHAR(50),
                `submitted_at` DATETIME DEFAULT CURRENT_TIMESTAMP,
                `reviewed_by` VARCHAR(50) DEFAULT NULL,
                `reviewed_at` DATETIME DEFAULT NULL,
                `rejection_reason` TEXT DEFAULT NULL
            ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;";
            $pdo->exec($createSQL);
            $pendingInfo[] = 'Pending entries table: CREATED successfully';
        }
    } catch (Exception $e) {
        $errors[] = 'Pending table check/create failed: ' . $e->getMessage();
    }
}
?>

<?php if ($pendingInfo): ?>
<h2>Pending Entries Table</h2>
<?php foreach ($pendingInfo as $pi): ?>
<div class="box ok"><?= htmlspecialchars($pi) ?></div>
<?php endforeach; ?>
<?php endif; ?>

<h2>Next Steps</h2>
<div class="box">
1. Fix any errors shown above<br>
2. Update config.php DB_COL_MAP with the exact column names from the table above<br>
3. If no PRIMARY KEY: run in phpMyAdmin &rarr; SQL:<br>
<pre>ALTER TABLE `<?= htmlspecialchars(DB_TABLE) ?>` ADD `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY FIRST;</pre>
4. Test the API: <a href="api.php?action=sales" style="color:#38bdf8">api.php?action=sales</a><br>
5. <strong class="err">DELETE this setup.php file once everything is working!</strong>
</div>

</body>
</html>
