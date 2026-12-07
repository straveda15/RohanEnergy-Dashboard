#!/usr/bin/env bash
# Wipe the dev database and uploaded files and re-import the seed dump (like deleting the kit's "data" folder).
# Dev only: it deletes main/.devdb and main/site/pod-files. users.php / config.php are kept (pass --users to reset users.php too).
set -euo pipefail
source "$(dirname "$0")/env.sh"
read -r -p "Delete the DEV database in $DATADIR and site/pod-files, then re-import? [y/N] " ok
[[ "$ok" == y || "$ok" == Y ]] || exit 0
"$(dirname "$0")/stop.sh" || true
rm -rf "$DATADIR" "$SITE/pod-files"
[[ "${1:-}" == --users ]] && cp "$SITE/users.sample.php" "$SITE/users.php"
"$(dirname "$0")/setup.sh"
