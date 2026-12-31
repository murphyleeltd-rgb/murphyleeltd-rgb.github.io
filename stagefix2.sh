#!/bin/bash
# stagefix2.sh — Decena shop STAGE-WORD REMOVAL, PART 2 (owner's
# direction, 2026-12-31: the stage words are not only on the shop
# front — they are on the account pages, the Staff pages and the
# Admin pages too, and ALL of them come off, everywhere they are
# visible in the shop).
#
# RUN ORDER: run numberfix.sh FIRST, then this script (stagefix.sh
# can run before or after either — its text regions do not overlap).
# This patch is generated against the post-numberfix source; the
# pre-checks below refuse to run on a pre-numberfix file.
#
# WHAT CHANGES — text only, in client/src/App.tsx:
#   * The amber app-shell banner "STAGING — Stage 10 test copy..."
#     is removed entirely — it rendered at the top of EVERY page.
#   * Every visible "(Stage N)" label comes off: audit-log labels
#     (keeping "(Admin only)"), Staff/Admin section headings, quick
#     links, stats labels, the staff "What is in place" guide titles
#     and the privacy-policy heading.
#   * Visible "staging / test copy / test mode" claims are removed
#     or reworded so the text stays truthful: the privacy notice,
#     the Contact page, the staff guide bodies, Admin payment
#     settings, report print footers ("from the shop").
#   * Channel wording follows the truth on the live shop: EMAIL is
#     live (sent for real since 2026-12-30), so email "(staging
#     simulation)" labels are dropped; WHATSAPP is still simulated
#     (not connected yet), so its labels become "(simulation)".
#
# WHAT DOES NOT CHANGE: no behaviour, no data, no prices, no
# settings. Code comments keep their stage notes. localStorage key
# names (decena-staging-*), enum values ("staging_simulated",
# "staging_test"), provider-message-id prefixes ("staging-...") and
# input placeholders are untouched — code, not wording. The two
# simulated-email PREVIEW headings (password reset + verification)
# are also untouched: they only render when the server itself
# returns a preview code because a send was simulated, so they
# cannot appear on the live shop's real email path. Nothing in
# server/ is touched (server-side stored templates are a separate
# later decision — see STAGEFIX2-CHANGE-NOTES.md).
#
# Applies a unified patch (generated from the exact post-numberfix
# baseline, MD5 bb3d71eac494250f7b2ec1fc05c4d5cf) with
# patch --fuzz=0 after a dry run; backs up the file it touches first
# (including the database, if present); rebuilds/restarts;
# self-tests. Stops safe (STAGEFIX2-STOP) if anything does not
# match. Prints no secrets. Ends STAGEFIX2-DONE.
set -u
cd /root/decena-shop/shop-app || { echo "STAGEFIX2-STOP: no shop dir"; exit 1; }

echo "== PRE-CHECKS =="
command -v patch >/dev/null || { echo "STAGEFIX2-STOP: patch command not found"; exit 1; }
grep -q "Number 1 — Admin — management, reports" client/src/App.tsx || { echo "STAGEFIX2-STOP: numbered Admin heading missing — run numberfix.sh first; nothing changed"; exit 1; }
grep -q "Invoice created (Stage 6)" client/src/App.tsx || { echo "STAGEFIX2-STOP: audit label baseline missing in client App.tsx — baseline mismatch, nothing changed"; exit 1; }
grep -q "STAGING — Stage 10 test copy" client/src/App.tsx || { echo "STAGEFIX2-STOP: staging banner missing in client App.tsx — baseline mismatch, nothing changed"; exit 1; }
if grep -q "What is in place in the shop" client/src/App.tsx; then echo "STAGEFIX2-STOP: stagefix2 text already present — not applying twice"; exit 1; fi

echo "== BACKUPS =="
cp client/src/App.tsx client/src/App.tsx.bak-stagefix2 && echo "backed up client/src/App.tsx"
[ -f data/shop.db ] && cp data/shop.db data/shop.db.bak-stagefix2 && echo "backed up data/shop.db"

cat > /tmp/stagefix2.patch <<'PATCHEOF'
--- a/client/src/App.tsx	2026-12-31	00:51:51.688312299 +0000
+++ b/client/src/App.tsx	2026-12-31	00:52:41.089587500 +0000
@@ -3714,9 +3714,7 @@
           className="mt-6 space-y-4"
         >
           <p className="text-[var(--dim)]">
-            Enter the email address on your account. We will email you a 6-digit reset code —
-            on this staging copy the email is simulated (email hosting is not connected yet),
-            so the simulated email is previewed here and recorded in the staff Email log.
+            Enter the email address on your account. We will email you a 6-digit reset code.
           </p>
           <div>
             <label className={labelClass} htmlFor="reset-email">Email address</label>
@@ -4040,7 +4038,7 @@
               ) : (
                 <>
                   <p className="text-sm">
-                    On this staging copy your code is shown here, standing in for the WhatsApp
+                    Your code is shown here, standing in for the WhatsApp
                     message that will carry it once that is connected. It works for 15 minutes.
                   </p>
                   <p className="text-center">
@@ -5777,7 +5775,7 @@
             Owner setup — one time only
           </h2>
           <p className="mt-1 text-sm">
-            No staff or Admin account exists on this staging copy yet. Registering only ever
+            No staff or Admin account exists yet. Registering only ever
             creates a customer account — staff and Admin access is separate. If you are the
             Decena owner, claim Admin access for this account now: Admin is the management
             tier (owners / CEO only) that opens the sales reports and the Admin page. Once any
@@ -6469,11 +6467,6 @@
                 <EmailAddressList addresses={directory.data.addresses} />
               </div>
             </div>
-            <p className="text-[var(--dim)]">
-              Email hosting is not connected yet: on this staging copy, email sending is
-              simulated and clearly labelled, and no real email leaves this test copy until
-              the owners connect the business email hosting.
-            </p>
           </div>
         )}
       </section>
@@ -6489,8 +6482,7 @@
           <div className="mt-3 space-y-3">
             <p role="status" className="rounded-[var(--radius)] bg-[var(--surface-alt)] p-4 font-medium">
               Thank you — your message is with the Decena team. We have recorded an
-              acknowledgement email to {email} (on this staging copy the email is simulated —
-              email hosting is not connected yet). For anything urgent, message us on WhatsApp
+              acknowledgement email to {email}. For anything urgent, message us on WhatsApp
               on 07506 422783.
             </p>
             <button
@@ -6568,8 +6560,7 @@
     <div>
       <h1 className="font-display text-3xl font-extrabold">Privacy notice</h1>
       <p className="mt-2 text-[var(--dim)]">
-        How Decena Food Services looks after your personal information on this staging website.
-        This staging copy is for testing only — the live shop at decenafood.co.uk is separate.
+        How Decena Food Services looks after your personal information on this website.
       </p>
 
       <PrivacySection title="Who we are">
@@ -6619,7 +6610,7 @@
             in.
           </li>
           <li>
-            <strong>Order changes, packing and delivery (Stage 10)</strong> — if you change
+            <strong>Order changes, packing and delivery</strong> — if you change
             an order, we record each change (what changed, anything you typed in the note box
             with it, the old and new totals, and whether staff approved it) as part of that
             order&apos;s history, so both you and staff can see exactly what was agreed. While your order is packed, staff tick its items off
@@ -6664,8 +6655,7 @@
             against your order — the amount (always the total on your approved invoice), the
             method, its status and your receipt — so we can show that you have paid and issue
             your receipt. If you choose pay on delivery, we record that choice and, when you
-            pay at the door, staff record that the payment was made. On this staging copy,
-            payments run in Stripe test mode and no real money moves.
+            pay at the door, staff record that the payment was made.
           </li>
           <li>
             <strong>Contact messages</strong> — if you write to us on the Contact Us page, we
@@ -6690,8 +6680,7 @@
             dispatch and delivery confirmations. Every email the shop sends is recorded with
             its delivery status (delivered or failed, and how many attempts were made) so staff
             can retry a failed one without ever sending you a duplicate, and the fallback for a
-            failed email is noted for staff. On this staging copy, email sending is simulated —
-            email hosting is not connected yet, so no real email is sent.
+            failed email is noted for staff.
           </li>
           <li>
             <strong>WhatsApp consent</strong> — only if you tick the separate WhatsApp box do we
@@ -6704,8 +6693,8 @@
             which only you and Decena staff can see; customers are never added to a WhatsApp
             group. Order notifications sent to you are stored with their delivery status
             (delivered or failed, and how many attempts were made) so staff can retry a failed
-            one without ever sending you a duplicate. On this staging copy, WhatsApp sending is
-            simulated — no real WhatsApp message is sent.
+            one without ever sending you a duplicate. WhatsApp sending is
+            simulated for now — no real WhatsApp message is sent.
           </li>
         </ul>
       </PrivacySection>
@@ -6784,11 +6773,11 @@
   product_visibility_changed: "Product shown or hidden",
   product_deleted: "Product permanently deleted",
   whatsapp_settings_updated: "WhatsApp settings saved",
-  whatsapp_message_sent: "WhatsApp message sent (staging)",
-  whatsapp_message_received: "WhatsApp message received (staging)",
-  whatsapp_notification_sent: "WhatsApp notification delivered (staging)",
+  whatsapp_message_sent: "WhatsApp message sent",
+  whatsapp_message_received: "WhatsApp message received",
+  whatsapp_notification_sent: "WhatsApp notification delivered",
   whatsapp_notification_failed: "WhatsApp notification failed",
-  whatsapp_notification_retried: "WhatsApp notification retried (staging)",
+  whatsapp_notification_retried: "WhatsApp notification retried",
   staff_viewed_dashboard: "Staff viewed the dashboard",
   staff_viewed_orders: "Staff viewed orders",
   staff_quick_search: "Staff quick search",
@@ -6797,24 +6786,24 @@
   order_updated: "Order updated",
   guest_order_created: "Guest order placed (no account)",
   guest_order_linked: "Guest order linked to an account",
-  invoice_created: "Invoice created (Stage 6)",
+  invoice_created: "Invoice created",
   invoice_create_error: "Automatic invoice could not be created",
-  invoice_approved: "Invoice approved (Stage 6)",
+  invoice_approved: "Invoice approved",
   invoice_auto_approved_pay_now: "Invoice auto-approved at checkout — customer chose Pay now (Way 1)",
   regular_customer_changed: "Regular customer mark changed (staff/Admin only)",
-  invoice_sent: "Invoice sent to customer (Stage 6, staging)",
+  invoice_sent: "Invoice sent to customer",
   invoice_version_needed: "Order changed — new invoice version needed",
-  payment_settings_updated: "Stripe payment settings updated (Stage 7)",
-  payment_checkout_started: "Card checkout started (Stage 7, staging test mode)",
-  payment_checkout_cancelled: "Card checkout cancelled (Stage 7)",
-  payment_succeeded: "Card payment confirmed — order paid (Stage 7)",
-  payment_failed: "Card payment not taken (Stage 7)",
-  payment_confirmation_rejected: "Payment confirmation rejected (Stage 7)",
-  pay_on_delivery_chosen: "Pay on delivery chosen (Stage 7)",
-  delivery_payment_recorded: "Delivery payment recorded (Stage 7)",
-  receipt_issued: "Receipt issued (Stage 7)",
-  report_viewed: "Sales report viewed (Stage 8, Admin only)",
-  report_exported: "Sales report exported as CSV (Stage 8, Admin only)",
+  payment_settings_updated: "Stripe payment settings updated",
+  payment_checkout_started: "Card checkout started",
+  payment_checkout_cancelled: "Card checkout cancelled",
+  payment_succeeded: "Card payment confirmed — order paid",
+  payment_failed: "Card payment not taken",
+  payment_confirmation_rejected: "Payment confirmation rejected",
+  pay_on_delivery_chosen: "Pay on delivery chosen",
+  delivery_payment_recorded: "Delivery payment recorded",
+  receipt_issued: "Receipt issued",
+  report_viewed: "Sales report viewed (Admin only)",
+  report_exported: "Sales report exported as CSV (Admin only)",
   traffic_viewed: "Website traffic viewed (Admin only)",
   traffic_exported: "Website traffic exported as CSV (Admin only)",
   catalogue_review_viewed: "Prices & catalogue viewed (Admin only)",
