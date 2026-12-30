#!/bin/bash
# paynowfix.sh — Decena shop TWO WAYS to pay + Regular customer mark
# (owner decision 2026-12-30 ~15:34-15:37, confirmed 15:36).
#
#   Way 1 (NEW) Pay now at checkout: a customer who chooses a card/online
#   way AND "Pay now" gets the order's automatic invoice auto-approved
#   server-side at order placement (approvedByLabel "Auto-approved at
#   checkout — customer chose Pay now", audit event
#   invoice_auto_approved_pay_now), so the existing Stripe checkout /
#   signed webhook (incl. the payfix2 fallback) / automatic receipt
#   machinery works unchanged with no staff-approval wait.
#   Way 2 (UNCHANGED) Order now, pay later: invoice stays a draft until
#   staff approve it, then the customer pays from the payment link, or
#   pays on delivery. Pay on delivery is unchanged.
#   Regular customers (NEW): users.is_regular (migration 0041, additive,
#   default false) — set/removable ONLY by staff/Admin via the new
#   staffSetRegularCustomer action (audit-logged). Only marked Regulars
#   may choose pay-later online at checkout; the server refuses it for
#   everyone else (guests included). Staff see a Regular badge on the
#   customer list and on Regulars' orders.
#   Also includes one type-only tightening inside the payfix2 fallback
#   (candidates[0] via a named variable; logic identical).
#
# Applies unified patches (generated from the exact pre-change server
# baseline: the 2026-12-28 install tarball files + payfix2) with patch
# --fuzz=0 after a dry run; backs up every file it touches first
# (including the database); adds migration 0041 and its journal entry;
# rebuilds/restarts; self-tests. Stops safe (PAYNOW-STOP) if anything
# does not match. Prints no secrets. Ends PAYNOW-DONE.
set -u
cd /root/decena-shop/shop-app || { echo "PAYNOW-STOP: no shop dir"; exit 1; }

echo "== PRE-CHECKS =="
command -v patch >/dev/null || { echo "PAYNOW-STOP: patch command not found"; exit 1; }
grep -q "Fallback (fixed 2026-12-29)" server/src/actions.ts || { echo "PAYNOW-STOP: payfix2 fallback missing in server actions.ts — baseline mismatch, nothing changed"; exit 1; }
if grep -q "paymentTimingEnum" server/src/actions.ts || grep -q "is_regular" server/src/schema.ts; then echo "PAYNOW-STOP: pay-now change already present — not applying twice"; exit 1; fi
if [ -e drizzle/0041_regular_customer_flag.sql ]; then echo "PAYNOW-STOP: migration 0041 already present — not applying twice"; exit 1; fi

echo "== BACKUPS =="
for F in server/src/actions.ts server/src/schema.ts client/src/App.tsx runtime/db.ts drizzle/meta/_journal.json; do
  cp "$F" "$F.bak-paynow" && echo "backed up $F"
done
[ -f data/shop.db ] && cp data/shop.db data/shop.db.bak-paynow && echo "backed up data/shop.db"

cat > /tmp/paynow.patch <<'PATCHEOF'
--- a/server/src/actions.ts
+++ b/server/src/actions.ts
@@ -499,6 +499,7 @@
   postcode: z.string(),
   role: z.enum(["customer", "staff", "admin"]),
   whatsappConsent: z.boolean(),
+  isRegular: z.boolean(),
   emailVerified: z.boolean(),
   phoneVerified: z.boolean(),
   createdAt: z.string(),
@@ -516,6 +517,7 @@
     postcode: row.postcode,
     role: row.role,
     whatsappConsent: row.whatsappConsent,
+    isRegular: row.isRegular,
     emailVerified: row.emailVerifiedAt !== null,
     phoneVerified: row.phoneVerifiedAt !== null,
     createdAt: row.createdAt.toISOString(),
@@ -2160,6 +2162,10 @@
   // the Order changes & deliveries section, so staff can badge it TEST
   // wherever it appears.
   isTestOrder: z.boolean(),
+  // Regular customer mark (2026-12-30): true when the account behind
+  // this order is marked Regular by staff/Admin, so staff see a Regular
+  // badge on the order. Guests are never Regulars.
+  customerIsRegular: z.boolean(),
   // The way the customer chose to pay at the basket checkout ("" when
   // they did not choose there — e.g. a staff-keyed WhatsApp order).
   paymentChoice: z.string(),
@@ -2281,6 +2287,7 @@
     source: row.source,
     paymentStatus: row.paymentStatus,
     isTestOrder: row.isTestOrder,
+    customerIsRegular: isGuest ? false : (customer?.isRegular ?? false),
     paymentChoice: row.paymentChoice,
     deliveryTown: row.deliveryTown,
     deliveryNote: row.deliveryNote,
@@ -2649,6 +2656,68 @@
 }
 
 // ---------------------------------------------------------------------------
