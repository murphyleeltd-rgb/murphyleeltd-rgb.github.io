#!/bin/bash
# emailfix.sh — Decena shop EMAIL FIX + cancel-clears-everything +
# full address (owner's live phone test, 2026-12-30 evening, after the
# simple flow went live: he cancelled an order and the same order
# number and basket item kept coming back; the checkout address box
# showed only the first line of his saved address; and no email ever
# arrives because the shop's email was simulation-only).
#
#   1. REAL EMAIL TRANSPORT (server/src/actions.ts): a real SMTP
#      transport (nodemailer) alongside the staging simulation. When
#      the SMTP settings are present in the server environment
#      (SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_PASS — read from the
#      shop's .env by docker compose; SMTP_FROM and SMTP_SECURE
#      optional), every email the shop already composes — order
#      confirmations, receipts, invoice emails, verification codes,
#      password resets — is actually sent, and a notification is
#      recorded delivered ONLY when the mail server accepts it, with
#      the mail server's message id stored. When the settings are
#      absent or incomplete, NOTHING changes: the staging simulation
#      runs exactly as before with its exact labelling. An SMTP
#      failure is recorded as a failure with the mail server's error
#      in the same notification row and audit trail — never marked
#      delivered. On the wire only, a real send drops the trailing
#      "(Staging: this email is simulated …)" note the composers
#      append (in a real email it would be false); the stored record
#      keeps the composed body. The emailed order confirmation and
#      the emailed receipt now carry the "Collect from:" +
#      collection-address line for Collection orders (the in-shop
#      receipt already printed it; the emails were missing it).
#      Invoice/receipt email status now records "sent" for a real
#      send instead of "sent_simulated". The on-screen verification
#      code preview behaviour is unchanged. This script contains NO
#      credentials and sets none: until SMTP settings exist in the
#      server .env, no real email can leave the shop — creating the
#      mailboxes and the domain DNS records is a separate sitting
#      with the owners.
#   2. CANCEL CLEARS EVERYTHING (client/src/App.tsx): the placed-order
#      confirmation's button is now "Cancel — clear confirmation &
#      basket": it dismisses the confirmation AND empties the basket,
#      and the dismissal is remembered on the device by order
#      reference, so the same confirmation can never come back (a
#      stale re-save or a lingering record is refused at load).
#      "Empty basket" dismisses confirmations the same way. A fresh
#      order's confirmation still shows until the customer closes it.
#   3. FULL ADDRESS: the guest and signed-in checkout address boxes
#      show 4 rows instead of 2 (display only), and when a signed-in
#      customer places a delivery order with a fuller address than
#      the one saved on their account, the fuller address is saved
#      back to the account (audit-logged) so the whole address comes
#      up in one go next time. A shorter/emptier address never
#      overwrites the saved one; Collection orders never touch it.
#
# Applies a unified patch (generated from the exact pre-change
# baseline: the local shop copy = server files after simplefix) with
# patch --fuzz=0 after a dry run; backs up every file it touches
# first (including the database, if present); rebuilds/restarts;
# self-tests; reports the SMTP state WITHOUT printing any value.
# Stops safe (EMAILFIX-STOP) if anything does not match. Prints no
# secrets. Ends EMAILFIX-DONE.
set -u
cd /root/decena-shop/shop-app || { echo "EMAILFIX-STOP: no shop dir"; exit 1; }

echo "== PRE-CHECKS =="
command -v patch >/dev/null || { echo "EMAILFIX-STOP: patch command not found"; exit 1; }
grep -q "function simulateEmailAttempt(" server/src/actions.ts || { echo "EMAILFIX-STOP: email simulation missing in server actions.ts — baseline mismatch, nothing changed"; exit 1; }
grep -q "decena-simpleflow-confirmation-" client/src/App.tsx || { echo "EMAILFIX-STOP: simple flow confirmation missing in client App.tsx — baseline mismatch, nothing changed"; exit 1; }
if grep -q "attemptEmailDelivery" server/src/actions.ts || grep -q "decena-emailfix-dismissed-confirmation-" client/src/App.tsx || grep -q '"nodemailer"' package.json; then echo "EMAILFIX-STOP: email fix already present — not applying twice"; exit 1; fi

echo "== BACKUPS =="
for F in server/src/actions.ts client/src/App.tsx package.json bun.lock; do
  cp "$F" "$F.bak-emailfix" && echo "backed up $F"