@@ -6837,48 +6826,48 @@
   tax_year_pack_exported: "Ready for HMRC pack exported as CSV (Admin only)",
   company_tax_references_viewed: "Company & tax references opened (Admin only)",
   company_tax_references_updated: "Company & tax references saved (Admin only)",
-  refund_recorded: "Refund recorded (Stage 8, Admin only)",
-  admin_viewed_documents: "Admin viewed all documents (Stage 8)",
-  admin_viewed_accounts: "Admin viewed accounts (Stage 8)",
-  admin_user_search: "Admin searched accounts (Stage 8)",
-  staff_record_viewed: "Staff record opened (Stage 8, Admin only)",
-  staff_record_updated: "Staff record phone numbers updated (Stage 8, Admin only)",
-  staff_document_added: "Staff document added (Stage 8, Admin only)",
-  staff_document_viewed: "Staff document viewed (Stage 8, Admin only)",
-  staff_document_removed: "Staff document removed (Stage 8, Admin only)",
-  email_settings_updated: "Email settings saved (Stage 9)",
-  email_address_updated: "Business email address updated (Stage 9)",
-  email_notification_sent: "Email delivered (Stage 9, staging)",
-  email_notification_failed: "Email FAILED (Stage 9)",
-  email_notification_retried: "Email retried (Stage 9, staging)",
-  contact_message_received: "Contact Us message received (Stage 9)",
-  contact_message_updated: "Contact message updated (Stage 9)",
-  contact_reply_sent: "Reply sent to a contact message (Stage 9, staging)",
+  refund_recorded: "Refund recorded (Admin only)",
+  admin_viewed_documents: "Admin viewed all documents",
+  admin_viewed_accounts: "Admin viewed accounts",
+  admin_user_search: "Admin searched accounts",
+  staff_record_viewed: "Staff record opened (Admin only)",
+  staff_record_updated: "Staff record phone numbers updated (Admin only)",
+  staff_document_added: "Staff document added (Admin only)",
+  staff_document_viewed: "Staff document viewed (Admin only)",
+  staff_document_removed: "Staff document removed (Admin only)",
+  email_settings_updated: "Email settings saved",
+  email_address_updated: "Business email address updated",
+  email_notification_sent: "Email delivered",
+  email_notification_failed: "Email FAILED",
+  email_notification_retried: "Email retried",
+  contact_message_received: "Contact Us message received",
+  contact_message_updated: "Contact message updated",
+  contact_reply_sent: "Reply sent to a contact message",
   report_received: "Report sent to management (Admin only)",
   complaint_received: "Complaint sent to management (Admin only)",
   reports_complaints_viewed: "Reports & complaints opened by management (Admin only)",
   report_complaint_updated: "Report/complaint marked by management (Admin only)",
   report_attachment_viewed: "Report/complaint attachment viewed by management (Admin only)",
-  order_changed: "Order changed by customer/guest (Stage 10)",
-  order_change_requested: "Order change requested — needs staff approval (Stage 10)",
-  order_change_superseded: "Order change request replaced by a newer change (Stage 10)",
-  order_note_added: "Customer added a note to an order (Stage 10)",
-  order_change_approved: "Order change approved by staff (Stage 10)",
-  order_change_refused: "Order change refused by staff (Stage 10)",
-  staff_viewed_order_revisions: "Staff viewed order revisions (Stage 10)",
-  payment_link_invalidated: "Earlier payment link invalidated by an order change (Stage 10)",
-  packing_list_viewed: "Packing checklist viewed (Stage 10)",
-  packing_item_updated: "Packing checklist item ticked (Stage 10)",
-  staff_viewed_delivery_groups: "Delivery management viewed (Stage 10)",
-  delivery_confirmed: "Delivery confirmed (Stage 10)",
-  delivery_code_rejected: "Delivery code did not match — delivery NOT confirmed (Stage 10)",
-  delivery_code_generated: "Delivery code generated for an order (Stage 10)",
-  stage10_test_order_created: "Stage 10 test order created with the 'try it' button",
-  stage10_test_order_removed: "Stage 10 test order removed by staff",
+  order_changed: "Order changed by customer/guest",
+  order_change_requested: "Order change requested — needs staff approval",
+  order_change_superseded: "Order change request replaced by a newer change",
+  order_note_added: "Customer added a note to an order",
+  order_change_approved: "Order change approved by staff",
+  order_change_refused: "Order change refused by staff",
+  staff_viewed_order_revisions: "Staff viewed order revisions",
+  payment_link_invalidated: "Earlier payment link invalidated by an order change",
+  packing_list_viewed: "Packing checklist viewed",
+  packing_item_updated: "Packing checklist item ticked",
+  staff_viewed_delivery_groups: "Delivery management viewed",
+  delivery_confirmed: "Delivery confirmed",
+  delivery_code_rejected: "Delivery code did not match — delivery NOT confirmed",
+  delivery_code_generated: "Delivery code generated for an order",
+  stage10_test_order_created: "Test order created with the 'try it' button",
+  stage10_test_order_removed: "Test order removed by staff",
   stage10_customer_test_order_created:
-    "Stage 10 customer-side test order created on the staff member's own account",
+    "Customer-side test order created on the staff member's own account",
   stage10_customer_test_order_removed:
-    "Stage 10 customer-side test order removed by staff",
+    "Customer-side test order removed by staff",
 };
 
 type CategorySlug =
@@ -7213,7 +7202,7 @@
     <section id="staff-products" aria-labelledby="staff-products-heading" className="mt-8 scroll-mt-36">
       <div className="flex flex-wrap items-center justify-between gap-3">
         <h2 id="staff-products-heading" className="font-display text-xl font-bold">
-          Number 5 — Products &amp; stock (Stage 3)
+          Number 5 — Products &amp; stock
         </h2>
         <button type="button" className={primaryBtn} onClick={() => startAdd()}>
           Add a product
@@ -7227,8 +7216,8 @@
         can put it back — or add a replacement — any time. If something is finished for good —
         like a Christmas combo once Christmas is over — use Delete on it instead: it is removed
         from the shop completely and permanently, and you can then add a different product in
-        its place. Stock counts are yours to keep right — the starting counts were set when
-        Stage 3 was built.
+        its place. Stock counts are yours to keep right — the starting counts were set when the
+        shop was built.
       </p>
       {msg && (
         <p role="status" className="mt-3 text-sm font-medium text-[var(--accent)]">
@@ -7842,7 +7831,7 @@
           ? "That notification was already sent with this reference key, so nothing was sent again — no duplicate."
           : result.notification.status === "failed"
             ? `Notification recorded as FAILED: ${result.notification.lastError ?? ""} Use Retry in the log below.`
-            : `Notification delivered (staging simulation) to ${result.notification.customerName}.`,
+            : `Notification delivered (simulation) to ${result.notification.customerName}.`,
       );
       setNotifKey(newIdempotencyKey());
       invalidateWa();
@@ -7859,7 +7848,7 @@
       setNotifMsg(
         result.notification.status === "failed"
           ? `Retry attempted but it failed again: ${result.notification.lastError ?? ""}`
-          : `Notification for order ${result.notification.orderReference} delivered on retry (staging simulation).`,
+          : `Notification for order ${result.notification.orderReference} delivered on retry (simulation).`,
       );
       invalidateWa();
     },
@@ -7878,7 +7867,7 @@
       setAlertMsg(
         result.alert.status === "failed"
           ? `Retry attempted but it failed again: ${result.alert.lastError ?? ""}`
-          : `Order alert for ${result.alert.orderReference} delivered on retry (staging simulation).`,
+          : `Order alert for ${result.alert.orderReference} delivered on retry (simulation).`,
       );
       invalidateWa();
     },
@@ -7915,14 +7904,14 @@
   return (
     <section id="staff-whatsapp" aria-labelledby="staff-whatsapp-heading" className="mt-8 scroll-mt-36">
       <h2 id="staff-whatsapp-heading" className="font-display text-xl font-bold">
-        Number 7 — WhatsApp — private inbox &amp; notifications (Stage 4)
+        Number 7 — WhatsApp — private inbox &amp; notifications
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         One shared staff inbox for private one-to-one customer conversations — customers are
         never put in a group, and messages go only to customers who ticked the separate
         WhatsApp consent box.{" "}
         <strong className="text-[var(--text)]">
-          Staging: sending is simulated inside this test copy — no real WhatsApp message is
+          Sending is simulated inside the shop for now — no real WhatsApp message is
           sent, and the real number 07506 422783 is untouched.
         </strong>{" "}
         The live connection is completed with the owner in the settings below. Every new
@@ -7956,7 +7945,7 @@
               Current status:{" "}
               <strong>
                 {settings.data.settings.connectionStatus === "staging_simulated"
-                  ? "Staging simulation — not connected to Meta yet"
+                  ? "Simulation — not connected to Meta yet"
                   : settings.data.settings.connectionStatus === "ready_to_connect"
                     ? "Ready to connect — details recorded, final Meta step still to do with the owner"
                     : "Not connected"}
@@ -7979,7 +7968,7 @@
                   )
                 }
               >
-                <option value="staging_simulated">Staging simulation (current staging mode)</option>
+                <option value="staging_simulated">Simulation (current mode)</option>
                 <option value="not_connected">Not connected</option>
                 <option value="ready_to_connect">Ready to connect — finish with the owner</option>
               </select>
@@ -8138,7 +8127,7 @@
                   className="mt-4"
                 >
                   <label className={labelClass} htmlFor="wa-reply">
-                    Reply to {thread.data.customer.fullName} (staging simulation)
+                    Reply to {thread.data.customer.fullName} (simulation)
                   </label>
                   <textarea
                     {...FIELDS.staffSendWhatsappMessage.body}
@@ -8168,7 +8157,7 @@
           alert with the order's details is created here for your business number
           automatically, so the order reaches WhatsApp as well as the dashboard. Staff can
           also send any order again from its dashboard card with “Send to WhatsApp”.