+// Two ways to pay (owner decision, 2026-12-30): at the basket checkout the
+// customer explicitly chooses WHEN to pay, on top of HOW to pay.
+//
+//   Way 1 — Pay now: the customer picks a card/online way to pay and can
+//   pay IMMEDIATELY, with no staff/Admin invoice-approval wait. To make
+//   that work with the existing Stage 6/7 machinery unchanged (payment is
+//   only ever opened against an approved invoice), the order's automatic
+//   first invoice is auto-approved here, server-side, at the moment the
+//   order is placed. The approval is recorded honestly: approvedByLabel
+//   says it was auto-approved at checkout because the customer chose
+//   Pay now, and the audit log carries an invoice_auto_approved_pay_now
+//   entry. Nothing else changes: the Stripe hosted checkout, the signed
+//   webhook confirmation (including the payfix2 fallback), the automatic
+//   receipt and the staff order card all work exactly as before.
+//
+//   Way 2 — Order now, pay later / on delivery: the invoice stays a
+//   draft, exactly as before, until staff approve it; the customer then
+//   pays from the payment link, or pays on delivery. Unchanged.
+//
+// Pay on delivery is never a Pay now order, whatever timing was sent.
+const paymentTimingEnum = z.enum(["pay_now", "pay_later"]);
+
+export type PaymentTiming = z.infer<typeof paymentTimingEnum>;
+
+function isPayNowOrder(args: {
+  paymentTiming?: string;
+  paymentChoice?: string;
+}): boolean {
+  return args.paymentTiming === "pay_now" && args.paymentChoice !== "pay_on_delivery";
+}
+
+async function autoApprovePayNowInvoice(
+  ctx: Ctx,
+  args: {
+    invoice: InvoiceRow;
+    actorUserId: number | null;
+    actorLabel: string;
+  },
+): Promise<InvoiceRow> {
+  const db = ctx.db<typeof schema>();
+  if (args.invoice.status !== "draft") return args.invoice;
+  const [updated] = await db
+    .update(schema.invoices)
+    .set({
+      status: "approved",
+      approvedByLabel: "Auto-approved at checkout — customer chose Pay now",
+      approvedAt: new Date(),
+    })
+    .where(eq(schema.invoices.id, args.invoice.id))
+    .returning();
+  if (!updated) return args.invoice;
+  await audit(
+    ctx,
+    args.actorUserId,
+    args.actorLabel,
+    "invoice_auto_approved_pay_now",
+    `Invoice ${args.invoice.number} for order ${args.invoice.orderReference} auto-approved at checkout — the customer chose Pay now (Way 1), so no staff approval wait. Total £${gbpText(args.invoice.totalPence)}.`,
+  );
+  return updated;
+}
+
+// ---------------------------------------------------------------------------
 // Stage 10: order changes, digital packing and delivery management.
 //
 // Order changes: a signed-in customer — or a guest using their order's
@@ -4731,12 +4800,13 @@
             eq(schema.payments.currency, record.currency),
           ),
         );
-      if (candidates.length === 1) {
+      const candidate = candidates.length === 1 ? candidates[0] : undefined;
+      if (candidate) {
         await db
           .update(schema.payments)
           .set({ providerRef: record.stripeSessionId, updatedAt: new Date() })
-          .where(eq(schema.payments.id, candidates[0].id));
-        payment = { ...candidates[0], providerRef: record.stripeSessionId };
+          .where(eq(schema.payments.id, candidate.id));
+        payment = { ...candidate, providerRef: record.stripeSessionId };
       }
     }
   }
