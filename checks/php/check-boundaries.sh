#!/usr/bin/env bash
# Boundary checks for WordPress plugins (grep-based, no dependencies).
# Usage: check-boundaries.sh <plugin_dir>
# Exit code 1 if a violation is found.
set -euo pipefail

PLUGIN_DIR="${1:?usage: check-boundaries.sh <plugin_dir>}"
status=0

echo "== \$wpdb outside repository/database =="
if grep -rn --include='*.php' '\$wpdb' "$PLUGIN_DIR" \
    | grep -v -E 'class-.*-repository\.php|class-database\.php' ; then
  status=1
fi

echo "== wp_remote_* / wp_mail outside client =="
if grep -rnE --include='*.php' 'wp_remote_(get|post|request)|wp_mail\(' "$PLUGIN_DIR" \
    | grep -v -E 'class-.*-client\.php' ; then
  status=1
fi

echo "== duplicated hook registrations =="
dups=$(grep -rhoE --include='*.php' "add_(action|filter)\('[a-z_]+'" "$PLUGIN_DIR" \
  | sort | uniq -d)
if [ -n "$dups" ]; then
  echo "$dups"
  status=1
fi

echo "== getenv / \$_ENV outside bootstrap =="
if grep -rnE --include='*.php' 'getenv\(|\$_ENV\[' "$PLUGIN_DIR" \
    | grep -v -E "${PLUGIN_DIR%/}/[^/]+\.php:" ; then
  status=1
fi

exit $status