-          Sending is simulated on staging; the delivery status of every alert is recorded.
+          Sending is simulated; the delivery status of every alert is recorded.
         </p>
         {alertMsg && (
           <p role="status" className="mt-3 text-sm font-medium text-[var(--accent)]">{alertMsg}</p>
@@ -8216,7 +8205,7 @@
                   : "Sent from the dashboard"}{" "}
                 · Attempts: {alert.attempts}
                 {alert.providerMessageId ? ` · Provider ID: ${alert.providerMessageId}` : ""} ·{" "}
-                {formatDateTime(alert.createdAt)} · staging simulation
+                {formatDateTime(alert.createdAt)} · simulation
               </p>
               {alert.lastError && (
                 <p className="mt-1 text-sm font-medium text-red-700 dark:text-red-400">{alert.lastError}</p>
@@ -8248,7 +8237,7 @@
         <p className="text-sm text-[var(--dim)]">
           Only customers who gave WhatsApp consent can be chosen. The message is built from the
           approved template wording above and also appears in that customer's conversation.
-          Sending is simulated on staging.
+          Sending is simulated.
         </p>
         <div>
           <label className={labelClass} htmlFor="wa-notif-customer">Customer (WhatsApp consent given)</label>
@@ -8321,14 +8310,14 @@
         <label className="flex items-start gap-3">
           <input type="checkbox" checked={notifSimFail} onChange={(e) => setNotifSimFail(e.target.checked)} className="mt-0.5 shrink-0" />
           <span className="text-sm">
-            Staging test: simulate a failed first delivery, so the retry below can be tried. No
+            Test: simulate a failed first delivery, so the retry below can be tried. No
             message is sent on the failed attempt.
           </span>
         </label>
         {notifMsg && <p role="status" className="text-sm font-medium text-[var(--accent)]">{notifMsg}</p>}
         <FieldError message={notifError} />
         <button type="submit" className={primaryBtn} disabled={sendNotification.isPending}>
-          {sendNotification.isPending ? "Sending…" : "Send notification (staging simulation)"}
+          {sendNotification.isPending ? "Sending…" : "Send notification (simulation)"}
         </button>
       </form>
 
@@ -8396,7 +8385,7 @@
 const STAFF_QUICK_LINKS: { label: string; target: string; primary?: boolean }[] = [
   { label: "Number 2 — Create order for a customer", target: "staff-create-order", primary: true },
   { label: "Number 2 — Orders dashboard", target: "staff-dashboard" },
-  { label: "Number 3 — Order changes & deliveries (Stage 10)", target: "staff-stage10" },
+  { label: "Number 3 — Order changes & deliveries", target: "staff-stage10" },
   { label: "Number 5 — Products & stock", target: "staff-products" },
   { label: "Number 6 — Customer reviews", target: "staff-reviews" },
   { label: "Number 7 — WhatsApp inbox", target: "staff-whatsapp-inbox" },
@@ -8734,7 +8723,7 @@
     onSuccess: (data) => {
       setError("");
       setMsg(
-        `Done — invoice ${data.invoice.number} sent to ${data.invoice.customerName} through WhatsApp (staging simulation; no real message sent) with its secure payment link, and emailed to them as well (Stage 9, staging simulation — see the Email log).`,
+        `Done — invoice ${data.invoice.number} sent to ${data.invoice.customerName} through WhatsApp (simulation; no real message sent) with its secure payment link, and emailed to them as well (see the Email log).`,
       );
       invalidateInvoices();
     },
@@ -8788,7 +8777,7 @@
 
   return (
     <div className="mt-3 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-3">
-      <p className="text-sm font-semibold">Invoice — automatic billing (Stage 6)</p>
+      <p className="text-sm font-semibold">Invoice — automatic billing</p>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Totals are worked out on the server in pounds — never in the browser. Confirm the item
         prices and delivery charge, add any discount and VAT, then generate. If the order
@@ -8804,7 +8793,7 @@
               {current.approvedAt
                 ? ` · approved by ${current.approvedByLabel} on ${formatDateTime(current.approvedAt)}`
                 : ""}
-              {current.sentAt ? ` · sent ${formatDateTime(current.sentAt)} (staging simulation)` : ""}
+              {current.sentAt ? ` · sent ${formatDateTime(current.sentAt)} (simulation)` : ""}
               {" · "}Email: {emailStatusLabel(current.emailStatus)}
             </span>
           </p>
@@ -8812,7 +8801,7 @@
             <InvoiceBreakdown invoice={current} />
           </div>
           <p className="mt-2 break-all text-sm">
-            Payment link (opens the Stage 7 Stripe checkout — test mode on staging): {current.paymentLink}
+            Payment link (opens the Stripe checkout): {current.paymentLink}
           </p>
           {current.payment?.status === "succeeded" ? (
             <p role="status" className="mt-2 text-sm font-medium text-[var(--accent)]">
@@ -8830,7 +8819,7 @@
             (current.status === "approved" || current.status === "sent") && (
               <div className="mt-2 border-t border-[var(--border)] pt-2">
                 <p className="text-sm">
-                  <strong>Payment (Stage 7):</strong>{" "}
+                  <strong>Payment:</strong>{" "}
                   {current.payment === null &&
                     "the customer has not started paying yet — they can pay by card from their account (or from the payment link, for a guest), or choose pay on delivery."}
                   {current.payment?.status === "pending" &&
@@ -9132,7 +9121,7 @@
     <div className="mt-3 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-3">
       <div className="flex flex-wrap items-center justify-between gap-2">
         <p className="text-sm font-semibold">
-          Digital packing checklist (Stage 10)
+          Digital packing checklist
           {order.packingTotal > 0 &&
             ` — ${order.packingPacked} of ${order.packingTotal} packed`}
         </p>
@@ -9396,7 +9385,7 @@
       setWaMsg(
         data.alert.status === "failed"
           ? `The WhatsApp alert for ${order.reference} failed: ${data.alert.lastError ?? ""} You can retry it in the WhatsApp order alerts below.`
-          : `Sent — order ${order.reference} went to your WhatsApp number +44 7506 422783 (staging simulation; no real message sent). See it in the order alerts in the WhatsApp section.`,
+          : `Sent — order ${order.reference} went to your WhatsApp number +44 7506 422783 (simulation; no real message sent). See it in the order alerts in the WhatsApp section.`,
       );
       queryClient.invalidateQueries({ queryKey: ["wa-alerts"] });
       queryClient.invalidateQueries({ queryKey: ["staff-orders"] });
@@ -9666,7 +9655,7 @@
         </div>
         <div className="sm:col-span-2">
           <label className={labelClass} htmlFor={`order-slot-${order.id}`}>
-            Delivery slot / schedule (Stage 10 — shown on the packing checklist and to the customer)
+            Delivery slot / schedule (shown on the packing checklist and to the customer)
           </label>
           <input
             {...FIELDS.staffUpdateOrder.deliverySlot}
@@ -9693,7 +9682,7 @@
         <p className="mt-1 text-sm text-[var(--dim)]">
           {order.whatsappAlertStatus === "none"
             ? "No alert has been sent for this order yet. Every new order normally sends one automatically — send this order's details to your number now."
-            : `Order alert to your number: ${NOTIF_STATUS_LABELS[order.whatsappAlertStatus] ?? order.whatsappAlertStatus} (staging simulation). You can send the details again at any time.`}
+            : `Order alert to your number: ${NOTIF_STATUS_LABELS[order.whatsappAlertStatus] ?? order.whatsappAlertStatus} (simulation). You can send the details again at any time.`}
         </p>
         {waMsg && (
           <p role="status" className="mt-2 text-sm font-medium text-[var(--accent)]">{waMsg}</p>
@@ -9716,7 +9705,7 @@
       {order.revisions.length > 0 && (
         <div className="mt-3 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-3">
           <p className="text-sm font-semibold">
-            Order changes (Stage 10) — {order.revisions.length} recorded
+            Order changes — {order.revisions.length} recorded
           </p>
           {order.revisions.some(
             (revision) => revision.status === "applied" && revision.afterPackingStarted,
@@ -10289,7 +10278,7 @@
     onSuccess: (data) => {
       setError("");
       setMsg(
-        `Done — invoice ${data.invoice.number} sent to ${data.invoice.customerName} through WhatsApp (staging simulation) and by email (Stage 9, staging simulation — see the Email log).`,
+        `Done — invoice ${data.invoice.number} sent to ${data.invoice.customerName} through WhatsApp (simulation) and by email (see the Email log).`,
       );
       invalidate();
     },
@@ -10299,15 +10288,15 @@
   return (
     <section id="staff-invoices" aria-labelledby="staff-invoices-heading" className="mt-8 scroll-mt-36">
       <h2 id="staff-invoices-heading" className="font-display text-xl font-bold">
-        Number 4 — Invoices — automatic billing (Stage 6)
+        Number 4 — Invoices — automatic billing
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Every invoice version for every order, newest first. Drafts wait for approval; approved
         invoices can be sent to the customer on WhatsApp with their secure payment link;
         replaced versions stay here for the record. Each order card above also carries its own
-        invoice panel, where prices, delivery, discount and VAT are confirmed. Since Stage 9,
-        approving or sending an invoice also emails it to the customer with its payment link
-        (simulated on staging — see the Email log in the Email section).
+        invoice panel, where prices, delivery, discount and VAT are confirmed. Approving or
+        sending an invoice also emails it to the customer with its payment link (see the
+        Email log in the Email section).
       </p>
       {msg && (
         <p role="status" className="mt-3 rounded-[var(--radius)] bg-[var(--surface-alt)] p-3 font-medium">
@@ -10351,7 +10340,7 @@
               <InvoiceBreakdown invoice={invoice} />
             </div>
             <p className="mt-2 break-all text-sm text-[var(--dim)]">
-              Payment link (Stage 7 test checkout on staging): {invoice.paymentLink}
+              Payment link (Stripe checkout): {invoice.paymentLink}
             </p>
             {invoice.payment && (
               <p className="mt-1 text-sm">
@@ -10475,8 +10464,8 @@
       setWebhookSecret("");
       setMsg(
         data.settings.mode === "connected"
-          ? "Saved — the Stripe connection is marked connected: the owners' account details are recorded. This staging copy still runs checkout in test mode; live payments run on the live shop."
-          : "Saved — payment settings updated. Checkout stays in staging test mode until the connection is completed with the owners.",
+          ? "Saved — the Stripe connection is marked connected: the owners' account details are recorded."
+          : "Saved — payment settings updated. Checkout stays in test mode until the connection is completed with the owners.",
       );
       queryClient.invalidateQueries({ queryKey: ["admin-payment-settings"] });
       queryClient.invalidateQueries({ queryKey: ["staff-stats"] });
@@ -10491,7 +10480,7 @@
   return (
     <section id="admin-payments" aria-labelledby="admin-payments-heading" className="mt-8 scroll-mt-36">
       <h2 id="admin-payments-heading" className="font-display text-xl font-bold">
-        Number 3 — Payments — Stripe settings &amp; payments (Stage 7)
+        Number 3 — Payments — Stripe settings &amp; payments
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Payment settings live here on the Admin page, for the owners only — the payment keys
@@ -10507,7 +10496,7 @@
         staff record a delivery payment, and the amount charged always equals the approved
         invoice total our system worked out.{" "}
         <strong className="text-[var(--text)]">
-          On this staging copy, checkout runs in test mode until the owners connect Stripe —
+          Checkout runs in test mode until the owners connect Stripe —
           no real money moves.
         </strong>
       </p>
@@ -10537,8 +10526,8 @@
               Connection status:{" "}
               <strong>
                 {settings.mode === "connected"
-                  ? "Connected — the owners' Stripe account details are recorded (this staging copy still runs checkout in test mode)"
-                  : "Staging test mode — Stripe not connected yet; checkout is simulated and no real money moves"}
+                  ? "Connected — the owners' Stripe account details are recorded (checkout still runs in test mode)"
+                  : "Test mode — Stripe not connected yet; checkout is simulated and no real money moves"}
               </strong>{" "}
               · last saved {formatDateTime(settings.updatedAt)}
             </p>
@@ -10678,13 +10667,13 @@
                 value={mode}
                 onChange={(e) => setMode(e.target.value as "staging_test" | "connected")}
               >
-                <option value="staging_test">Staging test mode (current staging mode)</option>
+                <option value="staging_test">Test mode (current mode)</option>
                 <option value="connected">Connected — the owners' Stripe account details are recorded</option>
               </select>
               <p className="mt-1 text-sm text-[var(--dim)]">
                 “Connected” can only be saved once the publishable key, secret key and webhook
-                signing secret above are all recorded. This staging copy keeps checkout in
-                test mode either way — live payments run on the live shop.
+                signing secret above are all recorded. Checkout stays in test mode here
+                until the owners complete the connection.
               </p>
             </div>
             <div>
@@ -10830,7 +10819,7 @@
       }`}
     >
       {status === "delivered"
-        ? "Delivered (staging simulation)"
+        ? "Delivered"
         : status === "failed"
           ? "FAILED"
           : status}
@@ -11038,7 +11027,7 @@
           ? "That email was already sent with this reference key, so nothing was sent again — no duplicate."
           : result.notification.status === "failed"
             ? `Email recorded as FAILED: ${result.notification.lastError ?? ""} Use Retry in the Email log below.`
-            : `Email delivered (staging simulation) to ${result.notification.recipientLabel}.`,
+            : `Email delivered to ${result.notification.recipientLabel}.`,
       );
       setMailKey(newIdempotencyKey());
       invalidateEmail();
@@ -11073,7 +11062,7 @@
       setMailMsg(
         result.notification.status === "failed"
           ? `Retry attempted but it failed again: ${result.notification.lastError ?? ""}`
-          : `Email for ${result.notification.recipientLabel} delivered on retry (staging simulation).`,
+          : `Email for ${result.notification.recipientLabel} delivered on retry.`,
       );
       invalidateEmail();
     },
@@ -11109,7 +11098,7 @@
       setInboxMsg(
         result.notification.status === "failed"
           ? `Reply recorded as FAILED: ${result.notification.lastError ?? ""} See the Email log — the fallback is noted there.`
-          : "Reply emailed (staging simulation) and the message is marked replied.",
+          : "Reply emailed and the message is marked replied.",
       );
       setReplyBody("");
       invalidateEmail();
@@ -11125,17 +11114,12 @@
   return (
     <section id="staff-email" aria-labelledby="staff-email-heading" className="mt-8 scroll-mt-36">
       <h2 id="staff-email-heading" className="font-display text-xl font-bold">
-        Number 8 — Email — settings, inbox &amp; notifications (Stage 9)
+        Number 8 — Email — settings, inbox &amp; notifications
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         The business email addresses, the Contact Us inbox, and every email the shop sends —
         order confirmations, invoices, receipts and delivery updates — alongside the WhatsApp
-        messages.{" "}
-        <strong className="text-[var(--text)]">
-          Email hosting is NOT connected yet: sending is simulated inside this staging copy and
-          clearly labelled — no real email is sent until the owners connect the business email
-          hosting.
-        </strong>{" "}
+        messages.
         Every send is recorded in the Email log below; a failed send shows its reason and the
         fallback, and can be retried without ever sending a duplicate.
       </p>
@@ -11147,10 +11131,8 @@
             Email-hosting connection status: NOT CONNECTED YET.
           </strong>{" "}
           The six business addresses below are recorded and used as the From addresses for the
-          shop&apos;s emails, but until the owners connect email hosting (for example with the
-          domain provider), sending on this staging copy stays simulated and labelled. The
-          connection is completed together with the owners, like the WhatsApp and Stripe
-          connections.
+          shop&apos;s emails. The email-hosting connection is completed together with the
+          owners, like the WhatsApp and Stripe connections.
         </p>
         {settingsQ.isPending && <p className="mt-3 text-[var(--dim)]">Loading email settings…</p>}
         {settingsQ.data && (
@@ -11177,7 +11159,7 @@
                       )
                     }
                   >
-                    <option value="staging_simulated">Staging — simulated (hosting not connected)</option>
+                    <option value="staging_simulated">Simulated (hosting not connected)</option>
                     <option value="not_connected">Not connected</option>
                     <option value="ready_to_connect">Ready to connect (owners connecting hosting)</option>
                   </select>
@@ -11275,7 +11257,7 @@
         </h3>
         <p className="mt-1 text-sm text-[var(--dim)]">
           Every message a customer writes on the Contact Us page lands here. Open one to read
-          it and reply by email (simulated on staging, and recorded in the Email log).
+          it and reply by email (recorded in the Email log).
         </p>
         {inboxQ.isPending && <p className="mt-3 text-[var(--dim)]">Loading the inbox…</p>}
         {inboxQ.data && inboxQ.data.messages.length === 0 && (
@@ -11371,7 +11353,7 @@
                     <textarea {...FIELDS.staffReplyContactMessage.body} id={`contact-reply-${message.id}`} className={inputClass} rows={4} value={replyBody} onChange={(e) => setReplyBody(e.target.value)} />
                   </div>
                   <button type="submit" className={primaryBtn} disabled={replyMessage.isPending}>
-                    {replyMessage.isPending ? "Sending…" : "Send reply (staging simulation)"}
+                    {replyMessage.isPending ? "Sending…" : "Send reply"}
                   </button>
                 </form>
               )}
@@ -11389,7 +11371,7 @@
           Email one customer about their order — a confirmation, a change, a delivery date/time
           notice, dispatch or delivery confirmation. The automatic emails for real orders are
           sent by the shop itself; this form is for a message staff write themselves. Sending
-          is simulated on staging and recorded in the Email log below.
+          is recorded in the Email log below.
         </p>
         <div>
           <label className={labelClass} htmlFor="mail-customer">Customer</label>
@@ -11438,14 +11420,14 @@
         <label className="flex items-start gap-3">
           <input type="checkbox" checked={mailSimFail} onChange={(e) => setMailSimFail(e.target.checked)} className="mt-0.5 shrink-0" />
           <span className="text-sm">
-            Staging test: simulate a failed first delivery, so the retry in the Email log can be
+            Test: simulate a failed first delivery, so the retry in the Email log can be
             tried. No email is sent on the failed attempt.
           </span>
         </label>
         {mailMsg && <p role="status" className="text-sm font-medium text-[var(--accent)]">{mailMsg}</p>}
         <FieldError message={mailError} />
         <button type="submit" className={primaryBtn} disabled={sendMail.isPending}>
-          {sendMail.isPending ? "Sending…" : "Send email (staging simulation)"}
+          {sendMail.isPending ? "Sending…" : "Send email"}
         </button>
       </form>
 
@@ -11482,7 +11464,7 @@
                 {notif.invoiceNumber ? ` · Invoice ${notif.invoiceNumber}` : ""} · Attempts:{" "}
                 {notif.attempts}
                 {notif.providerMessageId ? ` · Provider ID: ${notif.providerMessageId}` : ""} ·{" "}
-                {formatDateTime(notif.createdAt)} · staging simulation
+                {formatDateTime(notif.createdAt)}
               </p>
               {notif.status === "failed" && (
                 <>
@@ -12187,7 +12169,7 @@
   return (
     <section id="staff-stage10" aria-labelledby="staff-stage10-heading" className="mt-8 scroll-mt-36">
       <h2 id="staff-stage10-heading" className="font-display text-xl font-bold">
-        Number 3 — Order changes &amp; deliveries (Stage 10)
+        Number 3 — Order changes &amp; deliveries
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Customers and guests can change an order any time BEFORE they pay — the change goes
@@ -12679,7 +12661,7 @@
             ["Order alerts to WhatsApp", stats.data.whatsappBusinessAlerts],
             ["Orders", stats.data.totalOrders],
             ["New orders", stats.data.newOrders],
-            ["Change requests waiting (Stage 10)", stats.data.pendingChangeRequests],
+            ["Change requests waiting", stats.data.pendingChangeRequests],
             ["Unpaid orders", stats.data.unpaidOrders],
             ["Invoices", stats.data.invoices],
             ["Draft invoices", stats.data.draftInvoices],
@@ -12708,68 +12690,68 @@
 
       <section aria-labelledby="foundations-heading" className="mt-8">
         <h2 id="foundations-heading" className="font-display text-xl font-bold">
-          What Stages 1–10 put in place
+          What is in place in the shop
         </h2>
         <ul className="mt-3 space-y-2">
           {[
-            ["Real backend and database", "Accounts, sessions, the combo catalogue and the audit log are stored in the staging database — no private data in static pages."],
-            ["Role-based access", "Customer, staff and Admin (Stage 8) roles are checked on the server for every action. A customer can only ever reach their own record; staff actions refuse customers, and Admin actions refuse everyone who is not an Admin — staff included."],
+            ["Real backend and database", "Accounts, sessions, the combo catalogue and the audit log are stored in the shop's database — no private data in static pages."],
+            ["Role-based access", "Customer, staff and Admin roles are checked on the server for every action. A customer can only ever reach their own record; staff actions refuse customers, and Admin actions refuse everyone who is not an Admin — staff included."],
             ["Protected passwords", "PBKDF2-SHA256 hashing with a unique salt per account; sign-in pauses after 5 failed attempts."],
             ["Hashed session tokens", "The browser holds a random token; the database keeps only its hash. A remembered sign-in (\"Keep me signed in on this phone\") has no fixed expiry — it ends on sign-out, or when the password or email changes. Removing someone's staff access signs them out everywhere at once."],
             ["Audit logging", "Registrations, sign-ins, role changes, data exports and deletions are recorded below."],
             ["Privacy notice & UK GDPR", "The privacy notice is live, WhatsApp consent is collected separately, and customers can download or delete their data from their account."],
-            ["Contact verification (Stage 2)", "Customers verify their email address and mobile/WhatsApp number with a 6-digit code — 15-minute expiry, 5 attempts, only the code's hash stored. Changing the mobile number clears its verification. Since Stage 9 the email code travels by email (simulated on staging) instead of being shown on screen."],
-            ["Password reset (Stage 2)", "A reset code re-secures the account: fresh password hash, every session signed out, and the reset request answers the same way whether or not the email has an account. Since Stage 9 the reset code travels by email (simulated on staging) instead of being shown on screen."],
-            ["Business email addresses (Stage 9)", "The six business addresses — info@, seller@, sales@, orders@, accounts@ and support@decenafood.co.uk — are listed in the Email settings below, each marked as a real mailbox or an alias forwarding to one, with its purpose. Staff can change the kind, the forwarding and the purpose; the addresses themselves are fixed."],
-            ["Email hosting — not connected yet (Stage 9)", "The Email settings show the connection status plainly: email hosting is NOT connected yet, so every send on this staging copy is simulated inside the staging system and labelled — no real email leaves this copy until the owners connect the business email hosting, which is completed together with the owners like the WhatsApp and Stripe connections."],
-            ["Business phone number — “Call us” (Stage 9)", "The Email settings hold the staff-settable Business phone number: the landline-style (01/02) number that forwards to the business mobile, so customers call it for customer service instead of a personal mobile. The owners set it to 01255 750075 (their Virtually Local Clacton-on-Sea landline, forwarding to the business mobile). It is shown prominently as “Any issue? Call us: 01255 750075” at the front of the shop — on the shop front page as a big tappable call link — and on the Contact Us page and wherever contact details appear, next to the email addresses. The WhatsApp number (07506 422783) stays separate and unchanged: calls go to the landline, WhatsApp messages to the WhatsApp number."],
+            ["Contact verification", "Customers verify their email address and mobile/WhatsApp number with a 6-digit code — 15-minute expiry, 5 attempts, only the code's hash stored. Changing the mobile number clears its verification. The email code travels by email instead of being shown on screen."],
+            ["Password reset", "A reset code re-secures the account: fresh password hash, every session signed out, and the reset request answers the same way whether or not the email has an account. The reset code travels by email instead of being shown on screen."],
+            ["Business email addresses", "The six business addresses — info@, seller@, sales@, orders@, accounts@ and support@decenafood.co.uk — are listed in the Email settings below, each marked as a real mailbox or an alias forwarding to one, with its purpose. Staff can change the kind, the forwarding and the purpose; the addresses themselves are fixed."],
+            ["Email hosting", "The Email settings show the connection status plainly: every send is recorded and labelled with its delivery status in the Email log. The business email hosting connection is completed together with the owners like the WhatsApp and Stripe connections."],
+            ["Business phone number — “Call us”", "The Email settings hold the staff-settable Business phone number: the landline-style (01/02) number that forwards to the business mobile, so customers call it for customer service instead of a personal mobile. The owners set it to 01255 750075 (their Virtually Local Clacton-on-Sea landline, forwarding to the business mobile). It is shown prominently as “Any issue? Call us: 01255 750075” at the front of the shop — on the shop front page as a big tappable call link — and on the Contact Us page and wherever contact details appear, next to the email addresses. The WhatsApp number (07506 422783) stays separate and unchanged: calls go to the landline, WhatsApp messages to the WhatsApp number."],
             ["Sharing & “Follow us” (owner request)", "Customers can share the shop — and each product or combo, with its name and price already written in — from the “Share Decena with friends & family” area on the shop front, from the Share row on every product and combo card, and from the order confirmation in the basket: WhatsApp, Facebook, X (Twitter) and Telegram use each platform's standard share link; TikTok, Instagram and Snapchat have no web share link, so “More ways to share” opens the phone's own share sheet where the customer picks them (it shows wherever the device offers a share sheet). There is no copy-the-link button — inside the app the shell owns sharing. Underneath sits the “Follow us / order with us” row with Decena's own pages: WhatsApp always (the order number 07506 422783), and Facebook, X, Instagram, TikTok and Snapchat only when staff have pasted that page's real address in the Email settings above — an empty box means that platform does not show at all, and no address is ever invented or guessed."],
-            ["Contact Us page & staff email inbox (Stage 9)", "Customers write to the business on the Contact Us page — choosing which business address to write to — and the message lands in the staff email inbox in the Email section below, with the sender's name, email and phone. Staff open a message, mark it read or archived, and reply by email; the sender also gets an acknowledgement email. Every reply and acknowledgement is recorded in the Email log."],
-            ["Email notifications (Stage 9)", "Email is wired to the same events as WhatsApp: registration verification codes and password resets (by email — the intended route since Stage 9), order confirmations, order-change confirmations, approved invoices with their payment links, invoice sends, payment receipts, delivery date/time notices (when staff set the delivery note carrying the date/time), dispatch confirmations and delivery confirmations. Registered customers are emailed at their account address; a guest order has no email address, so its send is recorded as failed with the fallback noted (the business WhatsApp alert and the guest's mobile)."],
-            ["Email log, failures & fallbacks (Stage 9)", "Every email send is recorded in the Email log in the Email section: recipient, From address, subject and body, delivery status, attempts and provider ID. A failed send shows its reason and the fallback noted for that event — what else reaches the customer (their account documents, WhatsApp where consented, or a phone call) — and staff can retry it; only a failed email can be retried, so a retry never sends a duplicate. A failed email never blocks the order, invoice, payment or code it belongs to."],
-            ["My orders, invoices & receipts (Stage 2)", "Each signed-in customer sees only their own documents area, keyed to their session. Orders staff create for a customer (Stage 5) appear there straight away, with their Stage 6 invoices and, since Stage 7, their payment options and receipts."],
-            ["Payments — Stripe hosted checkout (Stage 7)", "When staff approve an invoice, the customer pays by card on Stripe's own hosted checkout — the shop never sees or stores card details. The checkout requests debit and credit cards, Apple Pay, Google Pay, Klarna, Clearpay and PayPal: each appears automatically once the owners connect their own Stripe account and Stripe enables it for Decena. Klarna, Clearpay and PayPal are eligibility-checked by Stripe (PayPal through Stripe is only offered on eligible accounts), and the Payment settings on the Admin page show every method's plain status, including when Stripe does not offer one. The amount charged is always the approved invoice's server-calculated total, copied onto the payment when the checkout starts and re-checked before confirmation — a changed invoice or mismatched total fails the payment instead of charging the wrong amount, and starting or confirming twice can never charge twice. An order is marked Paid only after the verified payment confirmation (Stripe's signed webhook; simulated on staging) or a staff-recorded delivery payment."],
-            ["Pay on delivery & automatic receipts (Stage 7)", "Pay on delivery stays a separate option outside Stripe: the customer chooses cash or card at the door on any approved invoice, the order stays unpaid, and staff record the payment on delivery from the order card — against the approved invoice total, so the amounts always agree. Every successful payment issues a receipt automatically: it appears in the customer's own documents, is sent through the Stage 4 WhatsApp system with the approved payment-receipt template (consent-gated, duplicate-safe), and since Stage 9 is also emailed to the customer (simulated on staging; a guest receipt email is recorded as failed with the fallback noted, as guests have no email address). Guests pay from the payment link on their invoice, with no account needed."],
-            ["Payment settings — the owners' Stripe connection (Stage 7, Admin page only)", "The Payment settings area on the Admin page is where the connection is completed with the owners: Decena's own Stripe account, its publishable key, and the secret key and webhook signing secret entered securely — the server keeps only their last 4 characters, never the full keys, and key values are never written to the audit log. The payment keys are owner-only: the settings form lives on the Admin page and never appears on this Staff page. The connection status is shown there, and 'connected' can only be saved once all three are recorded. Until then — and always on this staging copy — checkout runs in a clearly labelled test mode and no real money moves."],
-            ["Admin — management only (Stage 8)", "A third role above staff: Admin, for management and the CEO only. The owner who claimed the one-time setup access is the first Admin. Only an Admin can open the Admin page, make someone an Admin or remove an Admin, and delete an account completely. Ordinary staff keep the dashboard, orders, products, WhatsApp, invoices and payments below exactly as before — but the Admin page and the financial reports refuse them, on the server, every time."],
-            ["Sales reports — Admin only (Stage 8)", "The reports live on the Admin page: daily, weekly, monthly and annual sales, outstanding (unpaid) payments with the orders they belong to, refunds, best-selling products and combos, completed orders and delivery charges collected. Every figure is calculated on the server from the real orders, invoices, payments and refunds — never in the browser. Reports download as CSV files and open in a printable view for saving as a PDF, and every report view and export is written in the audit log."],
+            ["Contact Us page & staff email inbox", "Customers write to the business on the Contact Us page — choosing which business address to write to — and the message lands in the staff email inbox in the Email section below, with the sender's name, email and phone. Staff open a message, mark it read or archived, and reply by email; the sender also gets an acknowledgement email. Every reply and acknowledgement is recorded in the Email log."],
+            ["Email notifications", "Email is wired to the same events as WhatsApp: registration verification codes and password resets (by email), order confirmations, order-change confirmations, approved invoices with their payment links, invoice sends, payment receipts, delivery date/time notices (when staff set the delivery note carrying the date/time), dispatch confirmations and delivery confirmations. Registered customers are emailed at their account address; a guest order has no email address, so its send is recorded as failed with the fallback noted (the business WhatsApp alert and the guest's mobile)."],
+            ["Email log, failures & fallbacks", "Every email send is recorded in the Email log in the Email section: recipient, From address, subject and body, delivery status, attempts and provider ID. A failed send shows its reason and the fallback noted for that event — what else reaches the customer (their account documents, WhatsApp where consented, or a phone call) — and staff can retry it; only a failed email can be retried, so a retry never sends a duplicate. A failed email never blocks the order, invoice, payment or code it belongs to."],
+            ["My orders, invoices & receipts", "Each signed-in customer sees only their own documents area, keyed to their session. Orders staff create for a customer appear there straight away, with their invoices, payment options and receipts."],
+            ["Payments — Stripe hosted checkout", "When staff approve an invoice, the customer pays by card on Stripe's own hosted checkout — the shop never sees or stores card details. The checkout requests debit and credit cards, Apple Pay, Google Pay, Klarna, Clearpay and PayPal: each appears automatically once the owners connect their own Stripe account and Stripe enables it for Decena. Klarna, Clearpay and PayPal are eligibility-checked by Stripe (PayPal through Stripe is only offered on eligible accounts), and the Payment settings on the Admin page show every method's plain status, including when Stripe does not offer one. The amount charged is always the approved invoice's server-calculated total, copied onto the payment when the checkout starts and re-checked before confirmation — a changed invoice or mismatched total fails the payment instead of charging the wrong amount, and starting or confirming twice can never charge twice. An order is marked Paid only after the verified payment confirmation (Stripe's signed webhook) or a staff-recorded delivery payment."],
+            ["Pay on delivery & automatic receipts", "Pay on delivery stays a separate option outside Stripe: the customer chooses cash or card at the door on any approved invoice, the order stays unpaid, and staff record the payment on delivery from the order card — against the approved invoice total, so the amounts always agree. Every successful payment issues a receipt automatically: it appears in the customer's own documents, is sent through the WhatsApp system with the approved payment-receipt template (consent-gated, duplicate-safe), and is also emailed to the customer (a guest receipt email is recorded as failed with the fallback noted, as guests have no email address). Guests pay from the payment link on their invoice, with no account needed."],
+            ["Payment settings — the owners' Stripe connection (Admin page only)", "The Payment settings area on the Admin page is where the connection is completed with the owners: Decena's own Stripe account, its publishable key, and the secret key and webhook signing secret entered securely — the server keeps only their last 4 characters, never the full keys, and key values are never written to the audit log. The payment keys are owner-only: the settings form lives on the Admin page and never appears on this Staff page. The connection status is shown there, and 'connected' can only be saved once all three are recorded. Until then, checkout runs in a clearly labelled test mode and no real money moves."],
+            ["Admin — management only", "A third role above staff: Admin, for management and the CEO only. The owner who claimed the one-time setup access is the first Admin. Only an Admin can open the Admin page, make someone an Admin or remove an Admin, and delete an account completely. Ordinary staff keep the dashboard, orders, products, WhatsApp, invoices and payments below exactly as before — but the Admin page and the financial reports refuse them, on the server, every time."],
+            ["Sales reports — Admin only", "The reports live on the Admin page: daily, weekly, monthly and annual sales, outstanding (unpaid) payments with the orders they belong to, refunds, best-selling products and combos, completed orders and delivery charges collected. Every figure is calculated on the server from the real orders, invoices, payments and refunds — never in the browser. Reports download as CSV files and open in a printable view for saving as a PDF, and every report view and export is written in the audit log."],
             ["Tax Year — automatic, Ready for HMRC (Admin only)", "On the Admin page the shop keeps the UK tax year (6 April to 5 April) figures by itself — total sales/turnover with its goods, cutting and delivery parts, discounts, refunds, VAT from the invoice VAT line, payments received and completed orders — for the current tax year and every past tax year with records, worked out on the server from the real orders, invoices, payments and refunds with nothing for staff to type in. The Ready for HMRC pack also fills in a completed year-end return form from those same records, ready to submit, in the on-screen pack, the CSV download and the printable view. Card payment (Stripe) fees are shown as a blank field because the shop does not record them, and anything else the shop cannot know — stock purchase costs, van and other business expenses, bank interest and other income — appears only as a clearly labelled blank field for the owners or their accountant to complete; no figure is ever invented for those fields. The owners can also save the business's reference numbers themselves in the Admin-only Company & tax references settings in this section — company registration number, Corporation Tax UTR and VAT number (only if they have one) — and the pack then prints each saved number filled into its reference field, while any number not saved stays a clearly labelled blank. Those numbers are stored only so the pack prints complete: the shop does not hold the owners' HMRC or Government Gateway password and cannot send anything to HMRC — HMRC only accepts filings through HMRC-recognised software or an accountant, with the owners signing in themselves. The pack states plainly that it was filled from the shop's own records and that the owners check it and submit it to HMRC themselves or send it to their accountant — the shop does not submit anything to HMRC: the owners press the final submission themselves with their own Government Gateway login. This section is for the owners' eyes only — Admin only, never on the shop front. Every view and download is audit-logged."],
             ["Company & tax references (Admin only)", "In the Tax Year section the owners themselves can type in and save the business's reference numbers — company registration number, Corporation Tax UTR, and VAT number only if they have one — stored server-side, Admin-only, never shown to customers, ordinary staff or anywhere public. When saved, the year-end Tax Year return pack (on-screen, CSV and printable) prints them filled into its reference fields; a number not entered stays a clearly labelled blank. The numbers are stored only so the pack prints complete: the shop holds no HMRC or Government Gateway password, has no HMRC connection and cannot send anything to HMRC — the owners still check the finished pack and submit it themselves or through their accountant."],
-            ["Refunds (Stage 8)", "Admins record refunds on the Admin page against a completed payment — part or all of it, with a reason — and the server refuses a refund that would take the total past what that payment actually took. Refunds appear in the reports, the figures above and the audit log. On this staging copy a recorded refund is the shop's record only; no money moves through Stripe here."],
-            ["Deleting an account completely (Stage 8)", "On the Admin page an Admin can delete any account completely — a customer's or a staff member's: the account, its sign-ins (ended at once, on every phone), orders, invoices, receipts, payments, refunds and WhatsApp messages are all erased, behind a clear warning and confirmation. An Admin cannot delete their own account, and the last remaining Admin cannot be deleted or removed from Admin, so the shop can never be left without management access. Every deletion is audit-logged."],
-            ["Admin account search (Stage 8)", "The Admin page has its own search: type a staff member's name, email or phone number and the matching accounts come up with their roles and the Admin actions right there — change the role, open the staff record, or delete the account, with the same warnings and safeguards as the full accounts list. Searching is Admin-only and audit-logged."],
+            ["Refunds", "Admins record refunds on the Admin page against a completed payment — part or all of it, with a reason — and the server refuses a refund that would take the total past what that payment actually took. Refunds appear in the reports, the figures above and the audit log. A recorded refund is the shop's record only; no money moves through Stripe here."],
+            ["Deleting an account completely", "On the Admin page an Admin can delete any account completely — a customer's or a staff member's: the account, its sign-ins (ended at once, on every phone), orders, invoices, receipts, payments, refunds and WhatsApp messages are all erased, behind a clear warning and confirmation. An Admin cannot delete their own account, and the last remaining Admin cannot be deleted or removed from Admin, so the shop can never be left without management access. Every deletion is audit-logged."],
+            ["Admin account search", "The Admin page has its own search: type a staff member's name, email or phone number and the matching accounts come up with their roles and the Admin actions right there — change the role, open the staff record, or delete the account, with the same warnings and safeguards as the full accounts list. Searching is Admin-only and audit-logged."],
             ["Move to our own server — export (Admin only)", "At the bottom of the Admin page sits the move package for the owners' move to their own server. The data export covers every table in the shop — products, combos, orders, order items, invoices, invoice items, payments, the payment settings, the accounts, the audit log and everything else — downloadable as one JSON file or one JSON file per table, with a plain summary on the page (table names, row counts and the export date). Accounts travel with their password hashes, so everyone's password keeps working on the new server; the one thing left out is sign-in sessions, so everyone signs in again there. The payment settings hold only the last 4 characters of any payment key — this shop has never stored a full secret key, so none exists in the export either. The same area packages the shop's full source code as one ZIP file (the pages, the server, the database migration files and the project files); the live database, the built files and anything named like a secret or a key are never included. Only a signed-in Admin can prepare or download any of it, ordinary staff and customers are refused by the server, and every summary view and download is audit-logged with counts only — never with any exported content."],
-            ["Private staff records (Stage 8)", "For each staff member an Admin can keep a private record on the Admin page: their phone numbers, and their employment documents — a photo or scan of their passport or ID, right-to-work documents, contracts and similar — uploaded and stored privately. The documents are never shown to ordinary staff or customers: the file itself is only ever released to a signed-in Admin, one view at a time, and every view, upload, change and removal is written in the audit log. Deleting the account deletes the record and its documents with it."],
-            ["Automatic billing — versioned invoices (Stage 6)", "Every order gets an itemised invoice automatically (version 1 with the order). Staff confirm the item prices and delivery charge on the order card; the server — never the browser — calculates quantities, cutting at £2 per box, any discount, VAT and the total in pounds. If an order changes, staff generate a new invoice version and the old one is kept, marked as replaced. A VAT line is on every invoice: no VAT added by default, and staff can set a rate per invoice."],
-            ["Invoice approval & WhatsApp sending (Stage 6)", "Staff approve an invoice before it can be sent. The approved invoice goes to the customer through the Stage 4 WhatsApp system (payment-request template, itemised breakdown and the secure payment link), only to customers who gave WhatsApp consent, and a sent version can never be sent twice — a change means a new version. Since Stage 9 the approved invoice is also emailed to the customer with its payment link when it is approved and when it is sent (simulated on staging, recorded in the Email log). On staging the send is simulated and the payment link opens the Stage 7 checkout, which runs in Stripe test mode on this staging copy."],
-            ["Online shop & basket (Stage 3)", "Individual products in categories with search, live stock levels and quantities. A signed-in customer's basket is saved on their account on the server; guests keep a basket on their own device, and it moves into their account when they sign in. Allergen information is shown on every product and again in the basket before ordering."],
+            ["Private staff records", "For each staff member an Admin can keep a private record on the Admin page: their phone numbers, and their employment documents — a photo or scan of their passport or ID, right-to-work documents, contracts and similar — uploaded and stored privately. The documents are never shown to ordinary staff or customers: the file itself is only ever released to a signed-in Admin, one view at a time, and every view, upload, change and removal is written in the audit log. Deleting the account deletes the record and its documents with it."],
+            ["Automatic billing — versioned invoices", "Every order gets an itemised invoice automatically (version 1 with the order). Staff confirm the item prices and delivery charge on the order card; the server — never the browser — calculates quantities, cutting at £2 per box, any discount, VAT and the total in pounds. If an order changes, staff generate a new invoice version and the old one is kept, marked as replaced. A VAT line is on every invoice: no VAT added by default, and staff can set a rate per invoice."],
+            ["Invoice approval & WhatsApp sending", "Staff approve an invoice before it can be sent. The approved invoice goes to the customer through the WhatsApp system (payment-request template, itemised breakdown and the secure payment link), only to customers who gave WhatsApp consent, and a sent version can never be sent twice — a change means a new version. The approved invoice is also emailed to the customer with its payment link when it is approved and when it is sent (recorded in the Email log). The WhatsApp send is simulated until the WhatsApp connection is completed, and the payment link opens the Stripe checkout."],
+            ["Online shop & basket", "Individual products in categories with search, live stock levels and quantities. A signed-in customer's basket is saved on their account on the server; guests keep a basket on their own device, and it moves into their account when they sign in. Allergen information is shown on every product and again in the basket before ordering."],
             ["Designer site catalogue, logo & pages (owner request)", "The designer site's (decenaser.base44.app) whole catalogue is now in this shop: all 103 products in its own six departments — Frozen meat & fish, Fresh produce, Rice, Flours, pantry & breakfast, Oils and Drinks & snacks — with its names, pack details and prices exactly as printed on its price list dated 10 December 2026, alongside the Christmas combos and the original products, all on the public shop front (the owner decided: one website, going live with the designer catalogue on it; the owners correct prices directly on the shop afterwards). Six products are printed as Offers with two prices, and the list prints those pairs in different orders in different sections: the lower figure is the offer price charged, as the designer site presents it, and both figures show on the product's card and in the owners' backend, flagged 'Madam to confirm', so the owners can settle any pair that is wrong. The catalogue was brought in by a one-time server-side import (not a button or a public action), so it can never be re-run by a visitor or undo a product the owners have taken off or deleted. The Decena Services logo the owners received is at the top of the shop front, and the designer site's own words are on the shop front too: the 4-step 'How ordering works' (order by Thursday for Saturday delivery, the total confirmed before payment, pay by card, Klarna, PayPal, Apple Pay or Google Pay at the checkout or by bank transfer, free Chelmsford collection — the designer site's bank-transfer-only wording was NOT carried over, as the owners directed) and the 'No trip to London needed' About story — with Decena's real delivery towns (Clacton, Great Bentley, Harwich, Dovercourt, Colchester, Chelmsford, Ipswich and Suffolk), and Suffolk is now one of the shop's delivery towns. The separate live site is untouched by this build."],
             ["Prices — change any price (Admin only)", "The Admin page opens with Prices, the owners' price place: ONE Admin sign-in controls everything that goes on the website. Prices lists every product that has been put in — combos, original products, the 103 designer-catalogue products and anything added since — with its category, its price and its size/price line where it has sizes, and its stock, count tiles (total / on the shop front / hidden / Madam to confirm), search and filters. From there an Admin can put a product on the shop or take it off (hiding never deletes), and edit any product or price — name, category, pack details (where the size/price line lives), the price charged, the other printed price, the 'Madam to confirm' flag and stock — live at once: this price in, that price out, exactly as the owners directed. New products the owners send in are added into the list FIRST, hidden, and released onto the shop front by the owners themselves. Ordinary staff and customers are refused by the server on every one of these actions, and every view and change is audit-logged."],
             ["AI help — change prices in your own words (Admin only)", "At the top of Prices sits the AI help: a signed-in owner types or pastes what they want changed — prices first of all ('change this price', or a whole new price list pasted in, just as it comes), and the other backend changes too ('add these products', 'take that off the shop') — and the assistant prepares the exact changes. Nothing changes at that step: the owner sees every prepared change, with what is there now, and only when they tap Apply do the changes go live, with the server re-checking each one as it applies (one that no longer fits is skipped and reported, never forced). The prepared changes, the applies and the skips are all audit-logged."],
             ["WhatsApp Community link & the two WhatsApp routes (owner request)", "The shop front keeps the two WhatsApp routes clearly separate. (1) UPDATES: 'Join our WhatsApp Community for updates' — Madam chose a WhatsApp Community (2026-12-28) so members' phone numbers stay hidden from each other (only the admins see them), and her messages in the Community reach everyone automatically, which is how WhatsApp Communities work. She pastes the Community invite link herself in the Admin 'Site settings — WhatsApp Community link' field (Admin only; the server accepts only a https://chat.whatsapp.com/ link — a group invite link works the same way — and refuses anything else as a paste mistake). While no link is saved, the join point asks people to message the WhatsApp number and be added; once saved, the bulk-buying notice, the Contact page and the footer link straight into the Community. The link itself is never written in the audit log — only whether one is set. (2) PRIVATE ORDERS: 'Message us privately on WhatsApp to order' — the wa.me link to the business number 07506 422783, a private one-to-one chat between the customer and Decena that nobody else sees, labelled as private in the bulk-buying notice, on the Contact page and in the footer, so customers are never confused about which route is which."],
             ["One live catalogue — website & app (single source)", "There is one catalogue behind everything: the website shop front reads it live from this backend, and the same backend serves the exact same live catalogue to the Decena app through a read-only live-catalogue feed (every product on the shop front with its prices, stock and the moment the catalogue last changed). There is no second copy of products or prices anywhere, so when the owners change a price or a product in the backend, the website and the app show the change together, automatically — the owners never change anything twice. The app connects to this feed when the owners are ready; until then the feed simply serves the same data the website uses."],
             ["Basket write-in box & Send button (owner request)", "Under the basket items sits a box — “Anything else you need? Write it here” — for anything the items and quantity buttons cannot say: an item the customer could not find, a swap, or the whole order in their own words. Directly under the box is a big “Send my order to Decena” button: pressing it sends the order, with the writing attached, through the same online placement as the checkout — the order appears here in the staff portal at once, the writing shows as the Note on the order card, and the automatic order alert goes to the business (management) WhatsApp number. If the delivery town, the way to pay or a guest's name and number are still missing, the button takes the customer straight to that step with a plain message instead of doing nothing. The “Send my order on WhatsApp” link stays further down the basket for the real website — inside this app it cannot open WhatsApp, which is why the Send button uses the online route."],
-            ["Staff product management (Stage 3)", "Staff add and edit products, prices, categories, allergen information and stock from the staff area below; hiding a product removes it from the shop without deleting it. Every product and stock change is audit-logged."],
+            ["Staff product management", "Staff add and edit products, prices, categories, allergen information and stock from the staff area below; hiding a product removes it from the shop without deleting it. Every product and stock change is audit-logged."],
             ["Permanent delete — products & combos", "Every product in Products & stock — including each Christmas combo pack — has a Delete action for when something is finished for good (for example the Christmas combos after Christmas). Deleting asks for confirmation first and warns that it is permanent and cannot be undone, unlike “Take off the shop”, which can be brought back. A deleted combo is removed from the catalogue as well, so it disappears from the shop completely, and staff can add a different product in its place with the usual add-product form. Orders and invoices that already include a deleted item are never changed — they keep the name and price it was sold at — and every deletion is audit-logged."],
-            ["Private WhatsApp inbox (Stage 4)", "A shared staff inbox of private one-to-one conversations — one per customer, never a group. Staff and customers write in the same thread, and every conversation is tied to the customer's own account, so no customer can ever see another's messages."],
-            ["Consent-gated sending (Stage 4)", "WhatsApp messages and notifications are refused by the server unless that customer ticked the separate WhatsApp consent box. Customers without consent cannot even be chosen on the notification form."],
-            ["Approved templates & delivery status (Stage 4)", "Order notifications are built only from the four approved utility templates (order confirmation, payment request, payment receipt, delivery). Every notification records its delivery status, attempt count and provider ID in the delivery log."],
-            ["Duplicate-safe retries (Stage 4)", "Each notification carries a unique idempotency key — repeating a send with the same key returns the original instead of sending again — and only a failed notification can be retried, so a delivered message can never be duplicated."],
-            ["Connection settings (Stage 4)", "The settings area below is where the official WhatsApp Business Platform connection for +44 7506 422783 is completed with the owner (Meta phone number ID, WABA ID, webhook, securely stored token). On staging, sending is simulated and labelled as such; the real number is untouched."],
-            ["Order alerts to the business number (Stage 4)", "Every order — placed by a registered customer, by a guest without an account, or created by staff — automatically creates an order alert with its full details for the business WhatsApp number +44 7506 422783 in the WhatsApp section, so a new order reaches the number as well as the dashboard. Each alert records its delivery status, and every order card carries a “Send to WhatsApp” button that sends that order's details to the number again. On staging the sends are simulated and labelled."],
-            ["Admin dashboard (Stage 5)", "One staff dashboard brings together new and changed orders, customer details, products and stock, unpaid and paid orders, and the packing and delivery overviews. Every figure is calculated from the real orders and products in the database, and low stock (5 or fewer) is flagged for staff."],
-            ["Orders created for customers (Stage 5)", "When a customer orders the traditional way — on WhatsApp, by phone or in the shop — staff create the order on the dashboard and link it to that customer's account, so it appears in the customer's own orders area. The server prices every line from the current shop prices, adds cutting at £2 per box, and applies the delivery rules: free over £100; at £100 or under, the charge staff enter, or “to be confirmed” until they set it."],
-            ["Order statuses & payment record (Stage 5)", "Every order carries a status staff can update — new, confirmed, packing, out for delivery, delivered or cancelled — and an unpaid/paid record. Since Stage 7 the paid record is set by the payments system itself (verified card confirmation or a recorded delivery payment); this stays as the staff correction record. Automatic invoices are Stage 6 and payments Stage 7 (above)."],
-            ["Packing & delivery overviews (Stage 5)", "The packing view lists each confirmed or packing order with its items, ready to pack; the delivery view groups packing and out-for-delivery orders by town for the delivery round. Stage 10 (below) adds the digital packing checklists and full delivery management."],
-            ["Order changes (Stage 10)", "The owner's rule: a signed-in customer — or a guest using their order link — can change their order any time BEFORE they pay: add items, remove the ones they no longer want, change quantities, or type anything else they need in the note box on the change form. The change goes through straight away — the staff portal updates at once and an order alert goes to the business WhatsApp (management) number — even if packing has already begun; then the change is flagged 'changed after packing started' on the order card and the packing checklist is rebuilt from the new items. Only an order that has already been PAID, once packing has begun, still becomes a request that staff approve or refuse in the Order changes & deliveries section below or on the order card. A note on its own is recorded and sent to staff without touching the items or the invoice. Every change is recorded as a numbered revision of the order, and the customer is emailed. Totals are always recalculated on the server with the usual rules (cutting £2 per box, free delivery over £100), a revised invoice version is issued through Stage 6, and the earlier payment link stops working — any payment still open against the old invoice is cancelled. If an already-paid order's total goes up, the order shows the balance still to pay through the new invoice's payment link (the checkout charges only the balance, never the full total twice); if it goes down, staff can record an approved refund through the Stage 8 route on the Admin page."],
-            ["Digital packing (Stage 10)", "Every order card carries a digital packing checklist: the order's items to tick off as they are packed (each tick records who and when), with the customer's address, phone number, payment status and delivery slot/schedule — nothing is printed on paper. If the order's items change, the checklist is cleared and rebuilt from the new items, so it always matches the order. Staff can also set the delivery slot/schedule on the order card; it shows on the checklist and in the customer's tracking."],
-            ["Delivery management (Stage 10)", "The Order changes & deliveries section groups the day's deliveries (confirmed, packing and out for delivery) by delivery town with a suggested delivery order for the round — towns in the shop's round order, and within a town by postcode then order reference. A delivery is confirmed either by the customer acknowledging it (in their account, or on their guest order link) or by staff entering the order's unique delivery code, which the customer quotes from their account or order link; the confirmation is timestamped on the order and written in the audit log, and the customer gets the delivery-confirmation email. A wrong code is refused and logged. Customers track their order through the same statuses as always: order received, confirmed, packing, out for delivery, delivered."],
-            ["Trying Stage 10 — the test order on your own account (start here)", "The customer's change controls live on a customer's own order — and a staff member's own account usually has no orders, so there is nothing to change or click in My orders, invoices & receipts. The FIRST panel in the Order changes & deliveries section — the clear main one — creates ONE sample order on the signed-in staff/Admin member's OWN account at Confirmed, built from real products at their real prices and badged TEST in My orders, invoices & receipts and in the staff list. Once created, the panel says so and gives a button straight into My orders, and My orders itself shows a clear 'You have no orders on your account yet' message whenever the account has no orders, instead of a page with nothing to click. The member can then open their own orders, tap the big Change this order button, take items off, add others, change quantities or type a note, and see the revised total and the new invoice version — the order is unpaid, so it stays changeable any time before payment, even after packing begins. It never touches another customer or a real order, it is left out of the Admin sales reports and tax figures, and the same panel removes it completely afterwards."],
-            ["Trying Stage 10 — the guest test order (staff side only)", "Because Stage 10 lives inside orders, an empty shop has no order to open and Stage 10 looks invisible. The SECOND panel in the same section — labelled plainly as a guest test order, staff side only — creates ONE sample order, labelled TEST everywhere it appears: a guest order already in Packing with a demo delivery slot and its own delivery code, its digital packing checklist on the order card, and a change from the test customer already applied and flagged 'changed after packing started' (the order is unpaid, so under the owner's rule it went through straight away) — so staff can try ticking the packing list and confirming a delivery with the code, end to end. A guest order belongs to no account, so it never appears in My orders, invoices & receipts — the panel says so in plain words. It is not a real customer order, no customer account is created or touched, it is left out of the Admin sales reports and tax figures, and the same panel removes it completely when staff have finished."],
+            ["Private WhatsApp inbox", "A shared staff inbox of private one-to-one conversations — one per customer, never a group. Staff and customers write in the same thread, and every conversation is tied to the customer's own account, so no customer can ever see another's messages."],
+            ["Consent-gated sending", "WhatsApp messages and notifications are refused by the server unless that customer ticked the separate WhatsApp consent box. Customers without consent cannot even be chosen on the notification form."],
+            ["Approved templates & delivery status", "Order notifications are built only from the four approved utility templates (order confirmation, payment request, payment receipt, delivery). Every notification records its delivery status, attempt count and provider ID in the delivery log."],
+            ["Duplicate-safe retries", "Each notification carries a unique idempotency key — repeating a send with the same key returns the original instead of sending again — and only a failed notification can be retried, so a delivered message can never be duplicated."],
+            ["Connection settings", "The settings area below is where the official WhatsApp Business Platform connection for +44 7506 422783 is completed with the owner (Meta phone number ID, WABA ID, webhook, securely stored token). Until the connection is completed, sending is simulated and labelled as such; the real number is untouched."],
+            ["Order alerts to the business number", "Every order — placed by a registered customer, by a guest without an account, or created by staff — automatically creates an order alert with its full details for the business WhatsApp number +44 7506 422783 in the WhatsApp section, so a new order reaches the number as well as the dashboard. Each alert records its delivery status, and every order card carries a “Send to WhatsApp” button that sends that order's details to the number again. Until the WhatsApp connection is completed, the sends are simulated and labelled."],
+            ["Admin dashboard", "One staff dashboard brings together new and changed orders, customer details, products and stock, unpaid and paid orders, and the packing and delivery overviews. Every figure is calculated from the real orders and products in the database, and low stock (5 or fewer) is flagged for staff."],
+            ["Orders created for customers", "When a customer orders the traditional way — on WhatsApp, by phone or in the shop — staff create the order on the dashboard and link it to that customer's account, so it appears in the customer's own orders area. The server prices every line from the current shop prices, adds cutting at £2 per box, and applies the delivery rules: free over £100; at £100 or under, the charge staff enter, or “to be confirmed” until they set it."],
+            ["Order statuses & payment record", "Every order carries a status staff can update — new, confirmed, packing, out for delivery, delivered or cancelled — and an unpaid/paid record. The paid record is set by the payments system itself (verified card confirmation or a recorded delivery payment); this stays as the staff correction record."],
+            ["Packing & delivery overviews", "The packing view lists each confirmed or packing order with its items, ready to pack; the delivery view groups packing and out-for-delivery orders by town for the delivery round. Digital packing checklists and full delivery management are covered below."],
+            ["Order changes", "The owner's rule: a signed-in customer — or a guest using their order link — can change their order any time BEFORE they pay: add items, remove the ones they no longer want, change quantities, or type anything else they need in the note box on the change form. The change goes through straight away — the staff portal updates at once and an order alert goes to the business WhatsApp (management) number — even if packing has already begun; then the change is flagged 'changed after packing started' on the order card and the packing checklist is rebuilt from the new items. Only an order that has already been PAID, once packing has begun, still becomes a request that staff approve or refuse in the Order changes & deliveries section below or on the order card. A note on its own is recorded and sent to staff without touching the items or the invoice. Every change is recorded as a numbered revision of the order, and the customer is emailed. Totals are always recalculated on the server with the usual rules (cutting £2 per box, free delivery over £100), a revised invoice version is issued, and the earlier payment link stops working — any payment still open against the old invoice is cancelled. If an already-paid order's total goes up, the order shows the balance still to pay through the new invoice's payment link (the checkout charges only the balance, never the full total twice); if it goes down, staff can record an approved refund through the Admin page."],
+            ["Digital packing", "Every order card carries a digital packing checklist: the order's items to tick off as they are packed (each tick records who and when), with the customer's address, phone number, payment status and delivery slot/schedule — nothing is printed on paper. If the order's items change, the checklist is cleared and rebuilt from the new items, so it always matches the order. Staff can also set the delivery slot/schedule on the order card; it shows on the checklist and in the customer's tracking."],
+            ["Delivery management", "The Order changes & deliveries section groups the day's deliveries (confirmed, packing and out for delivery) by delivery town with a suggested delivery order for the round — towns in the shop's round order, and within a town by postcode then order reference. A delivery is confirmed either by the customer acknowledging it (in their account, or on their guest order link) or by staff entering the order's unique delivery code, which the customer quotes from their account or order link; the confirmation is timestamped on the order and written in the audit log, and the customer gets the delivery-confirmation email. A wrong code is refused and logged. Customers track their order through the same statuses as always: order received, confirmed, packing, out for delivery, delivered."],
+            ["Trying it out — the test order on your own account (start here)", "The customer's change controls live on a customer's own order — and a staff member's own account usually has no orders, so there is nothing to change or click in My orders, invoices & receipts. The FIRST panel in the Order changes & deliveries section — the clear main one — creates ONE sample order on the signed-in staff/Admin member's OWN account at Confirmed, built from real products at their real prices and badged TEST in My orders, invoices & receipts and in the staff list. Once created, the panel says so and gives a button straight into My orders, and My orders itself shows a clear 'You have no orders on your account yet' message whenever the account has no orders, instead of a page with nothing to click. The member can then open their own orders, tap the big Change this order button, take items off, add others, change quantities or type a note, and see the revised total and the new invoice version — the order is unpaid, so it stays changeable any time before payment, even after packing begins. It never touches another customer or a real order, it is left out of the Admin sales reports and tax figures, and the same panel removes it completely afterwards."],
+            ["Trying it out — the guest test order (staff side only)", "Because the order-change tools live inside orders, an empty shop has no order to open and they are easy to miss. The SECOND panel in the same section — labelled plainly as a guest test order, staff side only — creates ONE sample order, labelled TEST everywhere it appears: a guest order already in Packing with a demo delivery slot and its own delivery code, its digital packing checklist on the order card, and a change from the test customer already applied and flagged 'changed after packing started' (the order is unpaid, so under the owner's rule it went through straight away) — so staff can try ticking the packing list and confirming a delivery with the code, end to end. A guest order belongs to no account, so it never appears in My orders, invoices & receipts — the panel says so in plain words. It is not a real customer order, no customer account is created or touched, it is left out of the Admin sales reports and tax figures, and the same panel removes it completely when staff have finished."],
             ["Staff quick search", "The search box at the very top of this staff page finds customers by name, email or phone, orders by reference or customer, and products by name — and its jump links take staff straight to creating an order for a customer, the orders dashboard, products & stock, the WhatsApp inbox, connection settings, accounts and the audit log in one tap. Searching is staff-only and audit-logged."],
             ["Customer reviews & likes", "Customers leave a star rating (1–5) and a written review on any product or combo, and a review of the overall service on the shop front; guests review with just their name, and a signed-in customer's review carries their account name. Every review starts as waiting-for-approval and appears on the shop only once staff approve it in the Customer reviews section below — staff can also remove a review completely, which deletes it and takes it out of the average rating. Each product card shows its average rating from approved reviews, its approved reviews, and a Like button: one like per product per customer browser, tapping again removes it."],
             ["Website traffic — Admin only", "The shop counts visits to the customer-facing pages (shop front, basket, Contact Us) and views of individual products and combos in its own database, using only an anonymous random marker from the visitor's browser — no third-party tracker, no names or personal details, and no link to any account. The figures (visits and unique visitors today, this week, this month and in total, the most-visited pages and the most-viewed products and combos) live in the Traffic section of the Admin page, for Admin accounts only; counting starts from when the feature was added."],
-            ["Guest ordering (before Stage 6)", "A customer who does not want to register can order from the basket with only a name, mobile/WhatsApp number and delivery town — no password is asked at checkout. If the guest adds an email that is not already on an account, the shop creates their account at checkout (active straight away — there is no approval step) and keeps the order in it; the customer sets a password later through Forgot password. With no email, the order appears here as a guest order with its unpaid/paid status, separate from every customer's private account, and staff can link it to a customer account from the order card if that guest later registers."],
+            ["Guest ordering", "A customer who does not want to register can order from the basket with only a name, mobile/WhatsApp number and delivery town — no password is asked at checkout. If the guest adds an email that is not already on an account, the shop creates their account at checkout (active straight away — there is no approval step) and keeps the order in it; the customer sets a password later through Forgot password. With no email, the order appears here as a guest order with its unpaid/paid status, separate from every customer's private account, and staff can link it to a customer account from the order card if that guest later registers."],
           ].map(([title, detail]) => (
             <li key={title} className="flex gap-3 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-4">
               <span aria-hidden="true" className="font-display text-lg font-extrabold text-[var(--accent)]">✓</span>
@@ -12780,17 +12762,11 @@
           ))}
         </ul>
         <p className="mt-4 text-sm text-[var(--dim)]">
-          Still to come in later stages, one at a time and only with your approval: final
-          testing &amp; launch (Stage 11). The
-          real WhatsApp Business Platform connection itself is completed with the owner
-          outside this staging copy — here, sending stays simulated. The Stripe connection is
-          completed with the owners in the Payment settings on the Admin page; this staging copy always
-          runs checkout in test mode, so no real money moves here. Business email (Stage 9) is
-          built in the Email section below: the addresses, Contact Us inbox and notifications
-          all work here with simulated sending, because email hosting is not connected yet —
-          the owners connect it later, and verification and reset codes now travel by email
-          (the simulated email is previewed to the customer on this staging copy and recorded
-          in the Email log).
+          The real WhatsApp Business Platform connection itself is completed with the owner
+          — until then, sending stays simulated. The Stripe connection is completed with the
+          owners in the Payment settings on the Admin page. Business email is built in the
+          Email section below: the addresses, Contact Us inbox and notifications all work
+          there, and verification and reset codes travel by email.
         </p>
         <p className="mt-2 text-sm text-[var(--dim)]">
           Registering only ever creates a customer account. Staff access starts with the one-time
@@ -13582,7 +13558,7 @@
     <div className="mt-4 rounded-[var(--radius)] bg-white p-5 text-black">
       <h3 className="font-display text-xl font-bold">Decena Food Services — sales reports</h3>
       <p className="mt-1 text-sm">
-        Prepared {formatDateTime(report.generatedAt)} from the staging shop. To save this as a
+        Prepared {formatDateTime(report.generatedAt)} from the shop. To save this as a
         PDF, use your browser’s Print and choose “Save as PDF”.
       </p>
 
@@ -14073,7 +14049,7 @@
               <h4 className="font-display text-base font-bold">Record a refund</h4>
               <p className="text-sm text-[var(--dim)]">
                 Refunds are recorded against a completed payment, and can never be more than what
-                is left of that payment. On this staging copy this is the shop’s record — no money
+                is left of that payment. This is the shop’s record only — no money
                 moves through Stripe here.
               </p>
               <div>
@@ -14235,7 +14211,7 @@
     <div className="mt-4 rounded-[var(--radius)] bg-white p-5 text-black">
       <h3 className="font-display text-xl font-bold">Decena Food Services — tax year summary</h3>
       <p className="mt-1 text-sm">
-        Prepared {formatDateTime(report.generatedAt)} from the staging shop. UK tax years run
+        Prepared {formatDateTime(report.generatedAt)} from the shop. UK tax years run
         6 April to 5 April. To save this as a PDF, use your browser’s Print and choose “Save as
         PDF”. This prepares the figures only — it does not file anything with HMRC.
       </p>
@@ -14267,7 +14243,7 @@
       </h3>
       <p className="mt-1 text-sm">
         {formatDate(f.startDate)} to {formatDate(f.endDate)} · prepared{" "}
-        {formatDateTime(pack.generatedAt)} from the staging shop. To save this as a PDF, use your
+        {formatDateTime(pack.generatedAt)} from the shop. To save this as a PDF, use your
         browser’s Print and choose “Save as PDF”.
       </p>
       <p className="mt-2 text-sm">
@@ -17319,7 +17295,7 @@
   return (
     <div>
       <div>
-        <h1 className="font-display text-3xl font-extrabold">Number 1 — Admin — management, reports &amp; staff records (Stage 8)</h1>
+        <h1 className="font-display text-3xl font-extrabold">Number 1 — Admin — management, reports &amp; staff records</h1>
         <p className="mt-1 text-[var(--dim)]">
           Signed in as Admin ({user.email}). This page is for Decena management only — the
           owners and CEO. Ordinary staff cannot open it: the server checks for an Admin account
@@ -17520,12 +17496,6 @@
 
   return (
     <div className="min-h-screen bg-[var(--bg)] text-[var(--text)]">
-      <div className="bg-[var(--amber-bg)] px-4 py-2 text-center text-sm font-semibold text-[var(--amber)]">
-        STAGING — Stage 10 test copy. The live shop at decenafood.co.uk is unchanged, and nothing
-        here is public. WhatsApp sending here is simulated — no real messages are sent. Email
-        sending here is simulated too — email hosting is not connected yet, so no real emails
-        are sent. Card payments run in Stripe test mode — no real money moves.
-      </div>
       <header className="z-10 border-b border-[var(--border)] bg-[var(--bg)] pt-safe sm:sticky sm:top-0">
         <div className="mx-auto flex max-w-5xl flex-wrap items-center gap-x-3 gap-y-2 px-4 py-3">
           <p className="font-display text-xl font-extrabold leading-none">
@@ -17650,7 +17620,7 @@
       <footer className="border-t border-[var(--border)] px-4 py-6 pb-safe">
         <div className="mx-auto max-w-3xl text-sm text-[var(--dim)]">
           <p>
-            Decena Food Services — staging copy for owner review. Message us privately on
+            Decena Food Services. Message us privately on
             WhatsApp to order:{" "}
             <a
               href="https://wa.me/447506422783"
PATCHEOF
echo "== PATCH (dry run) =="
patch -p1 --fuzz=0 --batch --dry-run < /tmp/stagefix2.patch || { echo "STAGEFIX2-STOP: patch dry run failed — server files differ from the expected baseline; backups kept, nothing changed"; exit 1; }
echo "== PATCH (apply) =="
patch -p1 --fuzz=0 --batch < /tmp/stagefix2.patch || { echo "STAGEFIX2-STOP: patch failed mid-apply — restore from the .bak-stagefix2 backups"; exit 1; }
echo "removed-string counts (expect 0):"
grep -c "Invoice created (Stage 6)" client/src/App.tsx || true
grep -c "STAGING — Stage 10 test copy" client/src/App.tsx || true
grep -c "staging shop" client/src/App.tsx || true
echo "kept-string counts (expect 1):"
grep -c "Number 1 — Admin — management, reports" client/src/App.tsx
grep -c "What is in place in the shop" client/src/App.tsx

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
echo "STAGEFIX2-DONE"