@@ -9192,7 +9262,7 @@
 
   createGuestOrder: defineAction({
     description:
-      "Guest ordering (no account): places an order from the basket checkout with only the guest's name, mobile/WhatsApp number and delivery town — no account is created and no password is asked. The server prices every line from the products' current prices, checks stock, adds cutting at £2 per box, and applies the delivery rules (free over £100; at £100 or under the charge stays 'to be confirmed' for staff). The way the guest chose to pay at the checkout (card, Apple Pay, Google Pay, Klarna, Clearpay, PayPal or pay on delivery) is saved on the order, shown to staff on the order card, and carried through so the payment step opens with it already selected once staff approve the invoice. The order is stored as a guest order (no account) so it appears in the staff dashboard as unpaid, separate from every customer's private account, and an order alert with its details is automatically created for the business WhatsApp number +44 7506 422783 through the Stage 4 system (simulated on staging). The deliveryNote carries anything the guest wrote in the basket's write-in box ('Anything else you need? Write it here'); it is stored on the order, shown to staff on the order card and included in the business WhatsApp alert. Audit-logged.",
+      "Guest ordering (no account): places an order from the basket checkout with only the guest's name, mobile/WhatsApp number and delivery town — no account is created and no password is asked. The server prices every line from the products' current prices, checks stock, adds cutting at £2 per box, and applies the delivery rules (free over £100; at £100 or under the charge stays 'to be confirmed' for staff). The way the guest chose to pay at the checkout (card, Apple Pay, Google Pay, Klarna, Clearpay, PayPal or pay on delivery) is saved on the order, shown to staff on the order card, and carried through so the payment step opens with it already selected. Two ways to pay (2026-12-30): if the guest also chose Pay now (paymentTiming 'pay_now') with a card/online way, the automatic invoice is auto-approved at order placement (recorded as auto-approved at checkout, audit-logged) and the guest can pay immediately from the payment link returned in the response; otherwise the invoice stays a draft until staff approve it (Way 2), or the guest pays on delivery. The order is stored as a guest order (no account) so it appears in the staff dashboard as unpaid, separate from every customer's private account, and an order alert with its details is automatically created for the business WhatsApp number +44 7506 422783 through the Stage 4 system (simulated on staging). The deliveryNote carries anything the guest wrote in the basket's write-in box ('Anything else you need? Write it here'); it is stored on the order, shown to staff on the order card and included in the business WhatsApp alert. Audit-logged.",
     request: z.object({
       guestName: z.string().trim().min(2).max(120),
       guestPhone: z.string().trim().min(7).max(30),
@@ -9209,6 +9279,7 @@
       cuttingBoxes: z.number().int().min(0).max(200).default(0),
       deliveryNote: z.string().trim().max(500).default(""),
       paymentChoice: checkoutPaymentChoiceEnum.optional(),
+      paymentTiming: paymentTimingEnum.optional(),
     }),
     response: z.object({
       reference: z.string(),
@@ -9216,12 +9287,20 @@
       itemsPence: z.number(),
       cuttingPence: z.number(),
       deliveryPence: z.number().nullable(),
+      payNow: z.boolean(),
+      invoiceNumber: z.string().nullable(),
+      paymentLink: z.string().nullable(),
     }),
     async handler(ctx, args) {
       const db = ctx.db<typeof schema>();
       if (!TOWNS.includes(args.deliveryTown)) {
         throw new Error("Choose one of the delivery towns.");
       }
+      if (args.paymentTiming === "pay_later" && args.paymentChoice && args.paymentChoice !== "pay_on_delivery") {
+        throw new Error(
+          "Order now, pay later is for Decena Regular customers with an account — please choose Pay now, or pay on delivery.",
+        );
+      }
       const phoneDigits = args.guestPhone.replace(/\D/g, "");
       if (phoneDigits.length < 10 || phoneDigits.length > 15) {
         throw new Error(
@@ -9325,13 +9404,28 @@
       // The guest order goes straight to the business WhatsApp number as
       // Stage 6: the guest order's first invoice version is created
       // automatically too (no account — the invoice is keyed to the order).
+      // Two ways to pay (2026-12-30): if the guest chose Pay now with a
+      // card/online way, that invoice is auto-approved at once so the
+      // guest can pay straight away from the payment link — no staff
+      // approval wait. Otherwise it stays a draft for Way 2.
+      let guestInvoice: InvoiceRow | null = null;
       try {
-        await createInvoiceVersion(ctx, {
+        guestInvoice = await createInvoiceVersion(ctx, {
           order,
           actorUserId: null,
           actorLabel: `Guest: ${args.guestName}`,
           automatic: true,
         });
+        if (
+          guestInvoice &&
+          isPayNowOrder({ paymentTiming: args.paymentTiming, paymentChoice: args.paymentChoice })
+        ) {
+          guestInvoice = await autoApprovePayNowInvoice(ctx, {
+            invoice: guestInvoice,
+            actorUserId: null,
+            actorLabel: `Guest: ${args.guestName}`,
+          });
+        }
       } catch {
         // The order is saved either way; staff can generate the invoice
         // from the order card.
@@ -9392,19 +9486,31 @@
         // The order is saved either way.
       }
       ctx.invalidateQueries();
-      return { reference, totalPence, itemsPence, cuttingPence, deliveryPence };
+      return {
+        reference,
+        totalPence,
+        itemsPence,
+        cuttingPence,
+        deliveryPence,
+        payNow:
+          guestInvoice !== null &&
+          isPayNowOrder({ paymentTiming: args.paymentTiming, paymentChoice: args.paymentChoice }),
+        invoiceNumber: guestInvoice?.number ?? null,
+        paymentLink: guestInvoice?.paymentLink ?? null,
+      };
     },
   }),
 
   placeOrder: defineAction({
     description:
-      "Basket checkout (signed-in customer): places an order from the customer's own saved basket at the checkout step. The server reads the basket itself (never trusting the browser), prices every line from the products' current prices, checks stock, adds cutting at £2 per box, and applies the delivery rules (free over £100; at £100 or under the charge stays 'to be confirmed' for staff). The way the customer chose to pay at the checkout (card, Apple Pay, Google Pay, Klarna, Clearpay, PayPal or pay on delivery) is saved on the order, shown to staff on the order card, and carried through so the payment step opens with it already selected once staff approve the invoice. The order starts 'new' and 'unpaid', its first invoice version is created automatically (Stage 6), an order alert is created for the business WhatsApp number +44 7506 422783 through the Stage 4 system (simulated on staging), and the customer's basket is emptied. The deliveryNote carries anything the customer wrote in the basket's write-in box ('Anything else you need? Write it here' — an item they could not find, a swap, or their order in their own words); it is stored on the order, shown to staff on the order card and included in the business WhatsApp alert. Audit-logged.",
+      "Basket checkout (signed-in customer): places an order from the customer's own saved basket at the checkout step. The server reads the basket itself (never trusting the browser), prices every line from the products' current prices, checks stock, adds cutting at £2 per box, and applies the delivery rules (free over £100; at £100 or under the charge stays 'to be confirmed' for staff). The way the customer chose to pay at the checkout (card, Apple Pay, Google Pay, Klarna, Clearpay, PayPal or pay on delivery) is saved on the order, shown to staff on the order card, and carried through so the payment step opens with it already selected. Two ways to pay (2026-12-30): if the customer also chose Pay now (paymentTiming 'pay_now') with a card/online way, the automatic invoice is auto-approved at order placement (recorded as auto-approved at checkout, audit-logged) and the customer can pay immediately; otherwise the invoice stays a draft until staff approve it (Way 2), or the customer pays on delivery. The order starts 'new' and 'unpaid', its first invoice version is created automatically (Stage 6), an order alert is created for the business WhatsApp number +44 7506 422783 through the Stage 4 system (simulated on staging), and the customer's basket is emptied. The deliveryNote carries anything the customer wrote in the basket's write-in box ('Anything else you need? Write it here' — an item they could not find, a swap, or their order in their own words); it is stored on the order, shown to staff on the order card and included in the business WhatsApp alert. Audit-logged.",
     request: z.object({
       token: z.string().min(1),
       deliveryTown: z.string().trim().min(1).max(60),
       cuttingBoxes: z.number().int().min(0).max(200).default(0),
       deliveryNote: z.string().trim().max(500).default(""),
       paymentChoice: checkoutPaymentChoiceEnum,
+      paymentTiming: paymentTimingEnum.optional(),
     }),
     response: z.object({
       reference: z.string(),
@@ -9412,10 +9518,22 @@
       itemsPence: z.number(),
       cuttingPence: z.number(),
       deliveryPence: z.number().nullable(),
+      payNow: z.boolean(),
+      invoiceNumber: z.string().nullable(),
+      paymentLink: z.string().nullable(),
     }),
     async handler(ctx, args) {
       const user = await requireUser(ctx, args.token);
       const db = ctx.db<typeof schema>();
+      if (
+        args.paymentTiming === "pay_later" &&
+        args.paymentChoice !== "pay_on_delivery" &&
+        !user.isRegular
+      ) {
+        throw new Error(
+          "Order now, pay later is for Decena Regular customers — please choose Pay now, or pay on delivery.",
+        );
+      }
       if (!TOWNS.includes(args.deliveryTown)) {
         throw new Error("Choose one of the delivery towns.");
       }
@@ -9512,13 +9630,29 @@
       );
       // Stage 6: the order's first invoice version is created
       // automatically too. A failure here never blocks the order itself.
+      // Two ways to pay (2026-12-30): if the customer chose Pay now with
+      // a card/online way, that invoice is auto-approved at once so the
+      // customer can pay straight away — no staff approval wait.
+      // Otherwise it stays a draft for Way 2 (staff approve, then pay
+      // from the link, or pay on delivery).
+      let placedInvoice: InvoiceRow | null = null;
       try {
-        await createInvoiceVersion(ctx, {
+        placedInvoice = await createInvoiceVersion(ctx, {
           order,
           actorUserId: user.id,
           actorLabel: user.email,
           automatic: true,
         });
+        if (
+          placedInvoice &&
+          isPayNowOrder({ paymentTiming: args.paymentTiming, paymentChoice: args.paymentChoice })
+        ) {
+          placedInvoice = await autoApprovePayNowInvoice(ctx, {
+            invoice: placedInvoice,
+            actorUserId: user.id,
+            actorLabel: user.email,
+          });
+        }
       } catch {
         try {
           await audit(
@@ -9584,7 +9718,18 @@
         // The order is saved either way; the failure is in the Email log.
       }
       ctx.invalidateQueries();
-      return { reference, totalPence, itemsPence, cuttingPence, deliveryPence };
+      return {
+        reference,
+        totalPence,
+        itemsPence,
+        cuttingPence,
+        deliveryPence,
+        payNow:
+          placedInvoice !== null &&
+          isPayNowOrder({ paymentTiming: args.paymentTiming, paymentChoice: args.paymentChoice }),
+        invoiceNumber: placedInvoice?.number ?? null,
+        paymentLink: placedInvoice?.paymentLink ?? null,
+      };
     },
   }),
 
@@ -12182,6 +12327,49 @@
     },
   }),
 
+  staffSetRegularCustomer: defineAction({
+    description:
+      "Staff/Admin only (2026-12-30): sets or removes the Regular customer mark on a customer account. Madam's known regulars are marked Regular; only staff/Admin can do this — a customer can never claim it at registration or in their own account settings (register and updateProfile do not accept the field). Only accounts with the customer role can be marked. A marked Regular may choose Order now, pay later at checkout; the mark is shown as a badge in the staff customer list and on their orders. Audit-logged.",
+    request: z.object({
+token: z.string().min(1),
+      userId: z.number().int().positive(),
+      isRegular: z.boolean(),
+    }),
+    response: z.object({ user: publicUserSchema }),
+    async handler(ctx, args) {
+      const staff = await requireStaff(ctx, args.token);
+      const db = ctx.db<typeof schema>();
+      const [target] = await db
+        .select()
+        .from(schema.users)
+        .where(eq(schema.users.id, args.userId))
+        .limit(1);
+      if (!target) {
+        throw new Error("That account no longer exists.");
+      }
+      if (target.role !== "customer") {
+        throw new Error("Only customer accounts can be marked as a Regular customer.");
+      }
+      const [updated] = await db
+        .update(schema.users)
+        .set({ isRegular: args.isRegular })
+        .where(eq(schema.users.id, args.userId))
+        .returning();
+      if (!updated) {
+        throw new Error("The Regular mark could not be saved. Please try again.");
+      }
+      await audit(
+        ctx,
+        staff.id,
+        staff.email,
+        "regular_customer_changed",
+        `${target.fullName} (${target.email}) ${args.isRegular ? "marked as a Regular customer" : "had the Regular customer mark removed"} by ${staff.email}.`,
+      );
+      ctx.invalidateQueries();
+      return { user: toPublicUser(updated) };
+    },
+  }),
+
   adminSetRole: defineAction({
     description:
       "Admin only (Stage 8): changes another account's role between customer, staff and Admin. Only an Admin can make someone an Admin or remove an Admin. An Admin cannot change their own role, and the last remaining Admin cannot be removed from Admin. Taking staff-level access away (staff or Admin → customer) immediately deletes every session on that account — visit-only and remembered sign-ins on every phone. The change is audit-logged.",
--- a/server/src/schema.ts
+++ b/server/src/schema.ts
@@ -201,6 +201,11 @@
   passwordSalt: text("password_salt").notNull(),
   role: text("role", { enum: ["customer", "staff", "admin"] }).notNull().default("customer"),
   whatsappConsent: integer("whatsapp_consent", { mode: "boolean" }).notNull().default(false),
+  // Regular customer mark (2026-12-30): Madam's known regulars. Set or
+  // removed ONLY by staff/Admin (staffSetRegularCustomer) — never by the
+  // customer. A marked Regular may choose pay-later at checkout; everyone
+  // else pays now online (or pays on delivery). Additive, defaults false.
+  isRegular: integer("is_regular", { mode: "boolean" }).notNull().default(false),
   emailVerifiedAt: integer("email_verified_at", { mode: "timestamp_ms" }),
   phoneVerifiedAt: integer("phone_verified_at", { mode: "timestamp_ms" }),
   privacyAcceptedAt: integer("privacy_accepted_at", { mode: "timestamp_ms" })
--- a/client/src/App.tsx
+++ b/client/src/App.tsx
@@ -1878,6 +1878,11 @@
   const [guestPhone, setGuestPhone] = useState("");
   const [checkoutOpen, setCheckoutOpen] = useState(false);
   const [payChoice, setPayChoice] = useState<CheckoutChoiceKey | null>(null);
+  // Two ways to pay (2026-12-30): WHEN to pay, on top of HOW to pay.
+  // "pay_now" = pay straight away online (invoice auto-approved at
+  // checkout); "pay_later" = order first, staff approve the invoice,
+  // then pay from the link — or pay on delivery.
+  const [payTiming, setPayTiming] = useState<"pay_now" | "pay_later">("pay_now");
   const [orderNote, setOrderNote] = useState("");
   const [checkoutError, setCheckoutError] = useState("");
   const [quickSendError, setQuickSendError] = useState("");
@@ -1887,6 +1892,9 @@
     deliveryPence: number | null;
     paymentChoice: string;
     note: string;
+    payNow: boolean;
+    invoiceNumber: string | null;
+    paymentLink: string | null;
   } | null>(null);
   const [placed, setPlaced] = useState<{
     reference: string;
@@ -1894,6 +1902,9 @@
     deliveryPence: number | null;
     paymentChoice: string;
     note: string;
+    payNow: boolean;
+    invoiceNumber: string | null;
+    paymentLink: string | null;
   } | null>(null);
 
   // When an order is placed (from the checkout or from the Send button
@@ -1936,6 +1947,7 @@
       cuttingBoxes: number;
       deliveryNote: string;
       paymentChoice: CheckoutChoiceKey;
+      paymentTiming: "pay_now" | "pay_later";
     }) => await api.createGuestOrder(args),
     onSuccess: (result, args) => {
       setCheckoutError("");
@@ -1945,6 +1957,9 @@
         deliveryPence: result.deliveryPence,
         paymentChoice: args.paymentChoice,
         note: args.deliveryNote,
+        payNow: result.payNow,
+        invoiceNumber: result.invoiceNumber,
+        paymentLink: result.paymentLink,
       });
       setCheckoutOpen(false);
       onGuestBasket({});
@@ -1959,6 +1974,7 @@
       cuttingBoxes: number;
       deliveryNote: string;
       paymentChoice: CheckoutChoiceKey;
+      paymentTiming: "pay_now" | "pay_later";
     }) =>
       await api.placeOrder({
         token,
@@ -1966,6 +1982,7 @@
         cuttingBoxes: args.cuttingBoxes,
         deliveryNote: args.deliveryNote,
         paymentChoice: args.paymentChoice,
+        paymentTiming: args.paymentTiming,
       }),
     onSuccess: (result, args) => {
       setCheckoutError("");
@@ -1975,6 +1992,9 @@
         deliveryPence: result.deliveryPence,
         paymentChoice: args.paymentChoice,
         note: args.deliveryNote,
+        payNow: result.payNow,
+        invoiceNumber: result.invoiceNumber,
+        paymentLink: result.paymentLink,
       });
       setCheckoutOpen(false);
       queryClient.invalidateQueries({ queryKey: ["basket", token] });