done
[ -f data/shop.db ] && cp data/shop.db data/shop.db.bak-emailfix && echo "backed up data/shop.db"

cat > /tmp/emailfix.patch <<'PATCHEOF'
--- a/server/src/actions.ts
+++ b/server/src/actions.ts
@@ -128,6 +128,7 @@
 import type { BatchItem } from "drizzle-orm/batch";
 import type { SQLiteTable } from "drizzle-orm/sqlite-core";
 import { privileged } from "@space/privileged";
+import nodemailer from "nodemailer";
 import * as schema from "./schema";
 
 // ---------------------------------------------------------------------------
@@ -1861,6 +1862,144 @@
   };
 }
 
+// ---------------------------------------------------------------------------
+// Email fix (2026-12-30 evening, owner's live-test direction): a REAL
+// SMTP transport alongside the staging simulation.
+//
+// The rule is strict in both directions:
+//   - When the SMTP settings are present in the server environment
+//     (SMTP_HOST, SMTP_PORT, SMTP_USER and SMTP_PASS all set; SMTP_FROM
+//     optional — it overrides the From address on the wire; SMTP_SECURE
+//     optional — "true"/"false", defaulting to implicit TLS on port
+//     465 and STARTTLS elsewhere), every email the shop composes is
+//     actually sent through that mail server, and the notification is
+//     recorded delivered ONLY when the server accepts the message,
+//     with the mail server's message id stored as the provider id.
+//   - When the SMTP settings are absent (or incomplete), NOTHING
+//     changes: the staging simulation below runs exactly as before and
+//     every record keeps its "staging-simulated" labelling. A partial
+//     SMTP configuration never half-sends and never claims to.
+//   - An SMTP failure is recorded as a failure with the mail server's
+//     error, in the same notification row and audit trail the
+//     simulated attempts use — never marked delivered.
+// The composed body stored on the notification row is never altered.
+// On the wire only, a real send drops the trailing "(Staging: this
+// email is simulated … no real email was sent.)" note the composers
+// append — in a real email that sentence would be false. Creating the
+// mailboxes and the domain's DNS records is a separate job with the
+// owners; until SMTP settings exist on the server, no real email can
+// leave this shop.
+// ---------------------------------------------------------------------------
+
+type SmtpConfig = {
+  host: string;
+  port: number;
+  secure: boolean;
+  user: string;
+  pass: string;
+  from: string;
+};
+
+function smtpConfigFromEnv(): SmtpConfig | null {
+  const host = (process.env.SMTP_HOST ?? "").trim();
+  const user = (process.env.SMTP_USER ?? "").trim();
+  const pass = process.env.SMTP_PASS ?? "";
+  const port = Number((process.env.SMTP_PORT ?? "").trim());
+  if (!host || !user || !pass) return null;
+  if (!Number.isInteger(port) || port < 1 || port > 65535) return null;
+  const secureRaw = (process.env.SMTP_SECURE ?? "").trim().toLowerCase();
+  const secure =
+    secureRaw === "true" || secureRaw === "1"
+      ? true
+      : secureRaw === "false" || secureRaw === "0"
+        ? false
+        : port === 465;
+  return { host, port, secure, user, pass, from: (process.env.SMTP_FROM ?? "").trim() };
+}
+
+// The exact trailing notes the email composers append while sending is
+// simulated. A real send removes them from the transmitted copy only
+// (see the transport note above); the stored body keeps them.
+const STAGING_EMAIL_SUFFIXES = [
+  " (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent, and checkout runs in Stripe test mode.)",
+  " (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)",
+];
+
+function bodyForRealSend(body: string): string {
+  let out = body;
+  for (const suffix of STAGING_EMAIL_SUFFIXES) {
+    if (out.endsWith(suffix)) out = out.slice(0, out.length - suffix.length);
+  }
+  return out;
+}
+
+// Whether a recorded notification was a REAL send: simulated sends
+// always carry a "staging-sim-email-…" provider id, real sends carry
+// the mail server's message id. Used where a status field must not
+// call a real send "simulated" (or the other way round).
+function emailWasReallySent(notification: EmailNotificationRow): boolean {
+  return (
+    notification.status === "delivered" &&
+    notification.providerMessageId !== null &&
+    !notification.providerMessageId.startsWith("staging-sim-email-")
+  );
+}
+
+// The invoice/receipt email-status value for a delivered notification:
+// "sent" for a real send, the historical "sent_simulated" otherwise.
+function deliveredEmailStatus(notification: EmailNotificationRow): string {
+  return emailWasReallySent(notification) ? "sent" : "sent_simulated";
+}
+
+type EmailAttempt =
+  | { ok: true; real: boolean; messageId: string | null }
+  | { ok: false; error: string };
+
+// One delivery attempt for a composed email. The recipient checks and
+// the staff "simulate a failed first delivery" test hook behave
+// exactly as the staging simulation always has (they run first, in
+// both modes). With no SMTP configuration the attempt is the staging
+// simulation, unchanged. With SMTP configured the message is really
+// sent; any mail-server error comes back as the failure reason.
+async function attemptEmailDelivery(
+  recipientEmail: string,
+  row: { attempts: number; simulateFailure: boolean },
+  message: { fromAddress: string; subject: string; body: string },
+): Promise<EmailAttempt> {
+  const gate = simulateEmailAttempt(recipientEmail, row);
+  if (!gate.ok) return { ok: false, error: gate.error };
+  const smtp = smtpConfigFromEnv();
+  if (!smtp) return { ok: true, real: false, messageId: null };
+  const transporter = nodemailer.createTransport({
+    host: smtp.host,
+    port: smtp.port,
+    secure: smtp.secure,
+    auth: { user: smtp.user, pass: smtp.pass },
+    connectionTimeout: 15_000,
+    greetingTimeout: 15_000,
+    socketTimeout: 20_000,
+  });
+  try {
+    const info = await transporter.sendMail({
+      from: smtp.from || message.fromAddress,
+      ...(smtp.from && smtp.from !== message.fromAddress
+        ? { replyTo: message.fromAddress }
+        : {}),
+      to: recipientEmail.trim(),
+      subject: message.subject,
+      text: bodyForRealSend(message.body),
+    });
+    return { ok: true, real: true, messageId: info.messageId ?? null };
+  } catch (err) {
+    return {
+      ok: false,
+      error: `The email could not be sent through the mail server (${smtp.host}): ${err instanceof Error ? err.message : String(err)}`,
+    };
+  } finally {
+    transporter.close();
+  }
+}
+
 // One simulated email delivery attempt. A missing or malformed recipient
 // address always fails; a row flagged simulateFailure fails on its first
 // attempt only, so a retry succeeds — the same staging rules as the
