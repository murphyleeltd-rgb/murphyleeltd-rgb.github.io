#!/bin/bash
# stagefix3.sh — Decena shop LAST "staging" WORDS CLEAN-UP (owner's
# direction, 2026-12-31 ~13:10, on the live call: "Not another day.
# Can you do it now?"). Runs AFTER numberfix, stagefix2, stagefix
# and eyefix (all deployed 2026-12-31). Text only — no behaviour,
# no data, no prices, no settings change.
#
# WHAT CHANGES:
#   client/index.html
#     - Browser tab title "Decena Shop (Staging)" -> "Decena Shop"
#   client/src/App.tsx
#     - Password-reset preview heading: "Email sent (staging
#       simulation — email hosting is not connected yet, ...)"
#       -> "Email preview — staff can also see it in the Email log:"
#     - Verification preview heading: same staging wording
#       -> "Email preview for {value} — staff can also see it in
#       the Email log:"
#     - 2 Admin payment-link placeholders
#       "https://staging-pay.decenafood.co.uk/pay/…"
#       -> "https://decenafood.co.uk/pay/…"
#     - WhatsApp idempotency key prefix "staging-" -> "msg-"
#       (opaque key, format never parsed)
#   server/src/actions.ts
#     - The false "(Staging: this email is simulated inside the
#       staging copy — email hosting is not connected yet, so no
#       real email was sent.)" note REMOVED from all 20 email
#       bodies (real sends already stripped it on the wire; one
#       invoice variant sat mid-body and was NOT stripped).
#       STAGING_EMAIL_SUFFIXES emptied to match.
#     - Staff record prose: "staging-simulated" -> "simulated",
#       "Staging simulation:" -> "Simulation:", "(staging test
#       mode)" -> "(test mode)", "(Stage 9)"/"(Stage 10)"/
#       "(Stage 8)" labels removed from order/invoice/receipt
#       notes, "receipt emailed (Stage 9, real SMTP delivery)"
#       -> "receipt emailed (real SMTP delivery)".
#     - Provider message id prefix "staging-sim-" -> "sim-"
#       (creation sites AND the one startsWith check changed
#       together; older records keep their old ids, untouched).
#     - Invoice payment-link fallback "https://staging-pay.
#       decenafood.co.uk" -> "https://decenafood.co.uk" (only
#       used when no public URL is configured).
#     - Fake test webhook event id "evt_staging_" -> "evt_test_".
#
# WHAT DOES NOT CHANGE: enum values ("staging_simulated",
# "staging_test" — stored in settings data), localStorage keys
# ("decena-staging-*" — changing them would sign everyone out),
# the stagingCode API field name, code comments, and the internal
# builder action descriptions. None of those is ever shown in the
# shop. Stored records keep the wording they were written with;
# only new records use the clean wording.
#
# Applies a unified patch (generated from the exact post-eyefix
# local source) with patch --fuzz=0 after a dry run; backs up the
# 3 files and the database first; rebuilds/restarts; self-tests.
# Stops safe (STAGEFIX3-STOP) if anything does not match.
# Prints no secrets. Ends STAGEFIX3-DONE.
set -u
cd /root/decena-shop/shop-app || { echo "STAGEFIX3-STOP: no shop dir"; exit 1; }

echo "== PRE-CHECKS =="
command -v patch >/dev/null || { echo "STAGEFIX3-STOP: patch command not found"; exit 1; }
grep -q "Email sent (staging simulation" client/src/App.tsx || { echo "STAGEFIX3-STOP: reset preview heading missing in client App.tsx — baseline mismatch, nothing changed"; exit 1; }
grep -q "<title>Decena Shop (Staging)</title>" client/index.html || { echo "STAGEFIX3-STOP: staging title missing in client/index.html — baseline mismatch, nothing changed"; exit 1; }
grep -q "Staging: this email is simulated" server/src/actions.ts || { echo "STAGEFIX3-STOP: email staging note missing in server actions.ts — baseline mismatch, nothing changed"; exit 1; }
grep -q "staging-simulated" server/src/actions.ts || { echo "STAGEFIX3-STOP: staging-simulated missing in server actions.ts — baseline mismatch, nothing changed"; exit 1; }
if grep -q "Email preview — staff can also see it" client/src/App.tsx; then echo "STAGEFIX3-STOP: stagefix3 text already present — not applying twice"; exit 1; fi

echo "== BACKUPS =="
cp client/src/App.tsx client/src/App.tsx.bak-stagefix3 && echo "backed up client/src/App.tsx"
cp server/src/actions.ts server/src/actions.ts.bak-stagefix3 && echo "backed up server/src/actions.ts"
cp client/index.html client/index.html.bak-stagefix3 && echo "backed up client/index.html"
[ -f data/shop.db ] && cp data/shop.db data/shop.db.bak-stagefix3 && echo "backed up data/shop.db"