@@ -2007,6 +2027,7 @@
         cuttingBoxes,
         deliveryNote: orderNote.trim(),
         paymentChoice: payChoice,
+        paymentTiming: payChoice === "pay_on_delivery" ? "pay_later" : payTiming,
       });
       return;
     }
@@ -2027,6 +2048,7 @@
       cuttingBoxes,
       deliveryNote: orderNote.trim(),
       paymentChoice: payChoice,
+      paymentTiming: payChoice === "pay_on_delivery" ? "pay_later" : payTiming,
     });
   };
 
@@ -2174,8 +2196,9 @@
       {guestPlaced && (
         <div id="basket-order-confirmation" role="status" className="mt-6 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-5">
           <h2 className="font-display text-xl font-bold">Thank you — your order is in</h2>
-          <p className="mt-2">
-            Your order reference is <strong>{guestPlaced.reference}</strong>. Total{" "}
+          <p className="mt-2 text-lg">
+            Your order number is{" "}
+            <strong className="font-display text-2xl font-extrabold">{guestPlaced.reference}</strong>. Total{" "}
             <strong>{gbp(guestPlaced.totalPence)}</strong>
             {guestPlaced.deliveryPence === 0
               ? " with free delivery (over £100)."
@@ -2203,18 +2226,38 @@
               </strong>
               {guestPlaced.paymentChoice === "pay_on_delivery"
                 ? " — you will pay cash or card when your order is delivered."
-                : " — when staff approve your invoice, the payment opens with that way already chosen."}
+                : guestPlaced.payNow
+                  ? " — you chose Pay now, so your invoice is already approved and your payment opens with that way already chosen. No waiting for staff."
+                  : " — you chose order now, pay later, so when staff approve your invoice, the payment opens with that way already chosen."}
+            </p>
+          )}
+          {guestPlaced.payNow && guestPlaced.paymentLink ? (
+            <div className="mt-3 rounded-[var(--radius)] bg-[var(--surface-alt)] p-3">
+              <p className="text-sm">
+                <strong>Pay now — no waiting:</strong> your invoice{" "}
+                {guestPlaced.invoiceNumber} is already approved. This is your secure
+                payment link:
+              </p>
+              <p className="mt-2 break-all font-medium">{guestPlaced.paymentLink}</p>
+              <p className="mt-2 text-sm text-[var(--dim)]">
+                Keep it safe — it is your proof of this order. Go to the Sign in page, paste
+                the whole link into “Ordered without an account? Pay your invoice here”, and
+                tap your way to pay to pay at the secure Stripe checkout — the money goes
+                straight to Decena. As soon as you have paid, your order shows Paid and your
+                receipt is issued in the shop. Or choose pay on delivery there instead.
+              </p>
+            </div>
+          ) : (
+            <p className="mt-2 text-sm text-[var(--dim)]">
+              <strong className="text-[var(--text)]">How paying works:</strong> when staff
+              approve your invoice, they send its secure payment link to the mobile / WhatsApp
+              number you gave. Paste that link into “Ordered without an account? Pay your invoice
+              here” on the Sign in page and tap <strong className="text-[var(--text)]">Pay
+              now</strong> to pay by card, Apple Pay, Google Pay, Klarna, Clearpay or PayPal at
+              the secure Stripe checkout — the money goes straight to Decena. Or choose pay on
+              delivery there (cash or card at the door) instead.
             </p>
           )}
