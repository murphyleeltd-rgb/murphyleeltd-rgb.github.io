#!/bin/bash
# payfix2.sh — fix the webhook 500: when a payment link is reopened after
# the customer paid, the shop points the invoice's pending payment at the
# NEW session, so the paid session's webhook matches nothing and throws.
# This patches confirmCardPaymentFromStripeWebhook in actions.ts to fall
# back to the invoice's pending card payment (exact amount + currency,
# signature already verified) and record the session that really paid.
# Backs up first, stops if the expected code is not found, rebuilds,
# then self-tests. Ends PAYFIX2-DONE.
set -u
cd /root/decena-shop/shop-app || { echo "PAYFIX2-STOP: no shop dir"; exit 1; }
F=server/src/actions.ts
cp "$F" "$F.bak-payfix2"
python3 - "$F" <<'PYEOF'
import sys
path = sys.argv[1]
src = open(path).read()
anchor = '''  const [payment] = await db
    .select()
    .from(schema.payments)
    .where(
      and(
        eq(schema.payments.providerRef, record.stripeSessionId),
        eq(schema.payments.method, "card"),
        eq(schema.payments.provider, "stripe"),
      ),
    )
    .limit(1);
  if (!payment) {
    throw new Error(
      `No card payment in the shop matches Stripe checkout session ${record.stripeSessionId} (invoice ${record.invoiceRef}, order ${record.orderRef}). Nothing was marked paid.`,
    );
  }
'''
replacement = '''  let [payment] = await db
    .select()
    .from(schema.payments)
    .where(
      and(
        eq(schema.payments.providerRef, record.stripeSessionId),
        eq(schema.payments.method, "card"),
        eq(schema.payments.provider, "stripe"),
      ),
    )
    .limit(1);
  if (!payment) {
    // Fallback (fixed 2026-12-29): if the payment link was reopened after
    // the customer paid, the shop created a newer checkout session and
    // pointed this invoice's one pending card payment at it, so the
    // session that was actually paid no longer matches any payment row
    // and the webhook would be refused even though the money was taken.
    // The webhook is signature-verified and carries the invoice and
    // order references the shop itself put on the session, so adopt the
    // invoice's pending card payment when the amount and currency also
    // match exactly, and record the session that really paid on it.
    const [fbInvoice] = await db
      .select()
      .from(schema.invoices)
      .where(
        and(
          eq(schema.invoices.number, record.invoiceRef),
          eq(schema.invoices.orderReference, record.orderRef),
        ),
      )
      .limit(1);
    if (fbInvoice) {
      const candidates = await db
        .select()
        .from(schema.payments)
        .where(
          and(
            eq(schema.payments.invoiceId, fbInvoice.id),
            eq(schema.payments.method, "card"),
            eq(schema.payments.provider, "stripe"),
            eq(schema.payments.status, "pending"),
            eq(schema.payments.amountPence, record.amountTotalPence),
            eq(schema.payments.currency, record.currency),
          ),
        );
      if (candidates.length === 1) {
        await db
          .update(schema.payments)
          .set({ providerRef: record.stripeSessionId, updatedAt: new Date() })
          .where(eq(schema.payments.id, candidates[0].id));
        payment = { ...candidates[0], providerRef: record.stripeSessionId };
      }
    }
  }
  if (!payment) {
    throw new Error(
      `No card payment in the shop matches Stripe checkout session ${record.stripeSessionId} (invoice ${record.invoiceRef}, order ${record.orderRef}). Nothing was marked paid.`,
    );
  }
'''
if src.count(anchor) != 1:
    print("PAYFIX2-STOP: anchor found %d times, expected 1" % src.count(anchor))
    sys.exit(1)
open(path, "w").write(src.replace(anchor, replacement))
print("PATCHED OK")
PYEOF
if [ $? -ne 0 ]; then echo "PAYFIX2-STOP: patch failed, backup kept at $F.bak-payfix2"; exit 1; fi
grep -c "Fallback (fixed 2026-12-29)" "$F"
echo "== REBUILD + RESTART =="
docker compose up -d --build
echo "== WAIT FOR PAYMENTS HEALTH =="
for i in $(seq 1 30); do
  H=$(curl -s http://127.0.0.1:8323/health || true)
  echo "try $i: $H"
  case "$H" in *true*) break;; esac
  sleep 2
done
echo "== WEBHOOK UNSIGNED TEST (expect 400) =="
curl -s -o /dev/null -w "WEBHOOK-UNSIGNED: %{http_code}\n" -X POST http://127.0.0.1:8323/payments/webhook -d '{}'
echo "== SHOP FRONT TEST (expect 200) =="
curl -s -o /dev/null -w "SHOP-8330: %{http_code}\n" http://127.0.0.1:8330/
echo "PAYFIX2-DONE"
