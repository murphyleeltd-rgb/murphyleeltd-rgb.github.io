#!/bin/bash
# stagefix.sh — Decena shop CUSTOMER TEXT CLEAN-UP (owner's direction,
# 2026-12-31 ~00:36, after the decenafood.co.uk domain switch went
# live: scrolling the live shop he spotted "Track or change a guest
# order (Stage 10)" on the customer side and ordered the builder
# stage labels taken off what customers see).
#
# WHAT CHANGES — text only, in client/src/App.tsx. Thirteen
# customer-visible strings lose their build-stage leftovers:
#   1  "Track or change a guest order (Stage 10)" -> no "(Stage 10)"
#   2  "give the driver your delivery code (Stage 10)." -> no label
#   3  "it appears here (Stage 5), with its automatic invoice below
#       (Stage 6)." -> both labels gone
#   4  Customer order badge "TEST ORDER — Stage 10 demo" -> "TEST ORDER"
#   5  "Invoices (Stage 6)" -> "Invoices"
#   6  "(staging: it opens the Stage 7 test checkout — no real money
#       moves)" removed entirely (the shop takes real payments now)
#   7  "(staging: simulated WhatsApp send)" removed entirely
#   8  "Receipts (Stage 7)" -> "Receipts"
#   9  "My WhatsApp messages (Stage 4)" -> "My WhatsApp messages"
#   10 WhatsApp paragraph: the "<strong>Staging:</strong>" lead-in and
#       "are simulated on this test copy;" replaced with the truthful
#       "Messages here stay inside the shop for now; ..."
#   11 "everything this staging shop holds about you" -> "this shop"
#   12 Ways to pay: the whole sentence "This is the staging copy:
#       checkout is in test mode and no real money moves here."
#       removed (it was shown to every customer, not gated by any
#       test-mode flag)
#   13 Email status wording: "emailed (staging simulation — see the
#       Email log)" -> "emailed — see the Email log"; "recorded before
#       Stage 9" -> "recorded before email logging began"
#
# WHAT DOES NOT CHANGE: no behaviour, no data, no prices, no
# settings. Code comments keep their stage notes. Staff and Admin
# headings, quick links and audit-log labels keep theirs (staff-only
# text, out of scope — including the staff-side "TEST ORDER — Stage
# 10 demo" badge, which stays). localStorage key names untouched.
# Nothing in server/ is touched.
#
# Applies a unified patch (generated from the exact pre-change
# baseline: the local shop copy = server files after emailfix; the
# hunks sit only in regions numberfix never touched, so this applies
# cleanly whether or not numberfix has already run) with
# patch --fuzz=0 after a dry run; backs up the file it touches first
# (including the database, if present); rebuilds/restarts;
# self-tests. Stops safe (STAGEFIX-STOP) if anything does not match.
# Prints no secrets. Ends STAGEFIX-DONE.
set -u
cd /root/decena-shop/shop-app || { echo "STAGEFIX-STOP: no shop dir"; exit 1; }

echo "== PRE-CHECKS =="
command -v patch >/dev/null || { echo "STAGEFIX-STOP: patch command not found"; exit 1; }
grep -q "Track or change a guest order (Stage 10)" client/src/App.tsx || { echo "STAGEFIX-STOP: guest order heading missing in client App.tsx — baseline mismatch, nothing changed"; exit 1; }
grep -q "My WhatsApp messages (Stage 4)" client/src/App.tsx || { echo "STAGEFIX-STOP: WhatsApp heading missing in client App.tsx — baseline mismatch, nothing changed"; exit 1; }
if grep -q "Messages here stay inside the shop for now" client/src/App.tsx; then echo "STAGEFIX-STOP: stagefix text already present — not applying twice"; exit 1; fi

echo "== BACKUPS =="
cp client/src/App.tsx client/src/App.tsx.bak-stagefix && echo "backed up client/src/App.tsx"
[ -f data/shop.db ] && cp data/shop.db data/shop.db.bak-stagefix && echo "backed up data/shop.db"

cat > /tmp/stagefix.patch <<'PATCHEOF'
--- a/client/src/App.tsx	2026-12-31	00:39:33.391017027 +0000
+++ b/client/src/App.tsx	2026-12-31	00:39:56.037329419 +0000
@@ -315,7 +315,7 @@
     case "sent":
       return "emailed (real send — see the Email log)";
     case "sent_simulated":
-      return "emailed (staging simulation — see the Email log)";
+      return "emailed — see the Email log";
     case "failed_see_email_log":
       return "email FAILED — see the Email log for the reason and the fallback noted";
     case "no_email_address":
@@ -323,7 +323,7 @@
     case "not_sent_yet":
       return "email not sent yet — it goes when the invoice is approved and sent";
     case "recorded_for_stage_9":
-      return "recorded before Stage 9 — new sends are emailed and logged";
+      return "recorded before email logging began — new sends are emailed and logged";
     default:
       return status;
   }
@@ -754,10 +754,7 @@
       <p className="mt-3 text-sm text-[var(--dim)]">
         Card payments are taken by Stripe on its own secure page — Decena never sees or stores
         your card details. Apple Pay, Google Pay, Klarna, Clearpay and PayPal appear at the
-        checkout when Stripe offers them for Decena&apos;s account.{" "}
-        <strong className="text-[var(--text)]">
-          This is the staging copy: checkout is in test mode and no real money moves here.
-        </strong>
+        checkout when Stripe offers them for Decena&apos;s account.
       </p>
     </section>
   );
@@ -4601,7 +4598,7 @@
       className="mt-6 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-5"
     >
       <h2 id="guest-order-heading" className="font-display text-xl font-bold">
