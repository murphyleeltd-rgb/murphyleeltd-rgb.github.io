#!/bin/bash
# paycheck.sh — read-only: show the invoice and payment rows for the two
# test orders, so we can see which Stripe session the shop recorded.
# Opens the database read-only. Changes nothing.
echo "=== PAYCHECK START ==="
DB=$(find /var/lib/docker/volumes -name "shop.db" 2>/dev/null | head -1)
echo "DB: $DB"
python3 - "$DB" <<'PYEOF'
import sqlite3, sys
db = sqlite3.connect("file:%s?mode=ro" % sys.argv[1], uri=True)
db.row_factory = sqlite3.Row
invs = db.execute("SELECT id, number, order_reference, status, total_pence FROM invoices WHERE number LIKE 'INV-DF-100%' ORDER BY id").fetchall()
for i in invs:
    print("INVOICE:", dict(i))
    pays = db.execute("SELECT id, method, provider, provider_ref, status, amount_pence, webhook_event_id, receipt_id, failure_reason FROM payments WHERE invoice_id=? ORDER BY id", (i["id"],)).fetchall()
    for p in pays:
        print("  PAYMENT:", dict(p))
print("rows:", len(invs))
PYEOF
echo "=== PAYCHECK-DONE ==="