-          <p className="mt-2 text-sm text-[var(--dim)]">
-            <strong className="text-[var(--text)]">How paying works:</strong> when staff
-            approve your invoice, they send its secure payment link to the mobile / WhatsApp
-            number you gave. Paste that link into “Ordered without an account? Pay your invoice
-            here” on the Sign in page and tap <strong className="text-[var(--text)]">Pay
-            now</strong> to pay by card, Apple Pay, Google Pay, Klarna, Clearpay or PayPal at
-            the secure Stripe checkout — the money goes straight to Decena. Or choose pay on
-            delivery there (cash or card at the door) instead.
-          </p>
           <div className="mt-4">
             <p className="text-sm font-semibold">Tell a friend about Decena</p>
             <div className="mt-2">
@@ -2233,8 +2276,9 @@
       {placed && (
         <div id="basket-order-confirmation" role="status" className="mt-6 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-5">
           <h2 className="font-display text-xl font-bold">Thank you — your order is in</h2>
-          <p className="mt-2">
-            Your order reference is <strong>{placed.reference}</strong>. Total{" "}
+          <p className="mt-2 text-lg">
+            Your order number is{" "}
+            <strong className="font-display text-2xl font-extrabold">{placed.reference}</strong>. Total{" "}
             <strong>{gbp(placed.totalPence)}</strong>
             {placed.deliveryPence === 0
               ? " with free delivery (over £100)."
@@ -2261,7 +2305,9 @@
               </strong>
               {placed.paymentChoice === "pay_on_delivery"
                 ? " — you will pay cash or card when your order is delivered; staff record it then and your receipt is issued."
-                : " — when staff approve your invoice, your Pay now opens with that way already chosen, and you pay at the secure Stripe checkout."}
+                : placed.payNow
+                  ? " — you chose Pay now, so your invoice is already approved: open My orders, invoices & receipts and your Pay now button is waiting there, with that way already chosen. No waiting for staff. Your receipt is issued in the shop as soon as you have paid."
+                  : " — you chose order now, pay later, so when staff approve your invoice, your Pay now opens with that way already chosen, and you pay at the secure Stripe checkout."}
             </p>
           )}
           <div className="mt-4">