cat > /tmp/stagefix3.patch <<'PATCHEOF'
--- a/client/src/App.tsx
+++ b/client/src/App.tsx
@@ -3740,8 +3740,7 @@
           {stagingCode ? (
             <div className="rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-4 text-sm">
               <p className="font-semibold">
-                Email sent (staging simulation — email hosting is not connected yet, so this
-                preview is the simulated email; staff can also see it in the Email log):
+                Email preview — staff can also see it in the Email log:
               </p>
               <p className="mt-2 text-[var(--dim)]">
                 From: support@decenafood.co.uk · Subject: Reset your Decena password
@@ -4079,9 +4078,7 @@
               {channel === "email" ? (
                 <div className="rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-4 text-sm">
                   <p className="font-semibold">
-                    Email sent to {value} (staging simulation — email hosting is not connected
-                    yet, so this preview is the simulated email; staff can also see it in the
-                    Email log):
+                    Email preview for {value} — staff can also see it in the Email log:
                   </p>
                   <p className="mt-2 text-[var(--dim)]">
                     From: info@decenafood.co.uk · Subject: Your Decena verification code
@@ -4453,7 +4450,7 @@
           aria-invalid={needsLink || undefined}
           inputMode="url"
           autoComplete="off"
-          placeholder="https://staging-pay.decenafood.co.uk/pay/…"
+          placeholder="https://decenafood.co.uk/pay/…"
           value={link}
           onChange={(e) => {
             setLink(e.target.value);
@@ -4677,7 +4674,7 @@
           value={link}
           onChange={(e) => setLink(e.target.value)}
           onBlur={() => setCheckedLink(link.trim())}
-          placeholder="https://staging-pay.decenafood.co.uk/pay/…"
+          placeholder="https://decenafood.co.uk/pay/…"
           autoComplete="off"
         />
       </div>
@@ -7798,9 +7795,9 @@
 
 function newIdempotencyKey(): string {
   try {
-    return `staging-${crypto.randomUUID()}`;
+    return `msg-${crypto.randomUUID()}`;
   } catch {
-    return `staging-${Date.now()}-${Math.floor(Math.random() * 1e9)}`;
+    return `msg-${Date.now()}-${Math.floor(Math.random() * 1e9)}`;
   }
 }
 
--- a/server/src/actions.ts
+++ b/server/src/actions.ts
@@ -966,7 +966,7 @@
 //
 // On staging, sending is SIMULATED: no real WhatsApp message is ever sent
 // and the real number +44 7506 422783 is untouched. A simulated send is
-// recorded as delivered with a "staging-sim-…" provider id, clearly
+// recorded as delivered with a "sim-…" provider id, clearly
 // labelled in the UI. Two failure paths exist so the retry flow can be
 // tested honestly: a malformed mobile number fails, and staff can tick
 // "simulate a failed first delivery" on the send form. Retries are safe:
@@ -1223,7 +1223,7 @@
   if (row.simulateFailure && row.attempts === 0) {
     return {
       ok: false,
-      error: "Staging simulation: simulated delivery failure — no message was sent. Retry to deliver it.",
+      error: "Simulation: simulated delivery failure — no message was sent. Retry to deliver it.",
     };
   }
   return { ok: true };
@@ -1241,7 +1241,7 @@
 // gate protects customers) and they work for guest orders, which have no
 // account. Delivery is simulated on staging exactly like the customer
 // notifications: a successful attempt is recorded delivered with a
-// "staging-sim-biz-…" provider id. The automatic alert for an order
+// "sim-biz-…" provider id. The automatic alert for an order
 // carries the idempotency key "biz-alert:order:{id}:new", so it can never
 // be created twice for the same order.
 // ---------------------------------------------------------------------------
@@ -1378,7 +1378,7 @@
       .set({
         status: "delivered",
         attempts: 1,
-        providerMessageId: `staging-sim-biz-${inserted.id}-1`,
+        providerMessageId: `sim-biz-${inserted.id}-1`,
         lastError: null,
         sentAt: now,
         deliveredAt: now,
@@ -1391,7 +1391,7 @@
       args.actorUserId,
       args.actorLabel,
       "whatsapp_business_alert_sent",
-      `Order alert for ${args.orderReference} sent to the business WhatsApp number +${recipient} (${args.kind === "auto_new_order" ? "automatic — new order" : args.kind === "order_revision" ? "automatic — order changed (Stage 10)" : "sent from the dashboard"}) — staging-simulated, delivered.`,
+      `Order alert for ${args.orderReference} sent to the business WhatsApp number +${recipient} (${args.kind === "auto_new_order" ? "automatic — new order" : args.kind === "order_revision" ? "automatic — order changed" : "sent from the dashboard"}) — simulated, delivered.`,
     );
     return { alert: updated ?? inserted, duplicate: false };
   }
@@ -1424,7 +1424,7 @@
 // Email hosting is NOT connected yet: on this staging copy every send is
 // SIMULATED inside the staging system and labelled as such, exactly like
 // Stage 4 WhatsApp. A simulated send to a valid address is recorded
-// delivered with a "staging-sim-email-…" provider id. Two failure paths
+// delivered with a "sim-email-…" provider id. Two failure paths
 // exist so staff see honest failures: a missing or malformed recipient
 // address always fails, and the staff manual-send form can tick
 // "simulate a failed first delivery" (the retry then succeeds). Every
@@ -1877,7 +1877,7 @@
 //     with the mail server's message id stored as the provider id.
 //   - When the SMTP settings are absent (or incomplete), NOTHING
 //     changes: the staging simulation below runs exactly as before and
-//     every record keeps its "staging-simulated" labelling. A partial
+//     every record keeps its "simulated" labelling. A partial
 //     SMTP configuration never half-sends and never claims to.
 //   - An SMTP failure is recorded as a failure with the mail server's
 //     error, in the same notification row and audit trail the
@@ -1920,10 +1920,7 @@
 // The exact trailing notes the email composers append while sending is
 // simulated. A real send removes them from the transmitted copy only
 // (see the transport note above); the stored body keeps them.
-const STAGING_EMAIL_SUFFIXES = [
-  " (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent, and checkout runs in Stripe test mode.)",
-  " (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)",
-];
+const STAGING_EMAIL_SUFFIXES: string[] = [];
 
 function bodyForRealSend(body: string): string {
   let out = body;
@@ -1934,14 +1931,14 @@
 }
 
 // Whether a recorded notification was a REAL send: simulated sends
-// always carry a "staging-sim-email-…" provider id, real sends carry
+// always carry a "sim-email-…" provider id, real sends carry
 // the mail server's message id. Used where a status field must not
 // call a real send "simulated" (or the other way round).
 function emailWasReallySent(notification: EmailNotificationRow): boolean {
   return (
     notification.status === "delivered" &&
     notification.providerMessageId !== null &&
-    !notification.providerMessageId.startsWith("staging-sim-email-")
+    !notification.providerMessageId.startsWith("sim-email-")
   );
 }
 
@@ -2024,7 +2021,7 @@
   if (row.simulateFailure && row.attempts === 0) {
     return {
       ok: false,
-      error: "Staging simulation: simulated delivery failure — no email was sent. Retry to deliver it.",
+      error: "Simulation: simulated delivery failure — no email was sent. Retry to deliver it.",
     };
   }
   return { ok: true };
@@ -2120,7 +2117,7 @@
       .set({
         status: "delivered",
         attempts: 1,
-        providerMessageId: `staging-sim-email-${inserted.id}-1`,
+        providerMessageId: `sim-email-${inserted.id}-1`,
         lastError: null,
         sentAt: now,
         deliveredAt: now,
@@ -2133,7 +2130,7 @@
       args.actorUserId,
       args.actorLabel,
       "email_notification_sent",
-      `${EMAIL_KIND_LABELS[args.kind]} email to ${inserted.recipientLabel || inserted.recipientEmail} (${inserted.recipientEmail || "no address"}) — staging-simulated, delivered. Email hosting is not connected yet, so no real email left the staging copy.`,
+      `${EMAIL_KIND_LABELS[args.kind]} email to ${inserted.recipientLabel || inserted.recipientEmail} (${inserted.recipientEmail || "no address"}) — simulated, delivered. Email hosting is not connected yet, so no real email was sent.`,
     );
     return { notification: updated ?? inserted, duplicate: false };
   }
@@ -2223,7 +2220,7 @@
     recipientLabel: recipient.label,
     kind: "order_confirmation",
     subject: `Your Decena order ${args.order.reference} — confirmation`,
-    body: `Thank you for your order ${args.order.reference}. We have received your order and will confirm the final price and delivery time. Items: ${args.itemsSummary}. Total £${gbpText(args.order.totalPence)}. ${delivery}${town}${collect} (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+    body: `Thank you for your order ${args.order.reference}. We have received your order and will confirm the final price and delivery time. Items: ${args.itemsSummary}. Total £${gbpText(args.order.totalPence)}. ${delivery}${town}${collect}`,
     idempotencyKey: `email:order:${args.order.id}:confirmation`,
     orderReference: args.order.reference,
     isGuest: recipient.isGuest,
@@ -2906,7 +2903,7 @@
   // link sent to a customer points at the real shop; the staging host is
   // kept only as the un-configured fallback, exactly as existing invoices
   // already carry it.
-  const paymentLinkBase = shopPublicUrl() || "https://staging-pay.decenafood.co.uk";
+  const paymentLinkBase = shopPublicUrl() || "https://decenafood.co.uk";
   const paymentLink = `${paymentLinkBase}/pay/${number}/${randomHex(8)}`;
   // The previous current version is kept for the record as superseded.
   for (const prev of existing) {
@@ -2963,7 +2960,7 @@
     args.actorUserId,
     args.actorLabel,
     "invoice_created",
-    `Invoice ${number} (version ${version}) for order ${args.order.reference} — total £${gbpText(totals.totalPence)}${args.automatic ? " (created automatically with the order)" : ""}. Its email (Stage 9) is sent when the invoice is approved and when it is sent to the customer.`,
+    `Invoice ${number} (version ${version}) for order ${args.order.reference} — total £${gbpText(totals.totalPence)}${args.automatic ? " (created automatically with the order)" : ""}. Its email is sent when the invoice is approved and when it is sent to the customer.`,
   );
   return invoice;
 }
@@ -3504,7 +3501,7 @@
     args.actorUserId,
     args.actorLabel,
     "order_changed",
-    `Order ${order.reference} changed (revision ${revision.revisionNumber}${args.revisionRow ? ", approved by staff" : ""}): ${computed.summary}. Total £${gbpText(previousTotalPence)} → £${gbpText(computed.totalPence)}. Revised invoice ${invoice.number} issued; the previous invoice version and its payment link are replaced.${revision.afterPackingStarted ? " Packing had already begun when the customer made this change — it applied straight away because the order was not paid yet, and the packing checklist was cleared and rebuilt from the new items." : ""}${customerNote ? ` Customer note with the change: "${customerNote}"` : ""}${paidBefore > 0 && balanceDue > 0 ? ` The customer had already paid £${gbpText(paidBefore)}, so £${gbpText(balanceDue)} is still to pay through the new invoice's payment link.` : ""}${overpaid > 0 ? ` The customer had already paid £${gbpText(paidBefore)} — £${gbpText(overpaid)} more than the new total; staff can record an approved refund through the Admin page (Stage 8).` : ""}`,
+    `Order ${order.reference} changed (revision ${revision.revisionNumber}${args.revisionRow ? ", approved by staff" : ""}): ${computed.summary}. Total £${gbpText(previousTotalPence)} → £${gbpText(computed.totalPence)}. Revised invoice ${invoice.number} issued; the previous invoice version and its payment link are replaced.${revision.afterPackingStarted ? " Packing had already begun when the customer made this change — it applied straight away because the order was not paid yet, and the packing checklist was cleared and rebuilt from the new items." : ""}${customerNote ? ` Customer note with the change: "${customerNote}"` : ""}${paidBefore > 0 && balanceDue > 0 ? ` The customer had already paid £${gbpText(paidBefore)}, so £${gbpText(balanceDue)} is still to pay through the new invoice's payment link.` : ""}${overpaid > 0 ? ` The customer had already paid £${gbpText(paidBefore)} — £${gbpText(overpaid)} more than the new total; staff can record an approved refund through the Admin page.` : ""}`,
   );
 
   // Staff are notified of the revision on the business WhatsApp number
@@ -3560,7 +3557,7 @@
       recipientLabel: recipient.label,
       kind: "order_change",
       subject: `Your Decena order ${order.reference} has been changed`,
-      body: `Hello ${recipient.label}, your Decena order ${order.reference} has been changed: ${computed.summary}. The new total is £${gbpText(computed.totalPence)} (was £${gbpText(previousTotalPence)}). A revised invoice (${invoice.number}) has been issued and replaces the previous one — please use its payment link, as the earlier link no longer works.${revision.afterPackingStarted ? " Packing had already begun on your order, but because you have not paid yet the change went through straight away and staff have been told to pack the new items." : ""}${customerNote ? ` Your note with the change: "${customerNote}"` : ""}${balanceDue > 0 && paidBefore > 0 ? ` You have already paid £${gbpText(paidBefore)}, so £${gbpText(balanceDue)} is still to pay through the new payment link.` : ""}${overpaid > 0 ? ` You had already paid £${gbpText(paidBefore)}, so we owe you £${gbpText(overpaid)} back — staff will arrange the refund.` : ""} (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+      body: `Hello ${recipient.label}, your Decena order ${order.reference} has been changed: ${computed.summary}. The new total is £${gbpText(computed.totalPence)} (was £${gbpText(previousTotalPence)}). A revised invoice (${invoice.number}) has been issued and replaces the previous one — please use its payment link, as the earlier link no longer works.${revision.afterPackingStarted ? " Packing had already begun on your order, but because you have not paid yet the change went through straight away and staff have been told to pack the new items." : ""}${customerNote ? ` Your note with the change: "${customerNote}"` : ""}${balanceDue > 0 && paidBefore > 0 ? ` You have already paid £${gbpText(paidBefore)}, so £${gbpText(balanceDue)} is still to pay through the new payment link.` : ""}${overpaid > 0 ? ` You had already paid £${gbpText(paidBefore)}, so we owe you £${gbpText(overpaid)} back — staff will arrange the refund.` : ""}`,
       idempotencyKey: `email:order:${order.id}:revision:${revision.revisionNumber}`,
       orderReference: order.reference,
       isGuest: recipient.isGuest,
@@ -3707,7 +3704,7 @@
         recipientLabel: recipient.label,
         kind: "order_change",
         subject: `Note added to your Decena order ${order.reference}`,
-        body: `Hello ${recipient.label}, you added a note to your Decena order ${order.reference}: "${customerNote}". The items on your order have not changed and the total stays £${gbpText(order.totalPence)}. Staff can see your note on the order. (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+        body: `Hello ${recipient.label}, you added a note to your Decena order ${order.reference}: "${customerNote}". The items on your order have not changed and the total stays £${gbpText(order.totalPence)}. Staff can see your note on the order.`,
         idempotencyKey: `email:order:${order.id}:note:${revisionNumber}`,
         orderReference: order.reference,
         isGuest: recipient.isGuest,
@@ -3849,7 +3846,7 @@
       recipientLabel: recipient.label,
       kind: "order_change",
       subject: `Change requested for your Decena order ${order.reference}`,
-      body: `Hello ${recipient.label}, you asked to change your Decena order ${order.reference}: ${computed.summary}. You have already paid for this order and packing has begun, so a member of staff needs to approve the change first — we will let you know. If it is approved, the total will go from £${gbpText(order.totalPence)} to £${gbpText(computed.totalPence)} and a revised invoice will be issued.${customerNote ? ` Your note with the request: "${customerNote}"` : ""} (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+      body: `Hello ${recipient.label}, you asked to change your Decena order ${order.reference}: ${computed.summary}. You have already paid for this order and packing has begun, so a member of staff needs to approve the change first — we will let you know. If it is approved, the total will go from £${gbpText(order.totalPence)} to £${gbpText(computed.totalPence)} and a revised invoice will be issued.${customerNote ? ` Your note with the request: "${customerNote}"` : ""}`,
       idempotencyKey: `email:order:${order.id}:revision-request:${revisionNumber}`,
       orderReference: order.reference,
       isGuest: recipient.isGuest,
@@ -3922,7 +3919,7 @@
       recipientLabel: recipient.label,
       kind: "delivery_confirmation",
       subject: `Your Decena order ${order.reference} has been delivered`,
-      body: `Hello ${recipient.label}, your Decena order ${order.reference} has been delivered and the delivery confirmed (${args.method === "delivery_code" ? "with your delivery code" : "by your acknowledgement"}). Total £${gbpText(updated.totalPence)} (${updated.paymentStatus === "paid" ? "paid — thank you" : "payment recorded as unpaid — please contact us if that is not right"}). Thank you for shopping with Decena Food Services. (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+      body: `Hello ${recipient.label}, your Decena order ${order.reference} has been delivered and the delivery confirmed (${args.method === "delivery_code" ? "with your delivery code" : "by your acknowledgement"}). Total £${gbpText(updated.totalPence)} (${updated.paymentStatus === "paid" ? "paid — thank you" : "payment recorded as unpaid — please contact us if that is not right"}). Thank you for shopping with Decena Food Services.`,
       idempotencyKey: `email:order:${updated.id}:delivery-confirmed:${now.getTime()}`,
       orderReference: updated.reference,
       isGuest: recipient.isGuest,
@@ -4547,8 +4544,8 @@
   const methodLabel =
     payment.method === "card"
       ? payment.chosenMethod && payment.chosenMethod !== "card"
-        ? `${chosenMethodLabel(payment.chosenMethod)} — Stripe checkout (staging test mode)`
-        : "Card — Stripe checkout (staging test mode)"
+        ? `${chosenMethodLabel(payment.chosenMethod)} — Stripe checkout (test mode)`
+        : "Card — Stripe checkout (test mode)"
       : payment.payOnDeliveryChoice === "card"
         ? "Card on delivery"
         : "Cash on delivery";
@@ -4587,7 +4584,7 @@
   });
   let whatsappNote: string;
   if (order.userId === null) {
-    whatsappNote = `recorded as sent to the guest's mobile ${order.guestPhone} (staging-simulated)`;
+    whatsappNote = `recorded as sent to the guest's mobile ${order.guestPhone} (simulated)`;
   } else {
     const [customer] = await db
       .select()
@@ -4637,7 +4634,7 @@
             .set({
               status: "delivered",
               attempts: 1,
-              providerMessageId: `staging-sim-${inserted.id}-1`,
+              providerMessageId: `sim-${inserted.id}-1`,
               lastError: null,
               sentAt: now,
               deliveredAt: now,
@@ -4656,7 +4653,7 @@
             .update(schema.whatsappConversations)
             .set({ unreadForCustomer: conv.unreadForCustomer + 1 })
             .where(eq(schema.whatsappConversations.id, conv.id));
-          whatsappNote = `sent to ${customer.fullName} on WhatsApp (staging-simulated)`;
+          whatsappNote = `sent to ${customer.fullName} on WhatsApp (simulated)`;
         }
       }
     }
@@ -4683,7 +4680,7 @@
       recipientLabel: recipient.label,
       kind: "payment_receipt",
       subject: `Your Decena receipt ${number} — order ${order.reference}`,
-      body: `Hello ${recipient.label}, thank you — your payment for order ${order.reference} is confirmed. Receipt ${number}: ${itemsSummary}. Total paid £${gbpText(payment.amountPence)} by ${methodLabel}. Reference ${order.reference}.${collectFrom} (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+      body: `Hello ${recipient.label}, thank you — your payment for order ${order.reference} is confirmed. Receipt ${number}: ${itemsSummary}. Total paid £${gbpText(payment.amountPence)} by ${methodLabel}. Reference ${order.reference}.${collectFrom}`,
       idempotencyKey: `email:receipt:payment:${payment.id}`,
       orderReference: order.reference,
       invoiceNumber: invoice.number,
@@ -4704,8 +4701,8 @@
     emailNote =
       notification.status === "delivered"
         ? emailWasReallySent(notification)
-          ? "receipt emailed (Stage 9, real SMTP delivery)"
-          : "receipt emailed (Stage 9, staging-simulated)"
+          ? "receipt emailed (real SMTP delivery)"
+          : "receipt emailed (simulated)"
         : `receipt email failed — recorded in the Email log with the fallback noted (${emailStatus})`;
   } catch {
     emailNote = "receipt email could not be attempted — see the Email log";
@@ -4937,7 +4934,7 @@
         args.actorUserId,
         args.actorLabel,
         "payment_confirmation_rejected",
-        `A payment confirmation for invoice payment #${payment.id} was rejected: the checkout confirmation token did not match (staging test mode). Nothing was charged and the order was not marked paid.`,
+        `A payment confirmation for invoice payment #${payment.id} was rejected: the checkout confirmation token did not match (test mode). Nothing was charged and the order was not marked paid.`,
       );
       throw new Error("This payment confirmation could not be verified, so nothing was charged and the order has not been marked paid. Please start the payment again from the invoice.");
     }
@@ -5039,7 +5036,7 @@
     .set({
       status: "succeeded",
       paidAt: now,
-      webhookEventId: args.stripeEvent?.eventId ?? `evt_staging_${randomHex(6)}`,
+      webhookEventId: args.stripeEvent?.eventId ?? `evt_test_${randomHex(6)}`,
       failureReason: null,
       updatedAt: now,
     })
@@ -5057,7 +5054,7 @@
     args.actorUserId,
     args.actorLabel,
     "payment_succeeded",
-    `Card payment of £${gbpText(payment.amountPence)} for invoice ${invoice.number} (order ${order.reference}) confirmed (${args.stripeEvent ? `Stripe's signed webhook, event ${updated.webhookEventId ?? ""}` : "staging test-mode confirmation"}). The order is now marked Paid.`,
+    `Card payment of £${gbpText(payment.amountPence)} for invoice ${invoice.number} (order ${order.reference}) confirmed (${args.stripeEvent ? `Stripe's signed webhook, event ${updated.webhookEventId ?? ""}` : "test-mode confirmation"}). The order is now marked Paid.`,
   );
   await issueReceipt(ctx, {
     payment: updated,
@@ -7509,7 +7506,7 @@
             recipientLabel: user.fullName,
             kind: "verification_code",
             subject: "Your Decena verification code",
-            body: `Hello ${user.fullName}, your Decena verification code is ${code}. It works for 15 minutes. If you did not ask for this code, you can ignore this email. (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+            body: `Hello ${user.fullName}, your Decena verification code is ${code}. It works for 15 minutes. If you did not ask for this code, you can ignore this email.`,
             idempotencyKey: `email:verify:${user.id}:${await sha256Hex(code)}`,
             actorUserId: user.id,
             actorLabel: user.email,
@@ -7589,7 +7586,7 @@
             recipientLabel: user.fullName,
             kind: "password_reset",
             subject: "Reset your Decena password",
-            body: `Hello ${user.fullName}, your Decena password reset code is ${code}. It works for 15 minutes and allows 5 attempts. If you did not ask to reset your password, you can ignore this email — your password has not been changed. (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+            body: `Hello ${user.fullName}, your Decena password reset code is ${code}. It works for 15 minutes and allows 5 attempts. If you did not ask to reset your password, you can ignore this email — your password has not been changed.`,
             idempotencyKey: `email:reset:${user.id}:${await sha256Hex(code)}`,
             actorUserId: user.id,
             actorLabel: email,
@@ -8367,7 +8364,7 @@
 
   seedWhatsapp: defineAction({
     description:
-      "Stage 4: makes sure the single WhatsApp connection-settings row exists on the staging copy (business number +44 7506 422783, staging-simulated status); never overwrites settings staff have saved.",
+      "Stage 4: makes sure the single WhatsApp connection-settings row exists on the staging copy (business number +44 7506 422783, simulated status); never overwrites settings staff have saved.",
     request: z.object({}),
     response: z.object({ ok: z.literal(true) }),
     async handler(ctx): Promise<{ ok: true }> {
@@ -8603,7 +8600,7 @@
         staff.id,
         staff.email,
         "whatsapp_message_sent",
-        `Staging-simulated message to ${customer.fullName} (one-to-one).`,
+        `Simulated message to ${customer.fullName} (one-to-one).`,
       );
       ctx.invalidateQueries();
       return { ok: true };
@@ -8686,7 +8683,7 @@
         user.id,
         user.email,
         "whatsapp_message_received",
-        "Customer message in the staff WhatsApp inbox (staging).",
+        "Customer message in the staff WhatsApp inbox.",
       );
       ctx.invalidateQueries();
       return { ok: true };
@@ -8771,7 +8768,7 @@
           .set({
             status: "delivered",
             attempts: 1,
-            providerMessageId: `staging-sim-${inserted.id}-1`,
+            providerMessageId: `sim-${inserted.id}-1`,
             lastError: null,
             sentAt: now,
             deliveredAt: now,
@@ -8796,7 +8793,7 @@
           staff.id,
           staff.email,
           "whatsapp_notification_sent",
-          `${args.templateKey} for order ${args.orderReference} to ${customer.fullName} — staging-simulated, delivered.`,
+          `${args.templateKey} for order ${args.orderReference} to ${customer.fullName} — simulated, delivered.`,
         );
         ctx.invalidateQueries();
         return {
@@ -8907,7 +8904,7 @@
         .set({
           status: "delivered",
           attempts,
-          providerMessageId: `staging-sim-${row.id}-${attempts}`,
+          providerMessageId: `sim-${row.id}-${attempts}`,
           lastError: null,
           sentAt: now,
           deliveredAt: now,
@@ -8941,7 +8938,7 @@
         staff.id,
         staff.email,
         "whatsapp_notification_retried",
-        `${row.templateKey} for order ${row.orderReference} to ${customer.fullName} delivered on attempt ${attempts} (staging-simulated).`,
+        `${row.templateKey} for order ${row.orderReference} to ${customer.fullName} delivered on attempt ${attempts} (simulated).`,
       );
       ctx.invalidateQueries();
       return { notification: await toWhatsappNotification(ctx, updated ?? row) };
@@ -9063,7 +9060,7 @@
         .set({
           status: "delivered",
           attempts,
-          providerMessageId: `staging-sim-biz-${row.id}-${attempts}`,
+          providerMessageId: `sim-biz-${row.id}-${attempts}`,
           lastError: null,
           sentAt: now,
           deliveredAt: now,
@@ -9076,7 +9073,7 @@
         staff.id,
         staff.email,
         "whatsapp_business_alert_sent",
-        `Order alert for ${row.orderReference} to the business WhatsApp number delivered on attempt ${attempts} (staging-simulated).`,
+        `Order alert for ${row.orderReference} to the business WhatsApp number delivered on attempt ${attempts} (simulated).`,
       );
       ctx.invalidateQueries();
       return { alert: toBusinessAlert(updated ?? row) };
@@ -9546,7 +9543,7 @@
           recipientLabel: recipient.label,
           kind: "order_change",
           subject: `Your Decena order ${updated.reference} has changed`,
-          body: `Hello ${recipient.label}, your Decena order ${updated.reference} has been updated: ${changes.join("; ")}. The order is now: ${statusLabel}, total £${gbpText(updated.totalPence)}.${updated.deliveryTown ? ` Delivery to ${updated.deliveryTown}.` : ""} You can see the latest details in your account. (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+          body: `Hello ${recipient.label}, your Decena order ${updated.reference} has been updated: ${changes.join("; ")}. The order is now: ${statusLabel}, total £${gbpText(updated.totalPence)}.${updated.deliveryTown ? ` Delivery to ${updated.deliveryTown}.` : ""} You can see the latest details in your account.`,
           idempotencyKey: `email:order:${updated.id}:change:${stamp}`,
           orderReference: updated.reference,
           isGuest: recipient.isGuest,
@@ -9561,7 +9558,7 @@
             recipientLabel: recipient.label,
             kind: "delivery_notice",
             subject: `Delivery time for your Decena order ${updated.reference}`,
-            body: `Hello ${recipient.label}, here is the delivery date/time for your Decena order ${updated.reference}: ${updated.deliveryNote.trim()}${updated.deliveryTown ? ` (delivering to ${updated.deliveryTown})` : ""}. We will let you know when your order is on its way. (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+            body: `Hello ${recipient.label}, here is the delivery date/time for your Decena order ${updated.reference}: ${updated.deliveryNote.trim()}${updated.deliveryTown ? ` (delivering to ${updated.deliveryTown})` : ""}. We will let you know when your order is on its way.`,
             idempotencyKey: `email:order:${updated.id}:delivery-notice:${stamp}`,
             orderReference: updated.reference,
             isGuest: recipient.isGuest,
@@ -9576,7 +9573,7 @@
             recipientLabel: recipient.label,
             kind: "dispatch",
             subject: `Your Decena order ${updated.reference} is out for delivery`,
-            body: `Hello ${recipient.label}, good news — your Decena order ${updated.reference} is out for delivery${updated.deliveryTown ? ` to ${updated.deliveryTown}` : ""}.${updated.deliveryNote.trim() ? ` Delivery note: ${updated.deliveryNote.trim()}.` : ""} Total £${gbpText(updated.totalPence)} (${updated.paymentStatus === "paid" ? "paid" : "to pay on delivery"}). (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+            body: `Hello ${recipient.label}, good news — your Decena order ${updated.reference} is out for delivery${updated.deliveryTown ? ` to ${updated.deliveryTown}` : ""}.${updated.deliveryNote.trim() ? ` Delivery note: ${updated.deliveryNote.trim()}.` : ""} Total £${gbpText(updated.totalPence)} (${updated.paymentStatus === "paid" ? "paid" : "to pay on delivery"}).`,
             idempotencyKey: `email:order:${updated.id}:dispatch:${stamp}`,
             orderReference: updated.reference,
             isGuest: recipient.isGuest,
@@ -9591,7 +9588,7 @@
             recipientLabel: recipient.label,
             kind: "delivery_confirmation",
             subject: `Your Decena order ${updated.reference} has been delivered`,
-            body: `Hello ${recipient.label}, your Decena order ${updated.reference} has been delivered. Total £${gbpText(updated.totalPence)} (${updated.paymentStatus === "paid" ? "paid — thank you" : "payment recorded as unpaid — please contact us if that is not right"}). Thank you for shopping with Decena Food Services. (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+            body: `Hello ${recipient.label}, your Decena order ${updated.reference} has been delivered. Total £${gbpText(updated.totalPence)} (${updated.paymentStatus === "paid" ? "paid — thank you" : "payment recorded as unpaid — please contact us if that is not right"}). Thank you for shopping with Decena Food Services.`,
             idempotencyKey: `email:order:${updated.id}:delivered:${stamp}`,
             orderReference: updated.reference,
             isGuest: recipient.isGuest,
@@ -10665,7 +10662,7 @@
             recipientLabel: recipient.label,
             kind: "invoice_approved",
             subject: `Your Decena invoice ${row.number} is approved — pay securely online`,
-            body: `Hello ${recipient.label}, your invoice ${row.number} for order ${row.orderReference} has been approved. Total to pay: £${gbpText(row.totalPence)}. Pay securely here: ${row.paymentLink} — the checkout takes cards, Apple Pay, Google Pay and, where Stripe enables them for our account, Klarna, Clearpay and PayPal — or choose pay on delivery. The invoice is also in your account under My orders, invoices & receipts. (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent, and checkout runs in Stripe test mode.)`,
+            body: `Hello ${recipient.label}, your invoice ${row.number} for order ${row.orderReference} has been approved. Total to pay: £${gbpText(row.totalPence)}. Pay securely here: ${row.paymentLink} — the checkout takes cards, Apple Pay, Google Pay and, where Stripe enables them for our account, Klarna, Clearpay and PayPal — or choose pay on delivery. The invoice is also in your account under My orders, invoices & receipts.`,
             idempotencyKey: `email:invoice:${row.id}:approved`,
             orderReference: row.orderReference,
             invoiceNumber: row.number,
@@ -10738,7 +10735,7 @@
       ]
         .filter(Boolean)
         .join(". ");
-      const body = `Your invoice ${row.number} for order ${row.orderReference} is £${gbpText(row.totalPence)}. ${breakdown}. Total £${gbpText(row.totalPence)}. Please pay by card using your secure payment link: ${row.paymentLink} — the checkout takes cards, Apple Pay, Google Pay and, where Stripe enables them for our account, Klarna, Clearpay and PayPal — or select pay on delivery. (Staging: this send is simulated and checkout runs in Stripe test mode — no real money moves.)`;
+      const body = `Your invoice ${row.number} for order ${row.orderReference} is £${gbpText(row.totalPence)}. ${breakdown}. Total £${gbpText(row.totalPence)}. Please pay by card using your secure payment link: ${row.paymentLink} — the checkout takes cards, Apple Pay, Google Pay and, where Stripe enables them for our account, Klarna, Clearpay and PayPal — or select pay on delivery.`;
       const now = new Date();
       if (row.userId === null) {
         // Guest order: no account or WhatsApp consent exists, so the send
@@ -10762,7 +10759,7 @@
               recipientLabel: recipient.label,
               kind: "invoice_sent",
               subject: `Your Decena invoice ${row.number} — pay securely online`,
-              body: `Hello ${recipient.label}, here is your invoice ${row.number} for order ${row.orderReference}. ${body} (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+              body: `Hello ${recipient.label}, here is your invoice ${row.number} for order ${row.orderReference}. ${body}`,
               idempotencyKey: `email:invoice:${row.id}:sent`,
               orderReference: row.orderReference,
               invoiceNumber: row.number,
@@ -10793,7 +10790,7 @@
           staff.id,
           staff.email,
           "invoice_sent",
-          `Invoice ${row.number} for guest order ${row.orderReference} recorded as sent to the guest's mobile ${order?.guestPhone ?? ""} (staging-simulated). Email (Stage 9): no email address on a guest order — recorded as failed in the Email log with the fallback noted.`,
+          `Invoice ${row.number} for guest order ${row.orderReference} recorded as sent to the guest's mobile ${order?.guestPhone ?? ""} (simulated). Email: no email address on a guest order — recorded as failed in the Email log with the fallback noted.`,
         );
         ctx.invalidateQueries();
         return { invoice: await toInvoice(ctx, updated ?? row) };
@@ -10846,7 +10843,7 @@
           .set({
             status: "delivered",
             attempts: 1,
-            providerMessageId: `staging-sim-${inserted.id}-1`,
+            providerMessageId: `sim-${inserted.id}-1`,
             lastError: null,
             sentAt: now,
             deliveredAt: now,
@@ -10879,7 +10876,7 @@
           recipientLabel: customer.fullName,
           kind: "invoice_sent",
           subject: `Your Decena invoice ${row.number} — pay securely online`,
-          body: `Hello ${customer.fullName}, ${body} (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+          body: `Hello ${customer.fullName}, ${body}`,
           idempotencyKey: `email:invoice:${row.id}:sent`,
           orderReference: row.orderReference,
           invoiceNumber: row.number,
@@ -10908,7 +10905,7 @@
         staff.id,
         staff.email,
         "invoice_sent",
-        `Invoice ${row.number} for order ${row.orderReference} sent to ${customer.fullName} through WhatsApp (staging-simulated) with its staging payment link, and by email (Stage 9, staging-simulated): ${customerEmailStatus}.`,
+        `Invoice ${row.number} for order ${row.orderReference} sent to ${customer.fullName} through WhatsApp (simulated) with its payment link, and by email (simulated): ${customerEmailStatus}.`,
       );
       ctx.invalidateQueries();
       return { invoice: await toInvoice(ctx, updated ?? row) };
@@ -11170,7 +11167,7 @@
         user.id,
         user.email,
         "payment_checkout_cancelled",
-        `Card checkout for order ${payment.orderId} was cancelled by the customer before paying (staging test mode). Nothing was charged.`,
+        `Card checkout for order ${payment.orderId} was cancelled by the customer before paying (test mode). Nothing was charged.`,
       );
       ctx.invalidateQueries();
       return { payment: await toPayment(ctx, updated) };
@@ -11298,7 +11295,7 @@
         null,
         "Guest (invoice payment link)",
         "payment_checkout_cancelled",
-        `Guest card checkout for order ${invoice.orderReference} was cancelled before paying (staging test mode). Nothing was charged.`,
+        `Guest card checkout for order ${invoice.orderReference} was cancelled before paying (test mode). Nothing was charged.`,
       );
       ctx.invalidateQueries();
       return { payment: await toPayment(ctx, updated) };
@@ -13508,7 +13505,7 @@
 
   seedEmail: defineAction({
     description:
-      "Stage 9: makes sure the single email-settings row exists (email hosting not connected — staging-simulated status, Business phone number set to the owners' number 01255 750075) and seeds the six business email addresses (info@, seller@, sales@, orders@, accounts@, support@decenafood.co.uk) if none exist yet; never overwrites settings or addresses staff have saved.",
+      "Stage 9: makes sure the single email-settings row exists (email hosting not connected — simulated status, Business phone number set to the owners' number 01255 750075) and seeds the six business email addresses (info@, seller@, sales@, orders@, accounts@, support@decenafood.co.uk) if none exist yet; never overwrites settings or addresses staff have saved.",
     request: z.object({}),
     response: z.object({ ok: z.literal(true) }),
     async handler(ctx): Promise<{ ok: true }> {
@@ -13592,7 +13589,7 @@
           recipientLabel: args.name,
           kind: "contact_acknowledgement",
           subject: `Thank you for contacting Decena — we received your message`,
-          body: `Hello ${args.name}, thank you for writing to Decena Food Services at ${args.departmentAddress}. We have received your message (“${args.subject}”) and a member of the team will reply to this email address. For anything urgent, message us on WhatsApp on 07506 422783. (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+          body: `Hello ${args.name}, thank you for writing to Decena Food Services at ${args.departmentAddress}. We have received your message (“${args.subject}”) and a member of the team will reply to this email address. For anything urgent, message us on WhatsApp on 07506 422783.`,
           idempotencyKey: `email:contact:${inserted.id}:ack`,
           fromAddress: args.departmentAddress,
           actorUserId: null,
@@ -13807,7 +13804,7 @@
           attempts,
           providerMessageId: attempt.real
             ? (attempt.messageId ?? `smtp-email-${row.id}-${attempts}`)
-            : `staging-sim-email-${row.id}-${attempts}`,
+            : `sim-email-${row.id}-${attempts}`,
           lastError: null,
           sentAt: now,
           deliveredAt: now,
@@ -13822,7 +13819,7 @@
         "email_notification_retried",
         attempt.real
           ? `${EMAIL_KIND_LABELS[row.kind]} email to ${row.recipientEmail} delivered on attempt ${attempts} (real delivery through the shop's SMTP mail server).`
-          : `${EMAIL_KIND_LABELS[row.kind]} email to ${row.recipientEmail} delivered on attempt ${attempts} (staging-simulated).`,
+          : `${EMAIL_KIND_LABELS[row.kind]} email to ${row.recipientEmail} delivered on attempt ${attempts} (simulated).`,
       );
       ctx.invalidateQueries();
       return { notification: toEmailNotification(updated ?? row) };
@@ -13866,7 +13863,7 @@
         recipientLabel: customer.fullName,
         kind: args.kind,
         subject: `${EMAIL_KIND_LABELS[args.kind]} — order ${args.orderReference} — Decena Food Services`,
-        body: `${args.body} (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+        body: `${args.body}`,
         idempotencyKey: args.idempotencyKey,
         orderReference: args.orderReference,
         simulateFailure: args.simulateFailure,
@@ -13958,7 +13955,7 @@
         recipientLabel: row.name,
         kind: "contact_reply",
         subject: `Re: ${row.subject} — Decena Food Services`,
-        body: `${args.body} (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+        body: `${args.body}`,
         idempotencyKey: `email:contact:${row.id}:reply:${Date.now()}`,
         fromAddress: row.departmentAddress,
         actorUserId: staff.id,
@@ -13974,7 +13971,7 @@
         staff.id,
         staff.email,
         "contact_reply_sent",
-        `Reply emailed to ${row.name} (${row.email}) about “${row.subject}” — ${notification.status} (staging-simulated).`,
+        `Reply emailed to ${row.name} (${row.email}) about “${row.subject}” — ${notification.status} (simulated).`,
       );
       ctx.invalidateQueries();
       return {
@@ -14505,7 +14502,7 @@
             recipientLabel: recipient.label,
             kind: "order_change",
             subject: `About the change you asked for on Decena order ${order.reference}`,
-            body: `Hello ${recipient.label}, you asked to change your Decena order ${order.reference}: ${revision.summary}. Staff have looked at it and cannot make that change now (the order had already been paid and packing had begun), so your order stays as it is, at £${gbpText(order.totalPence)}. Please contact the shop if you need anything else. (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+            body: `Hello ${recipient.label}, you asked to change your Decena order ${order.reference}: ${revision.summary}. Staff have looked at it and cannot make that change now (the order had already been paid and packing had begun), so your order stays as it is, at £${gbpText(order.totalPence)}. Please contact the shop if you need anything else.`,
             idempotencyKey: `email:order:${order.id}:revision-refused:${revision.revisionNumber}`,
             orderReference: order.reference,
             isGuest: recipient.isGuest,
--- a/client/index.html
+++ b/client/index.html
@@ -7,7 +7,7 @@
     <!-- Empty inline icon: stops the browser fetching /favicon.ico, which
          lives outside the space's routes and fails auth. -->
     <link rel="icon" href="data:," />
-    <title>Decena Shop (Staging)</title>
+    <title>Decena Shop</title>
     <script src="./src/main.tsx" type="module"></script>
   </head>
   <body>
PATCHEOF
echo "== PATCH (dry run) =="
patch -p1 --fuzz=0 --batch --dry-run < /tmp/stagefix3.patch || { echo "STAGEFIX3-STOP: patch dry run failed — server files differ from the expected baseline; backups kept, nothing changed"; exit 1; }
echo "== PATCH (apply) =="
patch -p1 --fuzz=0 --batch < /tmp/stagefix3.patch || { echo "STAGEFIX3-STOP: patch failed mid-apply — restore from the .bak-stagefix3 backups"; exit 1; }
echo "removed-string counts (expect 0):"
grep -c "staging simulation" client/src/App.tsx || true
grep -c "Staging: this email is simulated" server/src/actions.ts || true
grep -c "staging-simulated" server/src/actions.ts || true
grep -c "staging-pay" client/src/App.tsx server/src/actions.ts || true
grep -c "Decena Shop (Staging)" client/index.html || true
echo "new-string counts:"
grep -c "Email preview" client/src/App.tsx
grep -c "<title>Decena Shop</title>" client/index.html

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
echo "STAGEFIX3-DONE"