@@ -1891,12 +2030,15 @@
   return { ok: true };
 }
 
-// Creates one email notification and makes one simulated delivery
-// attempt, recording the outcome either way. Duplicate-safe: an existing
-// notification with the same idempotency key is returned unchanged
-// instead of sending again. Never throws for a delivery failure — the
-// failure is recorded on the row and in the audit log; callers wrap the
-// whole call so even an unexpected error cannot block the event itself.
+// Creates one email notification and makes one delivery attempt — a
+// real SMTP send when the mail server is configured in the server
+// environment, the staging simulation otherwise (see the transport
+// note above attemptEmailDelivery) — recording the outcome either way.
+// Duplicate-safe: an existing notification with the same idempotency
+// key is returned unchanged instead of sending again. Never throws for
+// a delivery failure — the failure is recorded on the row and in the
+// audit log; callers wrap the whole call so even an unexpected error
+// cannot block the event itself.
 async function sendEmailNotification(
   ctx: Ctx,
   args: {
@@ -1943,8 +2085,35 @@
     })
     .returning();
   if (!inserted) throw new Error("The email notification could not be created.");
-  const attempt = simulateEmailAttempt(inserted.recipientEmail, inserted);
+  const attempt = await attemptEmailDelivery(inserted.recipientEmail, inserted, {
+    fromAddress: inserted.fromAddress,
+    subject: inserted.subject,
+    body: inserted.body,
+  });
   const now = new Date();
