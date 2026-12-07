# Running the portal on a Mac (dev)

The kit's `START.bat` and its bundled PHP and MySQL only run on Windows. These scripts do the same job on macOS (Apple Silicon) with Homebrew.

| Kit (Windows) | Mac |
|---|---|
| `START.bat`, first run | `dev/mac/setup.sh` (once) |
| `START.bat` | `dev/mac/start.sh` (`--lan` for real phones) |
| `STOP.bat` | `dev/mac/stop.sh` |
| delete `data\` folder | `dev/mac/reset.sh` (asks first) |
| MySQL 5.7 on 127.0.0.1:3307 | Homebrew `$DB_FORMULA` (default `mysql@8.4`) on 127.0.0.1:3307, data in `main/.devdb` |
| PHP 8.2 on 127.0.0.1:8100 | Homebrew `php@8.2` on 127.0.0.1:8100 (or 0.0.0.0 with `--lan`) |
| `.htaccess` ignored by `php -S` | `router-dev.php` refuses the same paths Apache does |

## One-time prerequisites

```bash
# Homebrew (asks for your Mac password once)
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zprofile && eval "$(/opt/homebrew/bin/brew shellenv)"
```

## Use

```bash
cd main
DB_FORMULA=mysql@8.4 dev/mac/setup.sh   # installs php@8.2 + the DB, imports db/portal-data.sql, writes site/config.php + site/users.php
dev/mac/start.sh                        # http://127.0.0.1:8100/index.html
dev/mac/stop.sh
```

Set `DB_FORMULA` to the formula closest to the live server (`mysql@8.0`, `mysql@8.4`, `mariadb@10.11`, ...). Homebrew has no MySQL 5.7, and the official `mysql:5.7` Docker image has no Apple Silicon build, so if live is MySQL 5.7 the nearest native choice is MySQL 8.0. If you pick a different formula later, run `reset.sh` so the data directory is rebuilt.

Reaching the portal:
- Mac browser and iOS simulator: `http://localhost:8100`
- Android emulator: `http://10.0.2.2:8100`
- real phone: run `start.sh --lan`, then open `http://<Mac LAN IP>:8100`. The phone must be on the same Wi-Fi, and macOS Firewall must allow `php` incoming connections.

Seed logins are in `README.txt` (TEST LOGINS).