@@ -2376,8 +2422,9 @@
               <p className="mt-2 text-sm text-[var(--dim)]">
                 Pressing this sends your order — with anything you wrote in the box above —
                 straight to Decena: it appears in the staff portal at once and an alert goes
-                to the management WhatsApp number. Nothing is charged now: staff confirm your
-                order and approve your invoice first, then you pay.
+                to the management WhatsApp number. Nothing is charged by pressing it: if you
+                chose Pay now at checkout you pay straight after; if you are a Regular who
+                chose pay later, staff approve your invoice first, then you pay.
               </p>
             </div>
           </section>
@@ -2468,12 +2515,14 @@
                 : "A delivery charge applies at £100 or under; staff confirm the amount on WhatsApp."}
             </p>
             <p className="mt-2 text-sm text-[var(--dim)]">
-              <strong className="text-[var(--text)]">How paying works:</strong> send or place
-              your order, staff confirm it and approve your invoice, and then you get a{" "}
-              <strong className="text-[var(--text)]">Pay now</strong> button — in My account if
-              you have one, or on the payment link on your invoice if you ordered as a guest —
-              to pay by card, Apple Pay, Google Pay, Klarna, Clearpay or PayPal at the secure
-              Stripe checkout. Or choose pay on delivery (cash or card at the door) instead.
+              <strong className="text-[var(--text)]">How paying works — two ways:</strong>{" "}
+              <strong className="text-[var(--text)]">Pay now</strong> — place your order and
+              pay straight away by card, Apple Pay, Google Pay, Klarna, Clearpay or PayPal at
+              the secure Stripe checkout; your order number is shown on screen and your
+              receipt is issued in the shop. Or <strong className="text-[var(--text)]">order
+              now, pay later</strong> (Regular customers) — staff approve your invoice first,
+              then you pay from its payment link. Pay on delivery (cash or card at the door)
+              stays available too.
             </p>
             <a
               href={whatsappUrl}
@@ -2574,9 +2623,10 @@
               <h3 className="mt-6 font-display text-lg font-bold">How do you want to pay?</h3>
               <p className="mt-1 text-sm text-[var(--dim)]">
                 Press the way you want to pay and it will show as <strong>Chosen</strong>.
-                Nothing is charged now: Decena staff confirm your order and approve your
-                invoice first, and when it is time to pay, your payment opens with this way
-                already selected.
+                If you pay now, your payment opens with this way already selected as soon
+                as your order is placed — no waiting for staff. Regular customers can also
+                choose order now, pay later below: staff approve their invoice first, then
+                they pay. Nothing is charged until you pay at the secure checkout.
               </p>
               <CheckoutPayChoiceButtons
                 value={payChoice}