-        Track or change a guest order (Stage 10)
+        Track or change a guest order
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Ordered without an account? Paste your invoice payment link below — the same link from
@@ -5328,13 +5325,13 @@
               and on the management WhatsApp number at once. Only an order you have
               already paid for, once packing has begun, needs staff approval to change.
               When your order is out for delivery you can confirm it has arrived here, or
-              give the driver your delivery code (Stage 10).
+              give the driver your delivery code.
             </p>
             {data.orders.length === 0 ? (
               <p className="mt-1 text-sm text-[var(--dim)]">
                 No orders on your account yet. When you order on WhatsApp, by phone or in the
-                shop, staff add the order to your account and it appears here (Stage 5), with
-                its automatic invoice below (Stage 6). You can also place an order online at
+                shop, staff add the order to your account and it appears here, with
+                its automatic invoice below. You can also place an order online at
                 the basket checkout — it appears here straight away.
               </p>
             ) : (
@@ -5346,7 +5343,7 @@
                         <strong>{order.reference}</strong>{" "}
                         {order.isTestOrder && (
                           <span className="rounded-full bg-red-700 px-2 py-0.5 text-sm font-semibold text-white">
-                            TEST ORDER — Stage 10 demo
+                            TEST ORDER
                           </span>
                         )}{" "}
                         <span className="text-[var(--dim)]">
@@ -5403,7 +5400,7 @@
             )}
           </div>
           <div>
-            <h3 className="font-display text-lg font-bold">Invoices (Stage 6)</h3>
+            <h3 className="font-display text-lg font-bold">Invoices</h3>
             <p className="mt-1 text-sm text-[var(--dim)]">
               Every order gets an itemised invoice, worked out on our system — items, cutting,
               delivery, any discount and VAT, with the total in pounds. If an order changes, a
@@ -5436,10 +5433,7 @@
                     {(invoice.status === "approved" || invoice.status === "sent") && (
                       <p className="mt-2 text-sm">
                         Your secure payment link:{" "}
-                        <span className="break-all font-medium">{invoice.paymentLink}</span>{" "}
-                        <span className="text-[var(--dim)]">
-                          (staging: it opens the Stage 7 test checkout — no real money moves)
-                        </span>
+                        <span className="break-all font-medium">{invoice.paymentLink}</span>
                       </p>
                     )}
                     <InvoicePayPanel token={token} invoice={invoice} />
@@ -5451,8 +5445,7 @@
                     )}
                     {invoice.sentAt && (
                       <p className="mt-1 text-sm text-[var(--dim)]">
-                        Sent to you on {formatDateTime(invoice.sentAt)} (staging: simulated
-                        WhatsApp send).
+                        Sent to you on {formatDateTime(invoice.sentAt)}.
                       </p>
                     )}
                   </li>
@@ -5461,7 +5454,7 @@
             )}
           </div>
           <div>
-            <h3 className="font-display text-lg font-bold">Receipts (Stage 7)</h3>
+            <h3 className="font-display text-lg font-bold">Receipts</h3>
             {data.receipts.length === 0 ? (
               <p className="mt-1 text-sm text-[var(--dim)]">
                 No receipts yet. A receipt is issued automatically here the moment a payment
@@ -5523,13 +5516,12 @@
   return (
     <section aria-labelledby="mywhatsapp-heading" className="mt-6 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-5">
       <h2 id="mywhatsapp-heading" className="font-display text-xl font-bold">
-        My WhatsApp messages (Stage 4)
+        My WhatsApp messages
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Your private one-to-one conversation with Decena — never a group, and only you and
-        Decena staff can see it. <strong className="text-[var(--text)]">Staging:</strong>{" "}
-        messages here are simulated on this test copy; no real WhatsApp message is sent to or
-        from 07506 422783 yet.
+        Decena staff can see it. Messages here stay inside the shop for now; no real
+        WhatsApp message is sent to or from 07506 422783 yet.
       </p>
       {mine.isPending && <p className="mt-3 text-[var(--dim)]">Loading your messages…</p>}
       {mine.error && (
@@ -5920,7 +5912,7 @@
       <section aria-labelledby="mydata-heading" className="mt-6 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-5">
         <h2 id="mydata-heading" className="font-display text-xl font-bold">My data</h2>
         <p className="mt-1 text-sm text-[var(--dim)]">
-          Under UK GDPR you can download everything this staging shop holds about you, or delete
+          Under UK GDPR you can download everything this shop holds about you, or delete
           your account completely.
         </p>
         <div className="mt-4 flex flex-wrap gap-3">
PATCHEOF
echo "== PATCH (dry run) =="
patch -p1 --fuzz=0 --batch --dry-run < /tmp/stagefix.patch || { echo "STAGEFIX-STOP: patch dry run failed — server files differ from the expected baseline; backups kept, nothing changed"; exit 1; }
echo "== PATCH (apply) =="
patch -p1 --fuzz=0 --batch < /tmp/stagefix.patch || { echo "STAGEFIX-STOP: patch failed mid-apply — restore from the .bak-stagefix backups"; exit 1; }
echo "removed-string counts (expect 0):"
grep -c "Track or change a guest order (Stage 10)" client/src/App.tsx || true
grep -c "My WhatsApp messages (Stage 4)" client/src/App.tsx || true
grep -c "staging shop holds about you" client/src/App.tsx || true
grep -c "This is the staging copy" client/src/App.tsx || true
echo "new-string counts (expect 1):"
grep -c "Messages here stay inside the shop for now" client/src/App.tsx
grep -c "recorded before email logging began" client/src/App.tsx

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
echo "STAGEFIX-DONE"