+  if (attempt.ok && attempt.real) {
+    const [updated] = await db
+      .update(schema.emailNotifications)
+      .set({
+        status: "delivered",
+        attempts: 1,
+        providerMessageId: attempt.messageId ?? `smtp-email-${inserted.id}-1`,
+        lastError: null,
+        sentAt: now,
+        deliveredAt: now,
+        updatedAt: now,
+      })
+      .where(eq(schema.emailNotifications.id, inserted.id))
+      .returning();
+    await audit(
+      ctx,
+      args.actorUserId,
+      args.actorLabel,
+      "email_notification_sent",
+      `${EMAIL_KIND_LABELS[args.kind]} email to ${inserted.recipientLabel || inserted.recipientEmail} (${inserted.recipientEmail || "no address"}) — sent by email (real delivery through the shop's SMTP mail server).`,
+    );
+    return { notification: updated ?? inserted, duplicate: false };
+  }
   if (attempt.ok) {
     const [updated] = await db
       .update(schema.emailNotifications)
@@ -2040,13 +2209,21 @@
   const town = args.order.deliveryTown.trim()
     ? ` Delivery to ${args.order.deliveryTown.trim()}.`
     : "";
+  // Email fix (2026-12-30): a Collection order's confirmation email
+  // carries the collection address — the same "Collect from:" line the
+  // in-shop receipt prints (Simple Flow). It was missing here.
+  let collect = "";
+  if (args.order.fulfilment === "collection") {
+    const settings = await ensureShopSettings(ctx);
+    collect = ` Collect from: ${settings.collectionAddress}`;
+  }
   await sendEmailNotification(ctx, {
     userId: recipient.userId,
     recipientEmail: recipient.email,
     recipientLabel: recipient.label,
     kind: "order_confirmation",
     subject: `Your Decena order ${args.order.reference} — confirmation`,
-    body: `Thank you for your order ${args.order.reference}. We have received your order and will confirm the final price and delivery time. Items: ${args.itemsSummary}. Total £${gbpText(args.order.totalPence)}. ${delivery}${town} (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+    body: `Thank you for your order ${args.order.reference}. We have received your order and will confirm the final price and delivery time. Items: ${args.itemsSummary}. Total £${gbpText(args.order.totalPence)}. ${delivery}${town}${collect} (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
     idempotencyKey: `email:order:${args.order.id}:confirmation`,
     orderReference: args.order.reference,
     isGuest: recipient.isGuest,
@@ -4492,13 +4669,21 @@
   let emailNote = "email not attempted";
   try {
     const recipient = await orderEmailRecipient(ctx, order);
+    // Email fix (2026-12-30): the emailed receipt for a Collection
+    // order carries the same "Collect from:" line the in-shop receipt
+    // prints (Simple Flow). It was missing from this body.
+    let collectFrom = "";
+    if (order.fulfilment === "collection") {
+      const settings = await ensureShopSettings(ctx);
+      collectFrom = ` Collect from: ${settings.collectionAddress}`;
+    }
     const { notification } = await sendEmailNotification(ctx, {
       userId: recipient.userId,
       recipientEmail: recipient.email,
       recipientLabel: recipient.label,
       kind: "payment_receipt",
       subject: `Your Decena receipt ${number} — order ${order.reference}`,
-      body: `Hello ${recipient.label}, thank you — your payment for order ${order.reference} is confirmed. Receipt ${number}: ${itemsSummary}. Total paid £${gbpText(payment.amountPence)} by ${methodLabel}. Reference ${order.reference}. (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
+      body: `Hello ${recipient.label}, thank you — your payment for order ${order.reference} is confirmed. Receipt ${number}: ${itemsSummary}. Total paid £${gbpText(payment.amountPence)} by ${methodLabel}. Reference ${order.reference}.${collectFrom} (Staging: this email is simulated inside the staging copy — email hosting is not connected yet, so no real email was sent.)`,
       idempotencyKey: `email:receipt:payment:${payment.id}`,
       orderReference: order.reference,
       invoiceNumber: invoice.number,
@@ -4508,7 +4693,7 @@
     });
     const emailStatus =
       notification.status === "delivered"
-        ? "sent_simulated"
+        ? deliveredEmailStatus(notification)
         : recipient.isGuest
           ? "no_email_address"
           : "failed_see_email_log";
@@ -4518,7 +4703,9 @@
       .where(eq(schema.receipts.id, receipt.id));
     emailNote =
       notification.status === "delivered"
-        ? "receipt emailed (Stage 9, staging-simulated)"
+        ? emailWasReallySent(notification)
+          ? "receipt emailed (Stage 9, real SMTP delivery)"
+          : "receipt emailed (Stage 9, staging-simulated)"
         : `receipt email failed — recorded in the Email log with the fallback noted (${emailStatus})`;
   } catch {
     emailNote = "receipt email could not be attempted — see the Email log";
@@ -9935,6 +10122,31 @@
       }
       // The order is placed: the customer's basket is emptied.
       await db.delete(schema.baskets).where(eq(schema.baskets.userId, user.id));
+      // Full address (owner's live test, 2026-12-30): the checkout
+      // address box starts from the address saved on the account, and
+      // on his account only the first line had ever been saved, so
+      // the rest had to be typed at every checkout. When the address
+      // used for THIS delivery is fuller than the saved one, save it
+      // back to the account so next time the whole address comes up
+      // in one go. A shorter or empty address NEVER overwrites the
+      // saved one, and a Collection order (no delivery address) never
+      // touches it.
+      if (args.fulfilment === "delivery") {
+        const usedAddress = args.deliveryAddress.trim();
+        if (usedAddress.length > (user.address ?? "").trim().length) {
+          await db
+            .update(schema.users)
+            .set({ address: usedAddress })
+            .where(eq(schema.users.id, user.id));
+          await audit(
+            ctx,
+            user.id,
+            user.email,
+            "account_address_saved_from_order",
+            `Order ${reference}: the fuller delivery address used at checkout was saved to ${user.fullName}'s account, so the whole address comes up in one go next time.`,
+          );
+        }
+      }
       await audit(
         ctx,
         user.id,
@@ -10466,7 +10678,7 @@
             .set({
               emailStatus:
                 notification.status === "delivered"
-                  ? "sent_simulated"
+                  ? deliveredEmailStatus(notification)
                   : recipient.isGuest
                     ? "no_email_address"
                     : "failed_see_email_log",
@@ -10559,7 +10771,9 @@
               actorLabel: staff.email,
             });
             guestEmailStatus =
-              notification.status === "delivered" ? "sent_simulated" : "no_email_address";
+              notification.status === "delivered"
+                ? deliveredEmailStatus(notification)
+                : "no_email_address";
           }
         } catch {
           // The invoice send stands either way.
@@ -10673,7 +10887,9 @@
           actorLabel: staff.email,
         });
         customerEmailStatus =
-          notification.status === "delivered" ? "sent_simulated" : "failed_see_email_log";
+          notification.status === "delivered"
+            ? deliveredEmailStatus(notification)
+            : "failed_see_email_log";
       } catch {
         // The WhatsApp send stands either way.
       }
@@ -13561,7 +13777,11 @@
           `This email is already ${row.status}, so it will not be sent again — retrying it would send a duplicate.`,
         );
       }