@@ -2590,9 +2640,58 @@
                   You chose: <strong>{chosenMethodLabel(payChoice)}</strong>
                   {payChoice === "pay_on_delivery"
                     ? " — you will pay cash or card when your order is delivered."
-                    : " — you will pay this way when your invoice is approved."}
+                    : payTiming === "pay_now"
+                      ? " — you will pay this way straight away, as soon as your order is placed."
+                      : " — you will pay this way after Decena staff approve your invoice."}
                 </p>
               )}
+              {payChoice && payChoice !== "pay_on_delivery" && (
+                <div className="mt-4 border-t border-[var(--border)] pt-4">
+                  <h3 className="font-display text-lg font-bold">When do you want to pay?</h3>
+                  {user?.isRegular ? (
+                    <>
+                      <p className="mt-1 text-sm text-[var(--dim)]">
+                        You are one of Madam&apos;s <strong className="text-[var(--text)]">Regular
+                        customers</strong>, so you can choose either way:
+                      </p>
+                      <div className="mt-2 space-y-2">
+                        <label className="flex items-start gap-2 text-sm">
+                          <input
+                            type="radio"
+                            name="pay-timing"
+                            checked={payTiming === "pay_now"}
+                            onChange={() => setPayTiming("pay_now")}
+                          />
+                          <span>
+                            <strong>Pay now</strong> — pay straight away online, no waiting.
+                            Your receipt is issued in the shop as soon as you have paid.
+                          </span>
+                        </label>
+                        <label className="flex items-start gap-2 text-sm">
+                          <input
+                            type="radio"
+                            name="pay-timing"
+                            checked={payTiming === "pay_later"}
+                            onChange={() => setPayTiming("pay_later")}
+                          />
+                          <span>
+                            <strong>Order now, pay later</strong> — Decena staff approve your
+                            invoice first, then you pay from the payment link, or on delivery.
+                          </span>
+                        </label>
+                      </div>
+                    </>
+                  ) : (
+                    <p className="mt-1 text-sm text-[var(--dim)]">
+                      <strong className="text-[var(--text)]">Pay now</strong> — you pay straight
+                      away online as soon as your order is placed; no waiting for staff to
+                      approve anything. Your receipt is issued in the shop as soon as you have
+                      paid. (Order now, pay later is for Decena&apos;s Regular customers;
+                      or choose pay on delivery above instead.)
+                    </p>
+                  )}
+                </div>
+              )}
 
               {!user && (
                 <div className="mt-6 border-t border-[var(--border)] pt-4">
@@ -3450,8 +3549,10 @@
         Ordered without an account? Pay your invoice here
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
-        If you ordered as a guest, staff approve your invoice and send it with a secure payment
-        link. Paste the whole link here, then tap the way you want to pay — card (Visa,
+        If you ordered as a guest and chose Pay now, your invoice is already approved and its
+        secure payment link is on your order confirmation — paste it here and pay straight
+        away. If staff sent you the link after approving your invoice (pay later), it works
+        here exactly the same. Paste the whole link here, then tap the way you want to pay — card (Visa,
         Mastercard), Apple Pay, Google Pay, Klarna, Clearpay or PayPal — and the secure Stripe
         checkout opens with that method chosen; the money goes straight to Decena&apos;s
         Stripe account. Or choose pay on delivery below instead. (You pay on Stripe's own
@@ -5873,6 +5974,8 @@
   invoice_created: "Invoice created (Stage 6)",
   invoice_create_error: "Automatic invoice could not be created",
   invoice_approved: "Invoice approved (Stage 6)",
+  invoice_auto_approved_pay_now: "Invoice auto-approved at checkout — customer chose Pay now (Way 1)",
+  regular_customer_changed: "Regular customer mark changed (staff/Admin only)",
   invoice_sent: "Invoice sent to customer (Stage 6, staging)",
   invoice_version_needed: "Order changed — new invoice version needed",
   payment_settings_updated: "Stripe payment settings updated (Stage 7)",
@@ -8504,6 +8607,11 @@
               <span className="rounded-full bg-red-700 px-2 py-0.5 text-sm font-semibold text-white">
                 TEST ORDER — Stage 10 demo
               </span>
+            )}{" "}
+            {order.customerIsRegular && (
+              <span className="rounded-full bg-[var(--accent)] px-2 py-0.5 text-sm font-semibold text-[var(--on-accent)]">
+                ★ Regular customer
+              </span>
             )}
           </p>
           <p className="mt-1 text-sm text-[var(--dim)]">
@@ -11467,6 +11575,27 @@
     window.setTimeout(() => scrollToStaffSection("staff-create-order"), 60);
   };
 
+  const setRegular = useMutation({
+    mutationFn: async (args: { userId: number; name: string; isRegular: boolean }) =>
+      await api.staffSetRegularCustomer({ token, userId: args.userId, isRegular: args.isRegular }),
+    onMutate: () => {
+      setRoleMsg("");
+    },
+    onSuccess: (_data, args) => {
+      setRoleError("");
+      setRoleMsg(
+        args.isRegular
+          ? `Done — ${args.name} is now marked as a Regular customer. They can choose order now, pay later at checkout.`
+          : `Done — the Regular customer mark has been removed from ${args.name}.`,
+      );
+      queryClient.invalidateQueries({ queryKey: ["staff-users"] });
+      queryClient.invalidateQueries({ queryKey: ["staff-orders"] });
+      queryClient.invalidateQueries({ queryKey: ["staff-audit"] });
+    },
+    onError: (err) =>
+      setRoleError(err instanceof Error ? err.message : "The Regular mark could not be saved."),
+  });
+
   const setRole = useMutation({
     mutationFn: async (args: { userId: number; name: string; role: "customer" | "staff" }) =>
       await api.staffSetRole({ token, userId: args.userId, role: args.role }),
@@ -11676,7 +11805,10 @@
           and it is written in the audit log below. Removing someone from staff with “Make
           customer” also signs them out everywhere at once — every sign-in and remembered
           sign-in on their account ends on every phone, so a person who has left the business
-          cannot stay signed in. Admin accounts are not changed here: making someone an Admin,
+          cannot stay signed in. Madam&apos;s known regulars can be marked with “Mark as
+          Regular” on their customer account — only staff/Admin can set or remove that mark,
+          never the customer — and a marked Regular (shown with a ★ Regular customer badge)
+          can choose order now, pay later at checkout. Admin accounts are not changed here: making someone an Admin,
           removing an Admin, and deleting an account completely are management powers on the
           Admin page, for Admin accounts only.
         </p>
@@ -11731,6 +11863,11 @@
                           ? "Staff"
                           : "Customer"}
                     </span>{" "}
+                    {account.role === "customer" && account.isRegular && (
+                      <span className="mr-1 inline-flex items-center rounded-full bg-[var(--accent)] px-2 py-0.5 text-xs font-bold text-[var(--on-accent)]">
+                        ★ Regular customer
+                      </span>
+                    )}
                     <span className="text-[var(--dim)]">
                       WhatsApp updates: {account.whatsappConsent ? "consented" : "not consented"} ·
                       email {account.emailVerified ? "verified" : "not verified"} · mobile{" "}
@@ -11750,24 +11887,46 @@
                     Admin on the Admin page.
                   </span>
                 ) : (
-                  <button
-                    type="button"
-                    className={ghostBtn}
-                    disabled={setRole.isPending}
-                    onClick={() =>
-                      setRole.mutate({
-                        userId: account.id,
-                        name: account.fullName,
-                        role: account.role === "staff" ? "customer" : "staff",
-                      })
-                    }
-                  >
-                    {setRole.isPending && setRole.variables?.userId === account.id
-                      ? "Changing…"
-                      : account.role === "staff"
-                        ? "Make customer"
-                        : "Make staff"}
-                  </button>
+                  <div className="flex flex-col items-end gap-2">
+                    <button
+                      type="button"
+                      className={ghostBtn}
+                      disabled={setRole.isPending}
+                      onClick={() =>
+                        setRole.mutate({
+                          userId: account.id,
+                          name: account.fullName,
+                          role: account.role === "staff" ? "customer" : "staff",
+                        })
+                      }
+                    >
+                      {setRole.isPending && setRole.variables?.userId === account.id
+                        ? "Changing…"
+                        : account.role === "staff"
+                          ? "Make customer"
+                          : "Make staff"}
+                    </button>
+                    {account.role === "customer" && (
+                      <button
+                        type="button"
+                        className={ghostBtn}
+                        disabled={setRegular.isPending}
+                        onClick={() =>
+                          setRegular.mutate({
+                            userId: account.id,
+                            name: account.fullName,
+                            isRegular: !account.isRegular,
+                          })
+                        }
+                      >
+                        {setRegular.isPending && setRegular.variables?.userId === account.id
+                          ? "Saving…"
+                          : account.isRegular
+                            ? "Remove Regular mark"
+                            : "Mark as Regular"}
+                      </button>
+                    )}
+                  </div>
                 )}
               </div>
             </li>
