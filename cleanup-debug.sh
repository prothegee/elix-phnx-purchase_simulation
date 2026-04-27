#!/usr/bin/env bash

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ── detect compose runtime ─────────────────────────────────────────────────────
if command -v docker &>/dev/null && docker compose version &>/dev/null 2>&1; then
  COMPOSE="docker compose"
elif command -v podman &>/dev/null && podman compose version &>/dev/null 2>&1; then
  COMPOSE="podman compose"
else
  echo "Error: neither 'docker compose' nor 'podman compose' found." >&2
  exit 1
fi

# ── what this will do ──────────────────────────────────────────────────────────
echo ""
echo "Cleanup targets:"
echo "  [DB]  Stop containers  : elix-phnx-sdbp, elix-phnx-sdbpsr"
echo "  [DB]  Wipe data dirs   : service-db-purchase/data/18"
echo "                           service-db-purchase_stocks_record/data/18"
echo "  [DB]  Drops            : databases, schemas (sdbp / sdbpsr), tables,"
echo "                           shared_buffers cache, replica/WAL state"
echo "  [LOG] Delete *.log     : any *.log files found in project (excl. deps/_build)"
echo "  [DB]  Restart fresh    : containers restart and re-run init SQL scripts"
echo ""
read -rp "Confirm cleanup? [Yes/y to proceed, anything else to skip]: " CONFIRM
echo ""

if [[ "$CONFIRM" != "Yes" && "$CONFIRM" != "y" ]]; then
  echo "Skipped. Nothing was changed."
  exit 0
fi

# ── stop containers ────────────────────────────────────────────────────────────
echo "[1/4] Stopping DB containers..."
(cd "$ROOT_DIR/service-db-purchase"              && $COMPOSE down) || true
(cd "$ROOT_DIR/service-db-purchase_stocks_record" && $COMPOSE down) || true

# ── wipe PostgreSQL data (shared_buffers, WAL/replica live here too) ───────────
echo "[2/4] Wiping database data directories..."
# sudo is used in case files are owned by the postgres uid inside the container
if [[ -d "$ROOT_DIR/service-db-purchase/data/18" ]]; then
  sudo rm -rf "$ROOT_DIR/service-db-purchase/data/18"
  echo "  Removed: service-db-purchase/data/18"
else
  echo "  Skipped: service-db-purchase/data/18 (not found)"
fi

if [[ -d "$ROOT_DIR/service-db-purchase_stocks_record/data/18" ]]; then
  sudo rm -rf "$ROOT_DIR/service-db-purchase_stocks_record/data/18"
  echo "  Removed: service-db-purchase_stocks_record/data/18"
else
  echo "  Skipped: service-db-purchase_stocks_record/data/18 (not found)"
fi

# ── wipe log files ─────────────────────────────────────────────────────────────
echo "[3/4] Wiping log files..."
LOG_COUNT=0
while IFS= read -r -d '' f; do
  rm -f "$f"
  echo "  Deleted: $f"
  (( LOG_COUNT++ )) || true
done < <(find "$ROOT_DIR" \
  -name "*.log" \
  ! -path "*/deps/*" \
  ! -path "*/_build/*" \
  ! -path "*/.git/*" \
  -print0 2>/dev/null)

if [[ $LOG_COUNT -eq 0 ]]; then
  echo "  No *.log files found."
fi

# ── restart databases ──────────────────────────────────────────────────────────
echo "[4/4] Starting databases fresh (init SQL will re-run automatically)..."
(cd "$ROOT_DIR/service-db-purchase"              && $COMPOSE up -d)
(cd "$ROOT_DIR/service-db-purchase_stocks_record" && $COMPOSE up -d)

echo ""
echo "Done. Allow a few seconds for PostgreSQL to initialize before starting services."