-      const attempt = simulateEmailAttempt(row.recipientEmail, row);
+      const attempt = await attemptEmailDelivery(row.recipientEmail, row, {
+        fromAddress: row.fromAddress,
+        subject: row.subject,
+        body: row.body,
+      });
       const now = new Date();
       const attempts = row.attempts + 1;
       if (!attempt.ok) {
@@ -13585,7 +13805,9 @@
         .set({
           status: "delivered",
           attempts,
-          providerMessageId: `staging-sim-email-${row.id}-${attempts}`,
+          providerMessageId: attempt.real
+            ? (attempt.messageId ?? `smtp-email-${row.id}-${attempts}`)
+            : `staging-sim-email-${row.id}-${attempts}`,
           lastError: null,
           sentAt: now,
           deliveredAt: now,
@@ -13598,7 +13820,9 @@
         staff.id,
         staff.email,
         "email_notification_retried",
-        `${EMAIL_KIND_LABELS[row.kind]} email to ${row.recipientEmail} delivered on attempt ${attempts} (staging-simulated).`,
+        attempt.real
+          ? `${EMAIL_KIND_LABELS[row.kind]} email to ${row.recipientEmail} delivered on attempt ${attempts} (real delivery through the shop's SMTP mail server).`
+          : `${EMAIL_KIND_LABELS[row.kind]} email to ${row.recipientEmail} delivered on attempt ${attempts} (staging-simulated).`,
       );
       ctx.invalidateQueries();
       return { notification: toEmailNotification(updated ?? row) };
--- a/client/src/App.tsx
+++ b/client/src/App.tsx
@@ -95,6 +95,9 @@
     if (!raw) return null;
     const parsed = JSON.parse(raw) as PlacedConfirmationData;
     if (typeof parsed?.reference !== "string" || !Array.isArray(parsed?.items)) return null;
+    // Email fix (2026-12-30): a confirmation the customer has
+    // dismissed stays dismissed — it is never loaded again.
+    if (dismissedConfirmationReferences(kind).includes(parsed.reference)) return null;
     return parsed;
   } catch {
     return null;
@@ -106,13 +109,51 @@
   value: PlacedConfirmationData | null,
 ) {
   try {
-    if (value === null) window.localStorage.removeItem(PLACED_CONFIRMATION_KEY_PREFIX + kind);
-    else window.localStorage.setItem(PLACED_CONFIRMATION_KEY_PREFIX + kind, JSON.stringify(value));
+    if (value === null) {
+      window.localStorage.removeItem(PLACED_CONFIRMATION_KEY_PREFIX + kind);
+    } else if (dismissedConfirmationReferences(kind).includes(value.reference)) {
+      // A dismissed confirmation is never saved back (see below).
+      window.localStorage.removeItem(PLACED_CONFIRMATION_KEY_PREFIX + kind);
+    } else {
+      window.localStorage.setItem(PLACED_CONFIRMATION_KEY_PREFIX + kind, JSON.stringify(value));
+    }
   } catch {
     // Storage unavailable: the confirmation lasts for this visit only.
   }
 }
 
+// Email fix (2026-12-30, owner's live-test direction): "If someone
+// cancel it, it's cancel it." Cancelling/closing a placed order's
+// confirmation now clears it for good: the dismissal is remembered on
+// this device by order reference, so the same confirmation can never
+// come back — and the basket is emptied at the same time (see
+// dismissConfirmation in the basket view). A freshly placed order has
+// a brand-new reference, so its confirmation still shows as normal.
+const DISMISSED_CONFIRMATION_KEY_PREFIX = "decena-emailfix-dismissed-confirmation-";
+
+function dismissedConfirmationReferences(kind: "guest" | "account"): string[] {
+  try {
+    const raw = window.localStorage.getItem(DISMISSED_CONFIRMATION_KEY_PREFIX + kind);
+    if (!raw) return [];
+    const parsed = JSON.parse(raw) as unknown;
+    if (!Array.isArray(parsed)) return [];
+    return parsed.filter((ref): ref is string => typeof ref === "string");
+  } catch {
+    return [];
+  }
+}
+
+function markConfirmationDismissed(kind: "guest" | "account", reference: string) {
+  try {
+    const existing = dismissedConfirmationReferences(kind);
+    if (existing.includes(reference)) return;
+    const next = [...existing, reference].slice(-50);
+    window.localStorage.setItem(DISMISSED_CONFIRMATION_KEY_PREFIX + kind, JSON.stringify(next));
+  } catch {
+    // Storage unavailable: the dismissal lasts for this visit only.
+  }
+}
+
 // Traffic counting (Admin only) & product likes: an anonymous random
 // marker made in this browser and kept only in this browser. It is never
 // linked to an account, a name or any personal detail — the server stores
@@ -271,6 +312,8 @@
 // plain words for staff and customers.
 function emailStatusLabel(status: string): string {
   switch (status) {
+    case "sent":
+      return "emailed (real send — see the Email log)";
     case "sent_simulated":
       return "emailed (staging simulation — see the Email log)";
     case "failed_see_email_log":
@@ -2388,6 +2431,32 @@
       setError(err instanceof Error ? err.message : "Your basket could not be emptied."),
   });
 
+  // Email fix (2026-12-30, owner's live-test direction): cancelling a
+  // placed order's confirmation clears EVERYTHING from that order on
+  // this device — the saved confirmation (remembered as dismissed, so
+  // it can never come back) AND the basket. "If someone cancel it,
+  // it's cancel it." A freshly placed order still shows its
+  // confirmation until the customer chooses this.
+  const dismissConfirmation = (kind: "guest" | "account") => {
+    const current = kind === "guest" ? guestPlaced : placed;
+    if (current) markConfirmationDismissed(kind, current.reference);
+    if (kind === "guest") setGuestPlaced(null);
+    else setPlaced(null);
+    savePlacedConfirmation(kind, null);
+    setCheckoutOpen(false);
+    if (user) clear.mutate();
+    else onGuestBasket({});
+  };
+
+  const dismissAllConfirmations = () => {
+    if (guestPlaced) markConfirmationDismissed("guest", guestPlaced.reference);
+    if (placed) markConfirmationDismissed("account", placed.reference);
+    setGuestPlaced(null);
+    setPlaced(null);
+    savePlacedConfirmation("guest", null);
+    savePlacedConfirmation("account", null);
+  };
+
   const placeGuestOrder = useMutation({
     mutationFn: async (args: {
       guestName: string;
@@ -2635,6 +2704,9 @@
   const clearAll = () => {
     if (user) clear.mutate();
     else onGuestBasket({});
+    // Email fix (2026-12-30): emptying the basket is a cancel too —
+    // any placed-order confirmation showing goes with it, for good.
+    dismissAllConfirmations();
   };
 
   const goodsTotal = lines.reduce((sum, line) => sum + line.product.pricePence * line.quantity, 0);
@@ -2835,12 +2907,9 @@
             <button
               type="button"
               className={ghostBtn}
-              onClick={() => {
-                setGuestPlaced(null);
-                savePlacedConfirmation("guest", null);
-              }}
+              onClick={() => dismissConfirmation("guest")}
             >
-              Close this confirmation
+              Cancel — clear confirmation &amp; basket
             </button>
           </div>
         </div>
@@ -2938,12 +3007,9 @@
             <button
               type="button"
               className={ghostBtn}
-              onClick={() => {
-                setPlaced(null);
-                savePlacedConfirmation("account", null);
-              }}
+              onClick={() => dismissConfirmation("account")}
             >
-              Close this confirmation
+              Cancel — clear confirmation &amp; basket
             </button>
           </div>
         </div>
@@ -3453,7 +3519,7 @@
                         id="guest-order-address"
                         className={inputClass}
                         autoComplete="street-address"
-                        rows={2}
+                        rows={4}
                         value={guestAddress}
                         onChange={(e) => setGuestAddress(e.target.value)}
                         placeholder="House number, street, town, postcode"
@@ -3468,7 +3534,9 @@
                   <h3 className="font-display text-lg font-bold">Where is it going?</h3>
                   <p className="mt-1 text-sm text-[var(--dim)]">
                     The address for this order. It starts with the address on your account —
-                    change it here if this order is going somewhere else.
+                    change it here if this order is going somewhere else. If you type a fuller
+                    address here, it is saved to your account so the whole address comes up
+                    next time.
                   </p>
                   <div className="mt-3">
                     <label className={labelClass} htmlFor="order-delivery-address">
@@ -3479,7 +3547,7 @@
                       id="order-delivery-address"
                       className={inputClass}
                       autoComplete="street-address"
-                      rows={2}
+                      rows={4}
                       value={deliveryAddress || user.address}
                       onChange={(e) => setDeliveryAddress(e.target.value)}
                       placeholder="House number, street, town, postcode"
--- a/package.json
+++ b/package.json
@@ -17,6 +17,7 @@
     "@libsql/client": "0.14.0",
     "@tanstack/react-query": "5.100.10",
     "drizzle-orm": "0.45.2",
+    "nodemailer": "^11.4.1",
     "pdfjs-dist": "5.4.624",
     "react": "19.2.5",
     "react-dom": "19.2.5",
@@ -25,6 +26,7 @@
   },
   "devDependencies": {
     "@types/bun": "1.4.2",
+    "@types/nodemailer": "^8.0.2",
     "@types/react": "19.2.14",
     "@types/react-dom": "19.2.3",
     "bun-plugin-tailwind": "0.0.15",
--- a/bun.lock
+++ b/bun.lock
@@ -9,6 +9,7 @@
         "@libsql/client": "0.14.0",
         "@tanstack/react-query": "5.100.10",
         "drizzle-orm": "0.45.2",
+        "nodemailer": "^11.4.1",
         "pdfjs-dist": "5.4.624",
         "react": "19.2.5",
         "react-dom": "19.2.5",
@@ -17,6 +18,7 @@
       },
       "devDependencies": {
         "@types/bun": "1.4.2",
+        "@types/nodemailer": "^8.0.2",
         "@types/react": "19.2.14",
         "@types/react-dom": "19.2.3",
         "bun-plugin-tailwind": "0.0.15",
@@ -107,6 +109,8 @@
 
     "@types/node": ["@types/node@26.6.12", "", { "dependencies": { "undici-types": "~8.9.0" } }, "sha512-h66s0eBOU3ft10iH445vz5xkINr7pxStqYUwrKDsTPlSFX8cpr95NvPL7//EXRZSWHAS5lhQMp+sRWO5a3teXg=="],
 
+    "@types/nodemailer": ["@types/nodemailer@8.0.2", "", { "dependencies": { "@types/node": "*" } }, "sha512-c7M5ox8p0nEOfbJ2E9Qcmt8/QCu/VzsiAhzBiZbvky2PhKZDHpKB3sQHBM5MEZNkCfBOaS6S9//AGPRTNB7IaA=="],
+
     "@types/react": ["@types/react@19.2.14", "", { "dependencies": { "csstype": "^3.2.2" } }, "sha512-ilcTH/UniCkMdtexkoCN0bI7pMcJDvmQFPvuPvmEaYA/NSfFTAgdUSLAoVjaRJm7+6PvcM+q1zYOwS4wTYMF9w=="],
 
     "@types/react-dom": ["@types/react-dom@19.2.3", "", { "peerDependencies": { "@types/react": "^19.2.0" } }, "sha512-jp2L/eY6fn+KgVVQAOqYItbF0VY/YApe5Mz2F0aykSO8gx31bYCZyvSeYxCHKvzHG5eZjc+zyaS5BrBWya2+kQ=="],
@@ -179,6 +183,8 @@
 
     "node-readable-to-web-readable-stream": ["node-readable-to-web-readable-stream@0.4.2", "", {}, "sha512-/cMZNI34v//jUTrI+UIo4ieHAB5EZRY/+7OmXZgBxaWBMcW2tGdceIw06RFxWxrKZ5Jp3sI2i5TsRo+CBhtVLQ=="],
 
+    "nodemailer": ["nodemailer@11.4.1", "", {}, "sha512-Vfj6SpGMgdMBoWm9YD3Z90aNNc8Aln5fUYFeaBebKzcAsgTJ1oBqqW/QqtQOHVbBlyMkl+6W/1ms2B7tz7K+zg=="],
+
     "object-assign": ["object-assign@4.1.1", "", {}, "sha512-rJgTQnkUnH1sFw8yT6VSU3zD3sWmu6sZhIseY8VX+GRu3P6F7Fu+JNDoXfklElbLJSnc3FUQHVe4cU5hj+BcUg=="],
 
     "pdfjs-dist": ["pdfjs-dist@5.4.624", "", { "optionalDependencies": { "@napi-rs/canvas": "^0.1.88", "node-readable-to-web-readable-stream": "^0.4.2" } }, "sha512-sm6TxKTtWv1Oh6n3C6J6a8odejb5uO4A4zo/2dgkHuC0iu8ZMAXOezEODkVaoVp8nX1Xzr+0WxFJJmUr45hQzg=="],
PATCHEOF
echo "== PATCH (dry run) =="
patch -p1 --fuzz=0 --batch --dry-run < /tmp/emailfix.patch || { echo "EMAILFIX-STOP: patch dry run failed — server files differ from the expected baseline; backups kept, nothing changed"; exit 1; }
echo "== PATCH (apply) =="
patch -p1 --fuzz=0 --batch < /tmp/emailfix.patch || { echo "EMAILFIX-STOP: patch failed mid-apply — restore from the .bak-emailfix backups"; exit 1; }
grep -c "attemptEmailDelivery" server/src/actions.ts
grep -c "decena-emailfix-dismissed-confirmation-" client/src/App.tsx
grep -c '"nodemailer"' package.json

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

echo "== SMTP STATE (setting names only — values are never printed) =="
SMTP_FOUND=0
SMTP_MISSING=0
for V in SMTP_HOST SMTP_PORT SMTP_USER SMTP_PASS; do
  if [ -f .env ] && grep -q "^$V=." .env; then
    echo "$V: set in .env"
    SMTP_FOUND=$((SMTP_FOUND+1))
  else
    echo "$V: NOT set"
    SMTP_MISSING=$((SMTP_MISSING+1))
  fi
done
if [ "$SMTP_MISSING" -eq 0 ]; then
  echo "SMTP STATE: all 4 settings found — REAL email sending is ON for the shop (sends are recorded delivered only when the mail server accepts them)."
elif [ "$SMTP_FOUND" -eq 0 ]; then
  echo "SMTP STATE: no SMTP settings found — real email sending is OFF. The shop keeps its staging simulation and its honest 'simulated' labelling. Nothing was claimed sent."
else
  echo "SMTP STATE: only $SMTP_FOUND of the 4 settings found — real email sending stays OFF (all 4 are needed) and the staging simulation keeps running. Nothing was claimed sent."
fi
echo "EMAILFIX-DONE"