--- a/runtime/db.ts
+++ b/runtime/db.ts
@@ -1,7 +1,7 @@
 // The shop's own database for the standalone server: a local SQLite file
 // through libSQL — the same Drizzle driver family the Muse platform used
 // (its ctx.db was a libSQL database), with the shop's unchanged schema and
-// migrations 0001–0040.
+// migrations 0001–0041.
 
 import { createClient } from "@libsql/client";
 import { drizzle, type LibSQLDatabase } from "drizzle-orm/libsql";
PATCHEOF
echo "== PATCH (dry run) =="
patch -p1 --fuzz=0 --batch --dry-run < /tmp/paynow.patch || { echo "PAYNOW-STOP: patch dry run failed — server files differ from the expected baseline; backups kept, nothing changed"; exit 1; }
echo "== PATCH (apply) =="
patch -p1 --fuzz=0 --batch < /tmp/paynow.patch || { echo "PAYNOW-STOP: patch failed mid-apply — restore from the .bak-paynow backups"; exit 1; }
grep -c "invoice_auto_approved_pay_now" server/src/actions.ts
grep -c "isRegular" server/src/schema.ts

echo "== MIGRATION 0041 =="
cat > drizzle/0041_regular_customer_flag.sql <<'SQLEOF'
ALTER TABLE `users` ADD COLUMN `is_regular` integer DEFAULT 0 NOT NULL;
SQLEOF
python3 - <<'MIGPYEOF'
import json, time
p = "drizzle/meta/_journal.json"
j = json.load(open(p))
last = j["entries"][-1]
assert last["tag"].startswith("0040"), "journal last entry is not 0040: %s" % last["tag"]
assert not any(e["tag"] == "0041_regular_customer_flag" for e in j["entries"])
j["entries"].append({"idx": 40, "version": "6", "when": int(time.time() * 1000), "tag": "0041_regular_customer_flag", "breakpoints": True})
json.dump(j, open(p, "w"), indent=2)
print("journal updated: 0041 added")
MIGPYEOF
if [ $? -ne 0 ]; then echo "PAYNOW-STOP: journal update failed"; exit 1; fi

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
echo "PAYNOW-DONE"
