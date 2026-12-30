#!/bin/bash
# simplefix.sh — Decena shop SIMPLE FLOW (owner's dictated spec,
# 2026-12-30 evening, after the live DF-11004 test failed on usability:
# the guest confirmation showed only a payment LINK as text and vanished
# when he went to the Basket — "I want something simple for people").
#
#   Shop front: a big search box at the top (search first, Tesco-style),
#   1-click "Add to basket" buttons on product and combo cards, and the
#   basket bar sticks in view while scrolling.
#   Checkout in ONE place: Delivery or Collection choice, the delivery
#   town picker INSIDE the checkout panel, and name + full ADDRESS +
#   telephone for guests and signed-in customers alike. Registration
#   stays optional; nothing needs email verification to buy.
#   Delivery charge settled BEFORE payment: the town's charge from the
#   new Shop settings (shop_settings, migration 0042; default £10 per
#   town, Madam-editable in Staff -> Shop settings), free over £100,
#   always £0 for Collection — included in the order total and in the
#   invoice total, so the card payment is for the full amount.
#   REAL 1-TAP PAY: the placed-order confirmation now has a Pay now
#   BUTTON calling the existing startGuestCardPayment / startCardPayment
#   actions with the chosen way preselected (the link stays only as a
#   small fallback). The confirmation is saved on the device and stays
#   until dismissed — it cannot vanish like DF-11004's did.
#   Find my receipt: order number + phone number returns the itemised
#   receipt (receipt number once paid, delivery wording / slot, or the
#   collection address) and a Pay now button for unpaid guest orders.
#   Staff side: queue number per order in arrival order, a Collection
#   badge, the checkout address on the order card, and staff quick
#   search now also matches RECEIPT numbers.
#   Auto-account (added 2026-12-30 evening, owner's instruction): a
#   guest who adds an email that is not already on an account gets an
#   account created at checkout — active straight away (no approval
#   step exists in this shop) — with the order, invoice, payments and
#   receipts linked to it. The password is random and unknown; the
#   customer claims the account via Forgot password. Guest payment
#   routes keep recognising guest-placed orders after linking.
#   Way 2 and the Regular mark from paynowfix are untouched, as is the
#   payfix2 webhook fallback.
#
# Applies a unified patch (generated from the exact pre-change baseline:
# the local shop copy = server files after paynowfix) with patch
# --fuzz=0 after a dry run; backs up every file it touches first
# (including the database); adds migration 0042 and its journal entry;
# rebuilds/restarts; self-tests. Stops safe (SIMPLE-STOP) if anything
# does not match. Prints no secrets. Ends SIMPLE-DONE.
set -u
cd /root/decena-shop/shop-app || { echo "SIMPLE-STOP: no shop dir"; exit 1; }

echo "== PRE-CHECKS =="
command -v patch >/dev/null || { echo "SIMPLE-STOP: patch command not found"; exit 1; }
grep -q "Fallback (fixed 2026-12-29)" server/src/actions.ts || { echo "SIMPLE-STOP: payfix2 fallback missing in server actions.ts — baseline mismatch, nothing changed"; exit 1; }
grep -q "paymentTimingEnum" server/src/actions.ts || { echo "SIMPLE-STOP: paynowfix change missing — baseline mismatch, nothing changed"; exit 1; }
if grep -q "findMyReceipt" server/src/actions.ts || grep -q "shopSettings" server/src/schema.ts; then echo "SIMPLE-STOP: simple flow change already present — not applying twice"; exit 1; fi
if [ -e drizzle/0042_simple_flow.sql ]; then echo "SIMPLE-STOP: migration 0042 already present — not applying twice"; exit 1; fi
[ -e drizzle/0041_regular_customer_flag.sql ] || { echo "SIMPLE-STOP: migration 0041 missing — baseline mismatch, nothing changed"; exit 1; }

echo "== BACKUPS =="
for F in server/src/actions.ts server/src/schema.ts client/src/App.tsx runtime/db.ts drizzle/meta/_journal.json; do
  cp "$F" "$F.bak-simple" && echo "backed up $F"
done
[ -f data/shop.db ] && cp data/shop.db data/shop.db.bak-simple && echo "backed up data/shop.db"

cat > /tmp/simple.patch <<'PATCHEOF'
diff -ruN a/client/src/App.tsx b/client/src/App.tsx
--- a/client/src/App.tsx	2026-12-30 18:50:47.066398617 +0000
+++ b/client/src/App.tsx	2026-12-30 18:50:47.099398617 +0000
@@ -60,6 +60,59 @@
   }
 }
 
+// Simple Flow (2026-12-30): a placed order's confirmation is kept on
+// this device until the customer dismisses it, so it can NEVER vanish
+// the way DF-11004's did when the customer left the basket. It holds no
+// secret: the payment link inside it is the customer's own guest link,
+// which only works together with the order's invoice.
+const PLACED_CONFIRMATION_KEY_PREFIX = "decena-simpleflow-confirmation-";
+
+type PlacedConfirmationData = {
+  reference: string;
+  totalPence: number;
+  deliveryPence: number | null;
+  paymentChoice: string;
+  note: string;
+  payNow: boolean;
+  invoiceNumber: string | null;
+  invoiceId: number | null;
+  paymentLink: string | null;
+  fulfilment: string;
+  deliveryTown: string;
+  cuttingBoxes: number;
+  cuttingPence: number;
+  items: { name: string; quantity: number; lineTotalPence: number }[];
+  // Auto-account (2026-12-30): set on guest confirmations when the
+  // shop created the guest's account at checkout. Optional so
+  // confirmations saved by older builds still load.
+  accountCreated?: boolean;
+  accountEmail?: string | null;
+};
+
+function loadPlacedConfirmation(kind: "guest" | "account"): PlacedConfirmationData | null {
+  try {
+    const raw = window.localStorage.getItem(PLACED_CONFIRMATION_KEY_PREFIX + kind);
+    if (!raw) return null;
+    const parsed = JSON.parse(raw) as PlacedConfirmationData;
+    if (typeof parsed?.reference !== "string" || !Array.isArray(parsed?.items)) return null;
+    return parsed;
+  } catch {
+    return null;
+  }
+}
+
+function savePlacedConfirmation(
+  kind: "guest" | "account",
+  value: PlacedConfirmationData | null,
+) {
+  try {
+    if (value === null) window.localStorage.removeItem(PLACED_CONFIRMATION_KEY_PREFIX + kind);
+    else window.localStorage.setItem(PLACED_CONFIRMATION_KEY_PREFIX + kind, JSON.stringify(value));
+  } catch {
+    // Storage unavailable: the confirmation lasts for this visit only.
+  }
+}
+
 // Traffic counting (Admin only) & product likes: an anonymous random
 // marker made in this browser and kept only in this browser. It is never
 // linked to an account, a name or any personal detail — the server stores
@@ -1053,15 +1106,16 @@
               please order by <strong>6pm on the Thursday</strong> before that weekend.
             </p>
             <p className="mt-2 text-[15px] text-[var(--dim)]">
-              Delivery charge depends on your location \u2014 confirmed on WhatsApp before you
-              pay. Delivery is free on orders over \u00a3100 in this shop.
+              The delivery charge for your town is added at the checkout, before you pay
+              \u2014 nothing is added afterwards. Delivery is free on orders over \u00a3100 in this shop.
             </p>
           </div>
           <div className="rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-5">
             <h3 className="font-designer text-xl font-bold">Collection</h3>
-            <p className="mt-2 text-[15px]">Chelmsford \u2014 full address sent on WhatsApp.</p>
-            <p className="mt-2 text-[15px] text-[var(--dim)]">
-              Collection times arranged with you directly in the chat.
+            <p className="mt-2 text-[15px]">
+              Pay online first at the checkout, then collect \u2014 show your order number and
+              your receipt on your phone when you come. The collection address is shown on
+              your receipt.
             </p>
             <p className="mt-2 text-[15px]">
               <strong>Free</strong> \u2014 no collection charge.
@@ -1070,9 +1124,9 @@
           <div className="rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-5">
             <h3 className="font-designer text-xl font-bold">Payment</h3>
             <p className="mt-2 text-[15px]">
-              Pay at the checkout by card, Klarna, PayPal, Apple Pay or Google Pay (test mode
-              just now), by bank transfer, or order on WhatsApp \u2014 and only after your order
-              is confirmed. We never ask for payment before the total is agreed.
+              Pay at the checkout by card, Klarna, PayPal, Apple Pay or Google Pay, by bank
+              transfer, or order on WhatsApp. The total you see at the checkout \u2014 delivery
+              included \u2014 is the total you pay.
             </p>
           </div>
         </div>
@@ -1239,6 +1293,62 @@
   return (
     <div>
       <FieldError message={basketError} />
+      {/* Simple Flow (2026-12-30): the owner's benchmark is the Tesco
+          online shop — search first, big and obvious, so a customer
+          searches for what they want instead of scrolling the whole
+          long list. This box drives the same search as the price list
+          below (and the one-line bar at the very top still works). */}
+      <section
+        aria-labelledby="big-search-heading"
+        className="mb-6 rounded-[var(--radius)] border-2 border-[var(--accent)] bg-[var(--surface)] p-4 sm:p-5"
+      >
+        <h2 id="big-search-heading" className="font-display text-2xl font-extrabold">
+          What are you looking for?
+        </h2>
+        <p className="mt-1 text-[var(--dim)]">
+          Type it and tap Search — no need to scroll through everything.
+        </p>
+        <form
+          role="search"
+          className="mt-3 flex gap-2"
+          onSubmit={(event) => {
+            event.preventDefault();
+            setCategory("all");
+            document
+              .getElementById("customer-search")
+              ?.scrollIntoView({ behavior: "smooth", block: "start" });
+          }}
+        >
+          <label className="sr-only" htmlFor="shop-big-search">
+            Search the shop
+          </label>
+          <input
+            id="shop-big-search"
+            type="search"
+            autoComplete="off"
+            placeholder="Search yam, rice, goat meat…"
+            value={search}
+            onChange={(e) => {
+              setSearch(e.target.value);
+              setCategory("all");
+            }}
+            className="min-w-0 flex-1 rounded-full border-2 border-[var(--border)] bg-[var(--surface)] px-5 py-3 text-lg text-[var(--panel-text)] placeholder:text-[var(--panel-dim)]"
+          />
+          <button
+            type="submit"
+            className="rounded-full bg-[var(--accent)] px-6 py-3 font-display text-lg font-bold text-[var(--on-accent)]"
+          >
+            Search
+          </button>
+        </form>
+        {needle !== "" && (
+          <p className="mt-2 text-sm font-semibold" aria-live="polite">
+            {totalMatches === 0
+              ? `No matches for “${search.trim()}” just now — try a shorter word.`
+              : `${totalMatches} match${totalMatches === 1 ? "" : "es"} for “${search.trim()}” — shown in the price list below. Tap + or Add to basket on the one you want.`}
+          </p>
+        )}
+      </section>
       <section
         aria-label="About Decena deliveries"
         className="mb-6 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-4 sm:p-5"
@@ -1443,7 +1553,7 @@
 
       <section
         aria-label="Your basket"
-        className="mt-8 flex flex-wrap items-center justify-between gap-3 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-5"
+        className="sticky bottom-3 z-10 mt-8 flex flex-wrap items-center justify-between gap-3 rounded-[var(--radius)] border-2 border-[var(--accent)] bg-[var(--surface)] p-5 shadow-[var(--shadow)]"
       >
         <p className="font-display text-lg font-bold">
           {basketCount > 0
@@ -1563,15 +1673,26 @@
           <StockNote product={product} />
         </p>
         <AllergenList product={product} />
-        <div className="mt-4 flex items-center justify-between">
-          <span className="font-semibold">{qty > 0 ? `${combo.name} in your basket` : "Add to basket"}</span>
-          <Stepper
-            label={`Quantity of ${combo.name}`}
-            value={qty}
-            onChange={onQty}
-            max={product.stock}
-          />
-        </div>
+        {qty === 0 ? (
+          <button
+            type="button"
+            onClick={() => onQty(1)}
+            disabled={product.stock <= 0}
+            className="mt-4 w-full rounded-full bg-[var(--accent)] px-5 py-3 font-display text-lg font-bold text-[var(--on-accent)] disabled:opacity-40"
+          >
+            Add to basket — 1 tap
+          </button>
+        ) : (
+          <div className="mt-4 flex items-center justify-between">
+            <span className="font-semibold">{`${combo.name} in your basket`}</span>
+            <Stepper
+              label={`Quantity of ${combo.name}`}
+              value={qty}
+              onChange={onQty}
+              max={product.stock}
+            />
+          </div>
+        )}
       </div>
     </article>
   );
@@ -1655,15 +1776,26 @@
         <StockNote product={product} />
       </p>
       <AllergenList product={product} />
-      <div className="mt-4 flex items-center justify-between">
-        <span className="font-semibold">{qty > 0 ? "In your basket" : "Add to basket"}</span>
-        <Stepper
-          label={`Quantity of ${product.name}`}
-          value={qty}
-          onChange={onQty}
-          max={product.stock}
-        />
-      </div>
+      {qty === 0 ? (
+        <button
+          type="button"
+          onClick={() => onQty(1)}
+          disabled={product.stock <= 0}
+          className="mt-4 w-full rounded-full bg-[var(--accent)] px-5 py-3 font-display text-lg font-bold text-[var(--on-accent)] disabled:opacity-40"
+        >
+          Add to basket — 1 tap
+        </button>
+      ) : (
+        <div className="mt-4 flex items-center justify-between">
+          <span className="font-semibold">In your basket</span>
+          <Stepper
+            label={`Quantity of ${product.name}`}
+            value={qty}
+            onChange={onQty}
+            max={product.stock}
+          />
+        </div>
+      )}
     </article>
   );
 }
@@ -1847,6 +1979,318 @@
   );
 }
 
+// ---------------------------------------------------------------------------
+// Simple Flow (2026-12-30): the 1-tap Pay now button, the receipt view and
+// the Find-my-receipt lookup. The button calls the SAME payment-start
+// actions as the "Pay your invoice here" panel (startGuestCardPayment for
+// a guest, startCardPayment for a signed-in customer) with the way the
+// customer chose at checkout already selected, and sends the browser
+// straight to the secure Stripe checkout the server returns. No link is
+// copied or pasted anywhere in this journey.
+// ---------------------------------------------------------------------------
+
+function PayNowButton({
+  isGuest,
+  guestLink,
+  invoiceId,
+  token,
+  chosenMethod,
+  totalPence,
+}: {
+  isGuest: boolean;
+  guestLink: string | null;
+  invoiceId: number | null;
+  token: string;
+  chosenMethod: string;
+  totalPence: number;
+}) {
+  const [error, setError] = useState("");
+  const [msg, setMsg] = useState("");
+  const start = useMutation({
+    mutationFn: async () => {
+      const method = PAY_METHOD_OPTIONS.some((option) => option.key === chosenMethod)
+        ? (chosenMethod as PayMethodKey)
+        : undefined;
+      if (isGuest) {
+        if (!guestLink) {
+          throw new Error(
+            "Your payment link is missing — use Find my receipt below with your order number and phone number, or message Decena on WhatsApp.",
+          );
+        }
+        return await api.startGuestCardPayment({ paymentLink: guestLink, chosenMethod: method });
+      }
+      if (invoiceId === null) {
+        throw new Error(
+          "Your invoice is still being prepared — use Find my receipt below in a moment, or open My orders in your account.",
+        );
+      }
+      return await api.startCardPayment({ token, invoiceId, chosenMethod: method });
+    },
+    onSuccess: (data) => {
+      setError("");
+      if (data.alreadyPaid) {
+        setMsg("This order is already paid — thank you. Your receipt is in the shop.");
+        return;
+      }
+      if (data.checkoutUrl) {
+        setMsg("Taking you to the secure card payment page…");
+        window.location.assign(data.checkoutUrl);
+        return;
+      }
+      setError(
+        "Card payment could not be started — the payment service did not return a checkout page. Nothing was charged. Please try again, or message Decena on WhatsApp.",
+      );
+    },
+    onError: (err) =>
+      setError(err instanceof Error ? err.message : "The payment could not be started."),
+  });
+  return (
+    <div className="mt-3">
+      <button
+        type="button"
+        disabled={start.isPending}
+        onClick={() => start.mutate()}
+        className="w-full rounded-full bg-[var(--accent)] px-6 py-4 font-display text-xl font-extrabold text-[var(--on-accent)] disabled:opacity-50"
+      >
+        {start.isPending ? "Opening secure payment…" : `Pay now — ${gbp(totalPence)}`}
+      </button>
+      <p className="mt-2 text-sm text-[var(--dim)]">
+        1 tap takes you to the secure card payment page (card, Apple Pay, Google Pay and the
+        other ways Decena offers). Your way to pay
+        {chosenMethod ? (
+          <>
+            {" "}
+            — <strong className="text-[var(--text)]">{chosenMethodLabel(chosenMethod)}</strong> —
+          </>
+        ) : (
+          " "
+        )}
+        is already chosen. The money goes straight to Decena.
+      </p>
+      {msg && (
+        <p role="status" className="mt-2 text-sm font-semibold">
+          {msg}
+        </p>
+      )}
+      <FieldError message={error} />
+    </div>
+  );
+}
+
+// The receipt itself: everything bought, item by item; the totals with
+// the delivery charge shown; Paid or still to pay; the receipt number
+// once one exists; and either Madam's delivery day/time (or the slot
+// staff set) or the collection address. Honest wording only: the
+// receipt lives in the shop and is shown on the phone — the shop does
+// not send email or text receipts.
+function ReceiptView({
+  receipt,
+}: {
+  receipt: {
+    reference: string;
+    receiptNumber: string | null;
+    invoiceNumber: string | null;
+    customerName: string;
+    fulfilment: string;
+    deliveryTown: string;
+    deliverySlot: string;
+    deliveryInfo: string;
+    collectionAddress: string;
+    paymentStatus: string;
+    items: { name: string; quantity: number; lineTotalPence: number }[];
+    cuttingBoxes: number;
+    cuttingPence: number;
+    deliveryPence: number | null;
+    totalPence: number;
+  };
+}) {
+  const paid = receipt.paymentStatus === "paid";
+  return (
+    <div className="rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface-alt)] p-4">
+      <p className="font-display text-lg font-bold">
+        Receipt — order {receipt.reference}
+        {receipt.receiptNumber ? ` · Receipt ${receipt.receiptNumber}` : ""}
+      </p>
+      <p className="mt-1 text-sm">
+        {receipt.customerName} ·{" "}
+        <strong>{paid ? "Paid — thank you" : "Not paid yet"}</strong>
+        {receipt.invoiceNumber ? ` · Invoice ${receipt.invoiceNumber}` : ""}
+      </p>
+      <ul className="mt-3 space-y-1 text-[15px]">
+        {receipt.items.map((item, index) => (
+          <li key={index} className="flex flex-wrap justify-between gap-2">
+            <span>
+              {item.name} × {item.quantity}
+            </span>
+            <span className="font-semibold">{gbp(item.lineTotalPence)}</span>
+          </li>
+        ))}
+        {receipt.cuttingBoxes > 0 && (
+          <li className="flex flex-wrap justify-between gap-2">
+            <span>Cutting — {receipt.cuttingBoxes} box{receipt.cuttingBoxes === 1 ? "" : "es"}</span>
+            <span className="font-semibold">{gbp(receipt.cuttingPence)}</span>
+          </li>
+        )}
+        <li className="flex flex-wrap justify-between gap-2">
+          <span>
+            {receipt.fulfilment === "collection"
+              ? "Collection — no delivery charge"
+              : receipt.deliveryPence === 0
+                ? "Delivery — free (order over £100)"
+                : receipt.deliveryPence === null
+                  ? "Delivery"
+                  : `Delivery (${receipt.deliveryTown})`}
+          </span>
+          <span className="font-semibold">
+            {receipt.deliveryPence === null ? "—" : gbp(receipt.deliveryPence)}
+          </span>
+        </li>
+        <li className="flex flex-wrap justify-between gap-2 border-t border-[var(--border)] pt-2 text-lg">
+          <span className="font-bold">Total {paid ? "paid" : "to pay"}</span>
+          <span className="font-display font-extrabold">{gbp(receipt.totalPence)}</span>
+        </li>
+      </ul>
+      {receipt.fulfilment === "collection" ? (
+        <p className="mt-3 text-[15px]">
+          <strong>Collect your order from:</strong> {receipt.collectionAddress}{" "}
+          Show Madam this receipt on your phone and your order number{" "}
+          <strong>{receipt.reference}</strong> when you come.
+        </p>
+      ) : (
+        <p className="mt-3 text-[15px]">
+          <strong>Delivery:</strong>{" "}
+          {receipt.deliverySlot
+            ? receipt.deliverySlot
+            : receipt.deliveryInfo ||
+              "Decena delivers on the Friday and Saturday of a delivery weekend — order by 6pm on the Thursday before."}
+        </p>
+      )}
+      <p className="mt-2 text-sm text-[var(--dim)]">
+        Keep this receipt on your phone — show it to Madam to confirm your order. Your receipt
+        is kept in this shop; the shop does not send receipts by email or text.
+      </p>
+    </div>
+  );
+}
+
+// Find my receipt: order number + the phone number ordered with. Both
+// must match (the server checks), then the receipt shows — and an
+// unpaid guest order can be paid from here too, with the same 1-tap
+// Pay now button.
+function FindMyReceipt() {
+  const [reference, setReference] = useState("");
+  const [phone, setPhone] = useState("");
+  const [error, setError] = useState("");
+  const [searched, setSearched] = useState(false);
+  const lookup = useMutation({
+    mutationFn: async () =>
+      await api.findMyReceipt({ reference: reference.trim(), phone: phone.trim() }),
+    onSuccess: () => setSearched(true),
+    onError: (err) => {
+      setSearched(false);
+      setError(err instanceof Error ? err.message : "The receipt could not be looked up.");
+    },
+  });
+  const receipt = lookup.data?.found ? lookup.data.receipt : null;
+  return (
+    <section
+      aria-labelledby="find-receipt-heading"
+      className="mt-8 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-5"
+    >
+      <h2 id="find-receipt-heading" className="font-display text-xl font-bold">
+        Find my receipt
+      </h2>
+      <p className="mt-1 text-sm text-[var(--dim)]">
+        Lost your receipt? Put your order number and the phone number you ordered with — your
+        receipt comes back up, and you can pay from here if you have not paid yet.
+      </p>
+      <div className="mt-3 grid gap-3 sm:grid-cols-2">
+        <div>
+          <label className={labelClass} htmlFor="find-receipt-reference">
+            Order number (for example DF-1002)
+          </label>
+          <input
+            id="find-receipt-reference"
+            className={inputClass}
+            value={reference}
+            onChange={(e) => setReference(e.target.value)}
+            autoComplete="off"
+          />
+        </div>
+        <div>
+          <label className={labelClass} htmlFor="find-receipt-phone">
+            Phone number you ordered with
+          </label>
+          <input
+            id="find-receipt-phone"
+            className={inputClass}
+            value={phone}
+            onChange={(e) => setPhone(e.target.value)}
+            autoComplete="tel"
+          />
+        </div>
+      </div>
+      <FieldError message={error} />
+      <button
+        type="button"
+        className={`${primaryBtn} mt-3`}
+        disabled={lookup.isPending}
+        onClick={() => {
+          setError("");
+          setSearched(false);
+          lookup.mutate();
+        }}
+      >
+        {lookup.isPending ? "Looking…" : "Find my receipt"}
+      </button>
+      {searched && !receipt && (
+        <p role="status" className="mt-3 text-sm font-semibold">
+          No order matches that order number and phone number together. Check both and try
+          again — the phone number must be the one you ordered with.
+        </p>
+      )}
+      {receipt && (
+        <div className="mt-4 space-y-3">
+          <ReceiptView
+            receipt={{
+              reference: receipt.reference,
+              receiptNumber: receipt.receiptNumber,
+              invoiceNumber: receipt.invoiceNumber,
+              customerName: receipt.customerName,
+              fulfilment: receipt.fulfilment,
+              deliveryTown: receipt.deliveryTown,
+              deliverySlot: receipt.deliverySlot,
+              deliveryInfo: receipt.deliveryInfo,
+              collectionAddress: receipt.collectionAddress,
+              paymentStatus: receipt.paymentStatus,
+              items: receipt.items.map((item) => ({
+                name: item.name,
+                quantity: item.quantity,
+                lineTotalPence: item.lineTotalPence,
+              })),
+              cuttingBoxes: receipt.cuttingBoxes,
+              cuttingPence: receipt.cuttingPence,
+              deliveryPence: receipt.deliveryPence,
+              totalPence: receipt.totalPence,
+            }}
+          />
+          {receipt.paymentStatus !== "paid" &&
+            (receipt.isGuest ? receipt.paymentLink !== null : receipt.invoiceId !== null) && (
+              <PayNowButton
+                isGuest={receipt.isGuest}
+                guestLink={receipt.paymentLink}
+                invoiceId={receipt.invoiceId}
+                token={loadToken()}
+                chosenMethod=""
+                totalPence={receipt.totalPence}
+              />
+            )}
+        </div>
+      )}
+    </section>
+  );
+}
+
 function BasketView({
   token,
   user,
@@ -1876,6 +2320,20 @@
   const [error, setError] = useState("");
   const [guestName, setGuestName] = useState("");
   const [guestPhone, setGuestPhone] = useState("");
+  // Auto-account (2026-12-30): the guest's OPTIONAL email. Given, and
+  // not already on an account, the shop creates their account at
+  // checkout (active straight away) and keeps the order under it.
+  const [guestEmail, setGuestEmail] = useState("");
+  // Simple Flow (2026-12-30): Delivery or Collection, chosen in the
+  // checkout; the guest's full address; and a signed-in customer's
+  // address for this order (their account address is the fallback).
+  const [fulfilment, setFulfilment] = useState<"delivery" | "collection">("delivery");
+  const [guestAddress, setGuestAddress] = useState("");
+  const [deliveryAddress, setDeliveryAddress] = useState("");
+  const shopSettings = useQuery({
+    queryKey: ["shop-settings"],
+    queryFn: () => api.getShopSettings({}),
+  });
   const [checkoutOpen, setCheckoutOpen] = useState(false);
   const [payChoice, setPayChoice] = useState<CheckoutChoiceKey | null>(null);
   // Two ways to pay (2026-12-30): WHEN to pay, on top of HOW to pay.
@@ -1886,26 +2344,18 @@
   const [orderNote, setOrderNote] = useState("");
   const [checkoutError, setCheckoutError] = useState("");
   const [quickSendError, setQuickSendError] = useState("");
-  const [guestPlaced, setGuestPlaced] = useState<{
-    reference: string;
-    totalPence: number;
-    deliveryPence: number | null;
-    paymentChoice: string;
-    note: string;
-    payNow: boolean;
-    invoiceNumber: string | null;
-    paymentLink: string | null;
-  } | null>(null);
-  const [placed, setPlaced] = useState<{
-    reference: string;
-    totalPence: number;
-    deliveryPence: number | null;
-    paymentChoice: string;
-    note: string;
-    payNow: boolean;
-    invoiceNumber: string | null;
-    paymentLink: string | null;
-  } | null>(null);
+  // Simple Flow: the placed-order confirmation carries everything the
+  // receipt needs (item snapshot, fulfilment, invoice id for the 1-tap
+  // Pay now button) and is SAVED on this device, so it does not vanish
+  // when the customer leaves the basket and comes back — it stays until
+  // they dismiss it.
+  type PlacedConfirmation = PlacedConfirmationData;
+  const [guestPlaced, setGuestPlaced] = useState<PlacedConfirmation | null>(() =>
+    loadPlacedConfirmation("guest"),
+  );
+  const [placed, setPlaced] = useState<PlacedConfirmation | null>(() =>
+    loadPlacedConfirmation("account"),
+  );
 
   // When an order is placed (from the checkout or from the Send button
   // under the write-in box), bring the confirmation at the top of the
@@ -1942,6 +2392,9 @@
     mutationFn: async (args: {
       guestName: string;
       guestPhone: string;
+      guestAddress: string;
+      guestEmail: string;
+      fulfilment: "delivery" | "collection";
       deliveryTown: string;
       items: { productId: number; quantity: number }[];
       cuttingBoxes: number;
@@ -1951,7 +2404,7 @@
     }) => await api.createGuestOrder(args),
     onSuccess: (result, args) => {
       setCheckoutError("");
-      setGuestPlaced({
+      const confirmation: PlacedConfirmation = {
         reference: result.reference,
         totalPence: result.totalPence,
         deliveryPence: result.deliveryPence,
@@ -1959,8 +2412,22 @@
         note: args.deliveryNote,
         payNow: result.payNow,
         invoiceNumber: result.invoiceNumber,
+        invoiceId: result.invoiceId,
         paymentLink: result.paymentLink,
-      });
+        fulfilment: args.fulfilment,
+        deliveryTown: args.deliveryTown,
+        cuttingBoxes,
+        cuttingPence: cuttingTotal,
+        accountCreated: result.accountCreated,
+        accountEmail: result.accountEmail,
+        items: lines.map((line) => ({
+          name: line.product.name,
+          quantity: line.quantity,
+          lineTotalPence: line.product.pricePence * line.quantity,
+        })),
+      };
+      setGuestPlaced(confirmation);
+      savePlacedConfirmation("guest", confirmation);
       setCheckoutOpen(false);
       onGuestBasket({});
     },
@@ -1970,7 +2437,9 @@
 
   const placeOrder = useMutation({
     mutationFn: async (args: {
+      fulfilment: "delivery" | "collection";
       deliveryTown: string;
+      deliveryAddress: string;
       cuttingBoxes: number;
       deliveryNote: string;
       paymentChoice: CheckoutChoiceKey;
@@ -1978,7 +2447,9 @@
     }) =>
       await api.placeOrder({
         token,
+        fulfilment: args.fulfilment,
         deliveryTown: args.deliveryTown,
+        deliveryAddress: args.deliveryAddress,
         cuttingBoxes: args.cuttingBoxes,
         deliveryNote: args.deliveryNote,
         paymentChoice: args.paymentChoice,
@@ -1986,7 +2457,7 @@
       }),
     onSuccess: (result, args) => {
       setCheckoutError("");
-      setPlaced({
+      const confirmation: PlacedConfirmation = {
         reference: result.reference,
         totalPence: result.totalPence,
         deliveryPence: result.deliveryPence,
@@ -1994,8 +2465,20 @@
         note: args.deliveryNote,
         payNow: result.payNow,
         invoiceNumber: result.invoiceNumber,
+        invoiceId: result.invoiceId,
         paymentLink: result.paymentLink,
-      });
+        fulfilment: args.fulfilment,
+        deliveryTown: args.deliveryTown,
+        cuttingBoxes,
+        cuttingPence: cuttingTotal,
+        items: lines.map((line) => ({
+          name: line.product.name,
+          quantity: line.quantity,
+          lineTotalPence: line.product.pricePence * line.quantity,
+        })),
+      };
+      setPlaced(confirmation);
+      savePlacedConfirmation("account", confirmation);
       setCheckoutOpen(false);
       queryClient.invalidateQueries({ queryKey: ["basket", token] });
       queryClient.invalidateQueries({ queryKey: ["my-documents"] });
@@ -2006,10 +2489,14 @@
 
   // The checkout's Place order button: the delivery town and the chosen
   // way to pay are needed for everyone; guests also give their name and
-  // mobile number (no account is created).
+  // mobile number, and may add an email to have an account created for
+  // them at checkout (auto-account, 2026-12-30).
   const submitCheckout = () => {
-    if (!town) {
-      setCheckoutError("Please choose your delivery town above first.");
+    // Simple Flow: everything is asked HERE, in the one checkout —
+    // Delivery or Collection first, then (for delivery) the town,
+    // then name, address and phone. No hunting up and down the page.
+    if (fulfilment === "delivery" && !town) {
+      setCheckoutError("Please choose your delivery town — the towns are just above, in this checkout.");
       return;
     }
     if (!payChoice) {
@@ -2021,9 +2508,19 @@
       return;
     }
     if (user) {
+      if (fulfilment === "delivery") {
+        const addressForOrder = deliveryAddress.trim() || user.address.trim();
+        if (addressForOrder.length < 5) {
+          setCheckoutError("Please enter your full address so we know where to deliver.");
+          return;
+        }
+      }
       setCheckoutError("");
       placeOrder.mutate({
-        deliveryTown: town,
+        fulfilment,
+        deliveryTown: fulfilment === "delivery" ? town : "",
+        deliveryAddress:
+          fulfilment === "delivery" ? deliveryAddress.trim() || user.address.trim() : "",
         cuttingBoxes,
         deliveryNote: orderNote.trim(),
         paymentChoice: payChoice,
@@ -2039,11 +2536,18 @@
       setCheckoutError("Please enter your mobile / WhatsApp number so we can reach you about this order.");
       return;
     }
+    if (fulfilment === "delivery" && guestAddress.trim().length < 5) {
+      setCheckoutError("Please enter your full address so we know where to deliver.");
+      return;
+    }
     setCheckoutError("");
     placeGuestOrder.mutate({
       guestName: guestName.trim(),
       guestPhone: guestPhone.trim(),
-      deliveryTown: town,
+      guestAddress: guestAddress.trim(),
+      guestEmail: guestEmail.trim(),
+      fulfilment,
+      deliveryTown: fulfilment === "delivery" ? town : "",
       items: lines.map((line) => ({ productId: line.product.id, quantity: line.quantity })),
       cuttingBoxes,
       deliveryNote: orderNote.trim(),
@@ -2068,13 +2572,16 @@
       setQuickSendError("Your basket is empty — add something from the shop first.");
       return;
     }
-    if (!town) {
+    if (fulfilment === "delivery" && !town) {
       setQuickSendError(
-        "One thing first: choose your delivery town just below, then press Send my order again.",
+        "One thing first: open the checkout below and choose your delivery town there, then press Send my order again.",
       );
-      document
-        .getElementById("basket-town-section")
-        ?.scrollIntoView({ behavior: "smooth", block: "center" });
+      setCheckoutOpen(true);
+      window.setTimeout(() => {
+        document
+          .getElementById("basket-checkout-panel")
+          ?.scrollIntoView({ behavior: "smooth", block: "start" });
+      }, 80);
       return;
     }
     const guestDetailsMissing =
@@ -2134,6 +2641,19 @@
   const cuttingTotal = cuttingBoxes * (data?.cuttingPence ?? 200);
   const subtotal = goodsTotal + cuttingTotal;
   const freeDelivery = data !== undefined && subtotal > data.freeDeliveryOverPence;
+  // Simple Flow (2026-12-30): the delivery charge is shown in the
+  // basket BEFORE the customer pays — the town's charge from the Shop
+  // settings (default £10 until Madam sets her own), free over £100,
+  // and always £0 for Collection. The server applies the same rule
+  // when the order is placed, and its total is the one that counts.
+  const shopSettingsData = shopSettings.data?.settings;
+  const townChargePence = shopSettingsData
+    ? (shopSettingsData.deliveryCharges.find((entry) => entry.town === town)?.chargePence ??
+      shopSettingsData.defaultDeliveryChargePence)
+    : 1000;
+  const deliveryChargePence =
+    fulfilment === "collection" || freeDelivery ? 0 : townChargePence;
+  const totalWithDelivery = subtotal + deliveryChargePence;
 
   const orderLines: string[] = ["Hello Decena Food Services, I would like to order:", ""];
   for (const line of lines) {
@@ -2147,12 +2667,18 @@
   if (orderNote.trim()) {
     orderLines.push(`Anything else I need: ${orderNote.trim()}`);
   }
-  orderLines.push(`Delivery town: ${town || "not chosen yet"}`);
+  orderLines.push(
+    fulfilment === "collection"
+      ? "Collection: I will collect my order (no delivery charge)."
+      : `Delivery town: ${town || "not chosen yet"}`,
+  );
   orderLines.push(`Subtotal: ${gbp(subtotal)}`);
   orderLines.push(
-    freeDelivery
-      ? "Delivery: free (order over £100)."
-      : "A delivery charge applies on orders of £100 or under — please confirm the charge.",
+    fulfilment === "collection"
+      ? "Delivery: £0.00 — collection."
+      : freeDelivery
+        ? "Delivery: free (order over £100)."
+        : `Delivery: ${gbp(deliveryChargePence)}${town ? ` (${town})` : ""}.`,
   );
   const orderText = orderLines.join("\n");
   const whatsappUrl = `https://wa.me/${data?.whatsappNumber ?? "447506422783"}?text=${encodeURIComponent(orderText)}`;
@@ -2194,68 +2720,103 @@
       <FieldError message={error} />
 
       {guestPlaced && (
-        <div id="basket-order-confirmation" role="status" className="mt-6 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-5">
+        <div id="basket-order-confirmation" role="status" className="mt-6 rounded-[var(--radius)] border-2 border-[var(--accent)] bg-[var(--surface)] p-5">
           <h2 className="font-display text-xl font-bold">Thank you — your order is in</h2>
           <p className="mt-2 text-lg">
             Your order number is{" "}
-            <strong className="font-display text-2xl font-extrabold">{guestPlaced.reference}</strong>. Total{" "}
-            <strong>{gbp(guestPlaced.totalPence)}</strong>
-            {guestPlaced.deliveryPence === 0
-              ? " with free delivery (over £100)."
-              : guestPlaced.deliveryPence === null
-                ? " — plus the delivery charge, which staff will confirm with you (orders of £100 or under)."
-                : ` including ${gbp(guestPlaced.deliveryPence)} delivery.`}
+            <strong className="font-display text-3xl font-extrabold">{guestPlaced.reference}</strong>
           </p>
-          <p className="mt-2 text-sm text-[var(--dim)]">
-            No account was created for you. Decena staff can see your order in their dashboard
-            as a guest order marked Unpaid, and will contact you on the mobile / WhatsApp number
-            you gave to confirm delivery and payment. You can also tap “Send my order on
-            WhatsApp” on your next basket if you want to message us straight away.
+          <p className="mt-1 text-sm text-[var(--dim)]">
+            Keep this page — your confirmation stays here until you close it, and you can
+            always bring your receipt back with “Find my receipt” below, using your order
+            number and your phone number.
           </p>
+          <div className="mt-3">
+            <ReceiptView
+              receipt={{
+                reference: guestPlaced.reference,
+                receiptNumber: null,
+                invoiceNumber: guestPlaced.invoiceNumber,
+                customerName: guestName || "Guest customer",
+                fulfilment: guestPlaced.fulfilment,
+                deliveryTown: guestPlaced.deliveryTown,
+                deliverySlot: "",
+                deliveryInfo: shopSettingsData?.deliveryInfo ?? "",
+                collectionAddress:
+                  shopSettingsData?.collectionAddress ??
+                  "COLLECTION ADDRESS NOT SET YET — Madam: set the collection address in Staff → Shop settings (Simple Flow).",
+                paymentStatus: "unpaid",
+                items: guestPlaced.items,
+                cuttingBoxes: guestPlaced.cuttingBoxes,
+                cuttingPence: guestPlaced.cuttingPence,
+                deliveryPence: guestPlaced.deliveryPence,
+                totalPence: guestPlaced.totalPence,
+              }}
+            />
+          </div>
+          {guestPlaced.accountCreated ? (
+            <p className="mt-2 text-sm text-[var(--dim)]">
+              <strong className="text-[var(--text)]">Your Decena account is ready.</strong>{" "}
+              We created it for you with{" "}
+              <strong className="text-[var(--text)]">{guestPlaced.accountEmail}</strong> —
+              approved and active straight away, and this order is saved in it. To sign in
+              later, go to Sign in, choose “Forgot password”, and set your own password with
+              the code — then your orders and receipts will be waiting in your account.
+              Decena staff can see your order in their dashboard marked Unpaid, and will
+              contact you on the mobile / WhatsApp number you gave.
+            </p>
+          ) : (
+            <p className="mt-2 text-sm text-[var(--dim)]">
+              No account was created for you. Decena staff can see your order in their dashboard
+              as a guest order marked Unpaid, and will contact you on the mobile / WhatsApp number
+              you gave.
+            </p>
+          )}
           {guestPlaced.note && (
             <p className="mt-2 text-sm text-[var(--dim)]">
               You wrote with your order: <strong className="text-[var(--text)]">“{guestPlaced.note}”</strong>{" "}
               — Decena staff can see it on your order.
             </p>
           )}
-          {guestPlaced.paymentChoice && (
+          {guestPlaced.paymentChoice && guestPlaced.paymentChoice !== "pay_on_delivery" && (
             <p className="mt-2 text-sm text-[var(--dim)]">
               At checkout you chose to pay by{" "}
               <strong className="text-[var(--text)]">
                 {chosenMethodLabel(guestPlaced.paymentChoice)}
               </strong>
-              {guestPlaced.paymentChoice === "pay_on_delivery"
-                ? " — you will pay cash or card when your order is delivered."
-                : guestPlaced.payNow
-                  ? " — you chose Pay now, so your invoice is already approved and your payment opens with that way already chosen. No waiting for staff."
-                  : " — you chose order now, pay later, so when staff approve your invoice, the payment opens with that way already chosen."}
+              {guestPlaced.payNow
+                ? " — and you chose Pay now, so your invoice is already approved. No waiting for staff."
+                : " — you chose order now, pay later, so staff will approve your invoice first; then pay from Find my receipt below or from the link staff send you."}
             </p>
           )}
           {guestPlaced.payNow && guestPlaced.paymentLink ? (
-            <div className="mt-3 rounded-[var(--radius)] bg-[var(--surface-alt)] p-3">
-              <p className="text-sm">
-                <strong>Pay now — no waiting:</strong> your invoice{" "}
-                {guestPlaced.invoiceNumber} is already approved. This is your secure
-                payment link:
-              </p>
-              <p className="mt-2 break-all font-medium">{guestPlaced.paymentLink}</p>
-              <p className="mt-2 text-sm text-[var(--dim)]">
-                Keep it safe — it is your proof of this order. Go to the Sign in page, paste
-                the whole link into “Ordered without an account? Pay your invoice here”, and
-                tap your way to pay to pay at the secure Stripe checkout — the money goes
-                straight to Decena. As soon as you have paid, your order shows Paid and your
-                receipt is issued in the shop. Or choose pay on delivery there instead.
+            <>
+              <PayNowButton
+                isGuest
+                guestLink={guestPlaced.paymentLink}
+                invoiceId={guestPlaced.invoiceId}
+                token=""
+                chosenMethod={guestPlaced.paymentChoice}
+                totalPence={guestPlaced.totalPence}
+              />
+              <p className="mt-2 text-xs text-[var(--dim)]">
+                If the button ever does not open, your payment link is{" "}
+                <span className="break-all">{guestPlaced.paymentLink}</span> — keep it safe;
+                it is yours alone.
               </p>
-            </div>
+            </>
+          ) : guestPlaced.paymentChoice === "pay_on_delivery" ? (
+            <p className="mt-3 text-sm text-[var(--dim)]">
+              <strong className="text-[var(--text)]">Pay on delivery:</strong> you pay cash or
+              card when your order arrives
+              {guestPlaced.fulfilment === "collection" ? " — or when you collect it" : ""}.
+              Staff record the payment then, and your receipt is issued in the shop.
+            </p>
           ) : (
-            <p className="mt-2 text-sm text-[var(--dim)]">
+            <p className="mt-3 text-sm text-[var(--dim)]">
               <strong className="text-[var(--text)]">How paying works:</strong> when staff
-              approve your invoice, they send its secure payment link to the mobile / WhatsApp
-              number you gave. Paste that link into “Ordered without an account? Pay your invoice
-              here” on the Sign in page and tap <strong className="text-[var(--text)]">Pay
-              now</strong> to pay by card, Apple Pay, Google Pay, Klarna, Clearpay or PayPal at
-              the secure Stripe checkout — the money goes straight to Decena. Or choose pay on
-              delivery there (cash or card at the door) instead.
+              approve your invoice, pay from “Find my receipt” below with your order number
+              and phone number — 1 tap on the Pay now button there. No link to copy or paste.
             </p>
           )}
           <div className="mt-4">
@@ -2267,47 +2828,98 @@
               />
             </div>
           </div>
-          <button type="button" className={`${primaryBtn} mt-4`} onClick={goShop}>
-            Continue shopping
-          </button>
+          <div className="mt-4 flex flex-wrap gap-3">
+            <button type="button" className={primaryBtn} onClick={goShop}>
+              Continue shopping
+            </button>
+            <button
+              type="button"
+              className={ghostBtn}
+              onClick={() => {
+                setGuestPlaced(null);
+                savePlacedConfirmation("guest", null);
+              }}
+            >
+              Close this confirmation
+            </button>
+          </div>
         </div>
       )}
 
       {placed && (
-        <div id="basket-order-confirmation" role="status" className="mt-6 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-5">
+        <div id="basket-order-confirmation" role="status" className="mt-6 rounded-[var(--radius)] border-2 border-[var(--accent)] bg-[var(--surface)] p-5">
           <h2 className="font-display text-xl font-bold">Thank you — your order is in</h2>
           <p className="mt-2 text-lg">
             Your order number is{" "}
-            <strong className="font-display text-2xl font-extrabold">{placed.reference}</strong>. Total{" "}
-            <strong>{gbp(placed.totalPence)}</strong>
-            {placed.deliveryPence === 0
-              ? " with free delivery (over £100)."
-              : placed.deliveryPence === null
-                ? " — plus the delivery charge, which staff will confirm with you (orders of £100 or under)."
-                : ` including ${gbp(placed.deliveryPence)} delivery.`}
+            <strong className="font-display text-3xl font-extrabold">{placed.reference}</strong>
           </p>
-          <p className="mt-2 text-sm text-[var(--dim)]">
-            Your order is in <strong className="text-[var(--text)]">My orders, invoices &amp;
-            receipts</strong> in your account, and Decena staff can see it in their dashboard
-            marked Unpaid. Your basket has been emptied ready for next time.
+          <p className="mt-1 text-sm text-[var(--dim)]">
+            Your confirmation stays here until you close it. Your order is also in{" "}
+            <strong className="text-[var(--text)]">My orders, invoices &amp; receipts</strong>{" "}
+            in your account, and Decena staff can see it in their dashboard marked Unpaid.
+            Your basket has been emptied ready for next time.
           </p>
+          <div className="mt-3">
+            <ReceiptView
+              receipt={{
+                reference: placed.reference,
+                receiptNumber: null,
+                invoiceNumber: placed.invoiceNumber,
+                customerName: user?.fullName ?? "Customer",
+                fulfilment: placed.fulfilment,
+                deliveryTown: placed.deliveryTown,
+                deliverySlot: "",
+                deliveryInfo: shopSettingsData?.deliveryInfo ?? "",
+                collectionAddress:
+                  shopSettingsData?.collectionAddress ??
+                  "COLLECTION ADDRESS NOT SET YET — Madam: set the collection address in Staff → Shop settings (Simple Flow).",
+                paymentStatus: "unpaid",
+                items: placed.items,
+                cuttingBoxes: placed.cuttingBoxes,
+                cuttingPence: placed.cuttingPence,
+                deliveryPence: placed.deliveryPence,
+                totalPence: placed.totalPence,
+              }}
+            />
+          </div>
           {placed.note && (
             <p className="mt-2 text-sm text-[var(--dim)]">
               You wrote with your order: <strong className="text-[var(--text)]">“{placed.note}”</strong>{" "}
               — Decena staff can see it on your order.
             </p>
           )}
-          {placed.paymentChoice && (
+          {placed.paymentChoice && placed.paymentChoice !== "pay_on_delivery" && (
             <p className="mt-2 text-sm text-[var(--dim)]">
               At checkout you chose to pay by{" "}
               <strong className="text-[var(--text)]">
                 {chosenMethodLabel(placed.paymentChoice)}
               </strong>
-              {placed.paymentChoice === "pay_on_delivery"
-                ? " — you will pay cash or card when your order is delivered; staff record it then and your receipt is issued."
-                : placed.payNow
-                  ? " — you chose Pay now, so your invoice is already approved: open My orders, invoices & receipts and your Pay now button is waiting there, with that way already chosen. No waiting for staff. Your receipt is issued in the shop as soon as you have paid."
-                  : " — you chose order now, pay later, so when staff approve your invoice, your Pay now opens with that way already chosen, and you pay at the secure Stripe checkout."}
+              {placed.payNow
+                ? " — and you chose Pay now, so your invoice is already approved. No waiting for staff."
+                : " — you chose order now, pay later, so when staff approve your invoice, your Pay now opens with that way already chosen."}
+            </p>
+          )}
+          {placed.payNow && placed.invoiceId !== null ? (
+            <PayNowButton
+              isGuest={false}
+              guestLink={null}
+              invoiceId={placed.invoiceId}
+              token={token}
+              chosenMethod={placed.paymentChoice}
+              totalPence={placed.totalPence}
+            />
+          ) : placed.paymentChoice === "pay_on_delivery" ? (
+            <p className="mt-3 text-sm text-[var(--dim)]">
+              <strong className="text-[var(--text)]">Pay on delivery:</strong> you pay cash or
+              card when your order arrives
+              {placed.fulfilment === "collection" ? " — or when you collect it" : ""}. Staff
+              record the payment then, and your receipt is issued in the shop.
+            </p>
+          ) : (
+            <p className="mt-3 text-sm text-[var(--dim)]">
+              When staff approve your invoice, your Pay now button is waiting in{" "}
+              <strong className="text-[var(--text)]">My orders, invoices &amp; receipts</strong>{" "}
+              — and in “Find my receipt” below.
             </p>
           )}
           <div className="mt-4">
@@ -2319,9 +2931,21 @@
               />
             </div>
           </div>
-          <button type="button" className={`${primaryBtn} mt-4`} onClick={goShop}>
-            Continue shopping
-          </button>
+          <div className="mt-4 flex flex-wrap gap-3">
+            <button type="button" className={primaryBtn} onClick={goShop}>
+              Continue shopping
+            </button>
+            <button
+              type="button"
+              className={ghostBtn}
+              onClick={() => {
+                setPlaced(null);
+                savePlacedConfirmation("account", null);
+              }}
+            >
+              Close this confirmation
+            </button>
+          </div>
         </div>
       )}
 
@@ -2469,34 +3093,6 @@
             </div>
           </section>
 
-          <section id="basket-town-section" aria-labelledby="basket-town-heading" className="mt-6">
-            <h2 id="basket-town-heading" className="font-display text-xl font-bold">
-              Your delivery town
-            </h2>
-            <div className="mt-3 flex flex-wrap gap-2">
-              {(data?.towns ?? []).map((name) => (
-                <button
-                  key={name}
-                  type="button"
-                  aria-pressed={town === name}
-                  onClick={() => setTown(town === name ? "" : name)}
-                  className={`rounded-full px-4 py-2 font-semibold ${
-                    town === name
-                      ? "bg-[var(--accent)] text-[var(--on-accent)]"
-                      : "border border-[var(--border)] bg-[var(--surface)] text-[var(--text)]"
-                  }`}
-                >
-                  {name}
-                </button>
-              ))}
-            </div>
-            <p className="mt-3 text-sm text-[var(--dim)]">
-              A delivery charge applies on orders of £100 or under — including exactly £100.
-              Delivery is <strong className="text-[var(--text)]">free on orders over £100</strong>.
-              The charge is confirmed by staff on WhatsApp before you pay.
-            </p>
-          </section>
-
           <WaysToPayStrip />
 
           <section aria-labelledby="basket-total-heading" className="mt-6 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-5">
@@ -2509,10 +3105,29 @@
                 {gbp(subtotal)}
               </span>
             </div>
+            <div className="mt-1 flex items-baseline justify-between">
+              <span className="font-display text-lg font-bold">
+                {fulfilment === "collection" ? "Collection" : "Delivery"}
+              </span>
+              <span className="font-display text-xl font-bold">
+                {fulfilment === "collection"
+                  ? "£0.00 — no delivery charge"
+                  : freeDelivery
+                    ? "Free — order over £100"
+                    : town
+                      ? `${gbp(deliveryChargePence)} (${town})`
+                      : `${gbp(deliveryChargePence)} — choose your town at checkout`}
+              </span>
+            </div>
+            <div className="mt-1 flex items-baseline justify-between border-t border-[var(--border)] pt-2">
+              <span className="font-display text-lg font-bold">Total to pay</span>
+              <span className="font-display text-2xl font-extrabold text-[var(--orange)]">
+                {gbp(totalWithDelivery)}
+              </span>
+            </div>
             <p className="mt-1 text-sm text-[var(--dim)]">
-              {freeDelivery
-                ? "Delivery is free — your order is over £100."
-                : "A delivery charge applies at £100 or under; staff confirm the amount on WhatsApp."}
+              That is the whole amount — delivery included — before you pay. Nothing is added
+              afterwards. Choose Delivery or Collection at the checkout below.
             </p>
             <p className="mt-2 text-sm text-[var(--dim)]">
               <strong className="text-[var(--text)]">How paying works — two ways:</strong>{" "}
@@ -2565,6 +3180,78 @@
                 Checkout
               </h2>
 
+              <h3 className="mt-4 font-display text-lg font-bold">Delivery or collection?</h3>
+              <div className="mt-2 grid gap-2 sm:grid-cols-2">
+                <button
+                  type="button"
+                  aria-pressed={fulfilment === "delivery"}
+                  onClick={() => setFulfilment("delivery")}
+                  className={`rounded-[var(--radius)] border-2 p-4 text-left ${
+                    fulfilment === "delivery"
+                      ? "border-[var(--accent)] bg-[var(--surface-alt)]"
+                      : "border-[var(--border)] bg-[var(--surface)]"
+                  }`}
+                >
+                  <span className="font-display text-lg font-bold">Delivery</span>
+                  <span className="mt-1 block text-sm text-[var(--dim)]">
+                    We bring your order to you. The delivery charge for your town is added
+                    here, before you pay — free on orders over £100.
+                  </span>
+                </button>
+                <button
+                  type="button"
+                  aria-pressed={fulfilment === "collection"}
+                  onClick={() => setFulfilment("collection")}
+                  className={`rounded-[var(--radius)] border-2 p-4 text-left ${
+                    fulfilment === "collection"
+                      ? "border-[var(--accent)] bg-[var(--surface-alt)]"
+                      : "border-[var(--border)] bg-[var(--surface)]"
+                  }`}
+                >
+                  <span className="font-display text-lg font-bold">Collection</span>
+                  <span className="mt-1 block text-sm text-[var(--dim)]">
+                    You collect from Decena — no delivery charge. You still pay online first,
+                    then show Madam your order number and this receipt on your phone when you
+                    come.
+                  </span>
+                </button>
+              </div>
+              {fulfilment === "collection" && (
+                <p className="mt-2 text-sm">
+                  <strong>Collect from:</strong>{" "}
+                  {shopSettingsData?.collectionAddress ??
+                    "COLLECTION ADDRESS NOT SET YET — Madam: set the collection address in Staff → Shop settings (Simple Flow)."}
+                </p>
+              )}
+              {fulfilment === "delivery" && (
+                <div className="mt-4">
+                  <h3 className="font-display text-lg font-bold">Your delivery town</h3>
+                  <div className="mt-2 flex flex-wrap gap-2">
+                    {(data?.towns ?? []).map((name) => (
+                      <button
+                        key={name}
+                        type="button"
+                        aria-pressed={town === name}
+                        onClick={() => setTown(town === name ? "" : name)}
+                        className={`rounded-full px-4 py-2 font-semibold ${
+                          town === name
+                            ? "bg-[var(--accent)] text-[var(--on-accent)]"
+                            : "border border-[var(--border)] bg-[var(--surface)] text-[var(--text)]"
+                        }`}
+                      >
+                        {name}
+                      </button>
+                    ))}
+                  </div>
+                  <p className="mt-2 text-sm text-[var(--dim)]">
+                    {town
+                      ? `Delivery to ${town}: ${freeDelivery ? "free — your order is over £100" : gbp(deliveryChargePence)}, included in your total below.`
+                      : "Tap your town — its delivery charge is added to your total straight away, before you pay."}{" "}
+                    Delivery is <strong className="text-[var(--text)]">free on orders over £100</strong>.
+                  </p>
+                </div>
+              )}
+
               <h3 className="mt-4 font-display text-lg font-bold">Your order</h3>
               <ul className="mt-2 space-y-1 text-[15px]">
                 {lines.map((line) => (
@@ -2585,20 +3272,29 @@
                     <span className="text-[var(--dim)]">{gbp(cuttingTotal)}</span>
                   </li>
                 )}
-                <li className="flex items-baseline justify-between gap-3">
-                  <span>Delivery town</span>
-                  <span className="font-semibold">
-                    {town || "Not chosen yet — choose your town above"}
-                  </span>
-                </li>
-                <li className="flex items-baseline justify-between gap-3">
-                  <span>Delivery</span>
-                  <span className="text-[var(--dim)]">
-                    {freeDelivery
-                      ? "Free — your order is over £100"
-                      : "A charge applies at £100 or under — staff confirm the amount before you pay"}
-                  </span>
-                </li>
+                {fulfilment === "delivery" ? (
+                  <>
+                    <li className="flex items-baseline justify-between gap-3">
+                      <span>Delivery town</span>
+                      <span className="font-semibold">
+                        {town || "Not chosen yet — choose your town just above"}
+                      </span>
+                    </li>
+                    <li className="flex items-baseline justify-between gap-3">
+                      <span>Delivery</span>
+                      <span className="font-semibold">
+                        {freeDelivery
+                          ? "Free — your order is over £100"
+                          : gbp(deliveryChargePence)}
+                      </span>
+                    </li>
+                  </>
+                ) : (
+                  <li className="flex items-baseline justify-between gap-3">
+                    <span>Collection</span>
+                    <span className="font-semibold">No delivery charge</span>
+                  </li>
+                )}
                 {orderNote.trim() && (
                   <li className="flex items-baseline justify-between gap-3">
                     <span>What you wrote in the box</span>
@@ -2609,16 +3305,15 @@
                 )}
               </ul>
               <div className="mt-3 flex items-baseline justify-between border-t border-[var(--border)] pt-3">
-                <span className="font-display text-lg font-bold">Total</span>
+                <span className="font-display text-lg font-bold">Total to pay</span>
                 <span className="font-display text-2xl font-extrabold text-[var(--orange)]">
-                  {gbp(subtotal)}
-                  {!freeDelivery && (
-                    <span className="ml-2 align-middle text-sm font-semibold text-[var(--dim)]">
-                      + delivery charge to be confirmed
-                    </span>
-                  )}
+                  {gbp(totalWithDelivery)}
                 </span>
               </div>
+              <p className="mt-1 text-sm text-[var(--dim)]">
+                The whole amount, delivery included — this is what you pay. Nothing is added
+                afterwards.
+              </p>
 
               <h3 className="mt-6 font-display text-lg font-bold">How do you want to pay?</h3>
               <p className="mt-1 text-sm text-[var(--dim)]">
@@ -2697,11 +3392,12 @@
                 <div className="mt-6 border-t border-[var(--border)] pt-4">
                   <h3 className="font-display text-lg font-bold">Order without an account</h3>
                   <p className="mt-1 text-sm text-[var(--dim)]">
-                    Don&apos;t want to register? You don&apos;t have to. Give just your name
-                    and your mobile / WhatsApp number (your delivery town is chosen above) and
-                    place your order. No account is created and no password is asked. Your
-                    order goes straight to Decena staff as a guest order, and they will contact
-                    you on that number to confirm the delivery charge (if any) and payment.
+                    Don&apos;t want to register? You don&apos;t have to. Give your name, your
+                    address and your mobile / WhatsApp number, and place your order — no
+                    password is asked. Add your email below if you would like an account:
+                    we create it for you straight away, already approved, and keep this
+                    order under it, so your orders and receipts are saved in your account.
+                    No email? Your order still goes through as a guest order.
                   </p>
                   <div className="mt-4 grid gap-3 sm:grid-cols-2">
                     <div>
@@ -2731,6 +3427,63 @@
                         placeholder="e.g. 07506 422783"
                       />
                     </div>
+                    <div>
+                      <label className={labelClass} htmlFor="guest-order-email">
+                        Email (optional — for your account)
+                      </label>
+                      <input
+                        {...FIELDS.createGuestOrder.guestEmail}
+                        id="guest-order-email"
+                        className={inputClass}
+                        autoComplete="email"
+                        inputMode="email"
+                        value={guestEmail}
+                        onChange={(e) => setGuestEmail(e.target.value)}
+                        placeholder="you@example.co.uk"
+                      />
+                    </div>
+                  </div>
+                  {fulfilment === "delivery" && (
+                    <div className="mt-3">
+                      <label className={labelClass} htmlFor="guest-order-address">
+                        Your full address
+                      </label>
+                      <textarea
+                        {...FIELDS.createGuestOrder.guestAddress}
+                        id="guest-order-address"
+                        className={inputClass}
+                        autoComplete="street-address"
+                        rows={2}
+                        value={guestAddress}
+                        onChange={(e) => setGuestAddress(e.target.value)}
+                        placeholder="House number, street, town, postcode"
+                      />
+                    </div>
+                  )}
+                </div>
+              )}
+
+              {user && fulfilment === "delivery" && (
+                <div className="mt-6 border-t border-[var(--border)] pt-4">
+                  <h3 className="font-display text-lg font-bold">Where is it going?</h3>
+                  <p className="mt-1 text-sm text-[var(--dim)]">
+                    The address for this order. It starts with the address on your account —
+                    change it here if this order is going somewhere else.
+                  </p>
+                  <div className="mt-3">
+                    <label className={labelClass} htmlFor="order-delivery-address">
+                      Full address for this order
+                    </label>
+                    <textarea
+                      {...FIELDS.placeOrder.deliveryAddress}
+                      id="order-delivery-address"
+                      className={inputClass}
+                      autoComplete="street-address"
+                      rows={2}
+                      value={deliveryAddress || user.address}
+                      onChange={(e) => setDeliveryAddress(e.target.value)}
+                      placeholder="House number, street, town, postcode"
+                    />
                   </div>
                 </div>
               )}
@@ -2743,9 +3496,7 @@
               >
                 {placeOrder.isPending || placeGuestOrder.isPending
                   ? "Placing your order…"
-                  : user
-                    ? `Place my order — ${gbp(subtotal)}`
-                    : "Place my order — no account needed"}
+                  : `Place my order — ${gbp(totalWithDelivery)}`}
               </button>
               <FieldError message={checkoutError} />
               {!user && (
@@ -2761,6 +3512,8 @@
           )}
         </>
       )}
+
+      <FindMyReceipt />
     </div>
   );
 }
@@ -5069,6 +5822,8 @@
 
       <MyDocuments token={token} />
 
+      <FindMyReceipt />
+
       <MyWhatsapp token={token} />
 
       <form
@@ -5826,7 +6581,10 @@
           <li>
             <strong>Guest orders</strong> — if you order without an account, we store only the
             name, mobile/WhatsApp number, delivery town and the items you ordered, on that order
-            itself. No account is created. Only Decena staff can see a guest order, in their
+            itself. If you add your email at the checkout, we also create an account for you
+            with the name, email, phone number and address you gave, and keep the order in that
+            account — you set your own password later through “Forgot password” on the Sign in
+            page. With no email, no account is created. Only Decena staff can see a guest order, in their
             dashboard; it is never shown in any customer&apos;s account unless you later register
             and staff link that order to your new account at your request. We use those details
             only to prepare, deliver and take payment for that order.
@@ -7611,8 +8369,9 @@
         Find it fast — staff quick search
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
-        Type a customer name, email or phone number, an order reference like DF-1001, or a
-        product name — or jump straight to the section you need below.
+        Type a customer name, email or phone number, an order reference like DF-1001, a
+        receipt number like RCT-DF-1001-1, or a product name — or jump straight to the section
+        you need below.
       </p>
       <div className="mt-3">
         <label className={labelClass} htmlFor="staff-quick-search-input">
@@ -7625,7 +8384,7 @@
             className={`${inputClass} flex-1 text-lg`}
             type="search"
             autoComplete="off"
-            placeholder="e.g. a name, 07506…, DF-1001, turkey…"
+            placeholder="e.g. a name, 07506…, DF-1001, RCT-DF-1001-1, turkey…"
             value={query}
             onChange={(e) => setQuery(e.target.value)}
           />
@@ -7674,7 +8433,7 @@
           {data && !hasResults && (
             <p className="text-[var(--dim)]">
               No matches for “{trimmed}”. Try a customer name, email, phone number, an order
-              reference like DF-1001, or a product name.
+              reference like DF-1001, a receipt number like RCT-DF-1001-1, or a product name.
             </p>
           )}
           {data && data.customers.length > 0 && (
@@ -7735,6 +8494,7 @@
                       {order.paymentStatus === "paid" ? "Paid" : "Unpaid"}
                       {order.deliveryTown ? ` · ${order.deliveryTown}` : ""} ·{" "}
                       <strong>{gbp(order.totalPence)}</strong>
+                      {order.receiptNumber ? ` · Receipt ${order.receiptNumber}` : ""}
                     </span>
                     <button
                       type="button"
@@ -8612,8 +9372,23 @@
               <span className="rounded-full bg-[var(--accent)] px-2 py-0.5 text-sm font-semibold text-[var(--on-accent)]">
                 ★ Regular customer
               </span>
+            )}{" "}
+            {order.fulfilment === "collection" && (
+              <span className="rounded-full bg-[var(--orange)] px-2 py-0.5 text-sm font-semibold text-white">
+                Collection
+              </span>
             )}
           </p>
+          {order.queueNumber > 0 && (
+            <p className="mt-1 font-display text-base font-bold">
+              Queue number {order.queueNumber}
+              <span className="ml-2 text-sm font-semibold text-[var(--dim)]">
+                — the number the customer quotes; find this order by queue number, customer
+                name, order number or receipt number
+                {order.receiptNumber ? ` · Receipt ${order.receiptNumber}` : ""}
+              </span>
+            </p>
+          )}
           <p className="mt-1 text-sm text-[var(--dim)]">
             {ORDER_SOURCE_LABELS[order.source] ?? order.source} · placed{" "}
             {formatDateTime(order.createdAt)}
@@ -8630,8 +9405,15 @@
           <>
             <p className="text-[var(--dim)]">
               Guest order — no account. Mobile / WhatsApp: {order.customerPhone}
-              {order.deliveryTown ? ` · Deliver to ${order.deliveryTown}` : ""}
+              {order.fulfilment === "collection"
+                ? " · COLLECTION — no delivery"
+                : order.deliveryTown
+                  ? ` · Deliver to ${order.deliveryTown}`
+                  : ""}
             </p>
+            {order.orderAddress && (
+              <p className="text-[var(--dim)]">Address given at checkout: {order.orderAddress}</p>
+            )}
             <p className="text-[var(--dim)]">
               This order is not in any customer&apos;s private account. If this guest later
               registers, link it to their account below.
@@ -8643,8 +9425,12 @@
               {order.customerPhone} · {order.customerEmail}
             </p>
             <p className="text-[var(--dim)]">
-              {order.customerAddress}, {order.customerPostcode}
-              {order.deliveryTown ? ` · Deliver to ${order.deliveryTown}` : ""}
+              {order.orderAddress || `${order.customerAddress}, ${order.customerPostcode}`}
+              {order.fulfilment === "collection"
+                ? " · COLLECTION — no delivery"
+                : order.deliveryTown
+                  ? ` · Deliver to ${order.deliveryTown}`
+                  : ""}
             </p>
           </>
         )}
@@ -11541,6 +12327,171 @@
   );
 }
 
+// Simple Flow (2026-12-30): Madam's Shop settings — the delivery charge
+// for each town (default £10), the collection address printed on
+// Collection receipts, and the delivery day/time wording on receipts.
+function StaffShopSettings({ token }: { token: string }) {
+  const queryClient = useQueryClient();
+  const settings = useQuery({
+    queryKey: ["staff-shop-settings", token],
+    queryFn: () => api.staffGetShopSettings({ token }),
+  });
+  const [charges, setCharges] = useState<Record<string, string>>({});
+  const [collectionAddress, setCollectionAddress] = useState("");
+  const [deliveryInfo, setDeliveryInfo] = useState("");
+  const [loaded, setLoaded] = useState(false);
+  const [error, setError] = useState("");
+  const [saved, setSaved] = useState(false);
+
+  useEffect(() => {
+    const data = settings.data?.settings;
+    if (data && !loaded) {
+      const next: Record<string, string> = {};
+      for (const entry of data.deliveryCharges) {
+        next[entry.town] = (entry.chargePence / 100).toFixed(2);
+      }
+      setCharges(next);
+      setCollectionAddress(data.collectionAddress);
+      setDeliveryInfo(data.deliveryInfo);
+      setLoaded(true);
+    }
+  }, [settings.data, loaded]);
+
+  const save = useMutation({
+    mutationFn: async () =>
+      await api.staffUpdateShopSettings({
+        token,
+        collectionAddress: collectionAddress.trim(),
+        deliveryInfo: deliveryInfo.trim(),
+        deliveryCharges: (settings.data?.settings.deliveryCharges ?? []).map((entry) => ({
+          town: entry.town,
+          chargePence: Math.round(Number(charges[entry.town] ?? "10") * 100),
+        })),
+      }),
+    onSuccess: () => {
+      setError("");
+      setSaved(true);
+      setLoaded(false);
+      queryClient.invalidateQueries({ queryKey: ["staff-shop-settings", token] });
+      queryClient.invalidateQueries({ queryKey: ["shop-settings"] });
+      queryClient.invalidateQueries({ queryKey: ["staff-audit"] });
+    },
+    onError: (err) =>
+      setError(err instanceof Error ? err.message : "The Shop settings could not be saved."),
+  });
+
+  const submit = () => {
+    for (const [town, text] of Object.entries(charges)) {
+      const value = Number(text);
+      if (text.trim() === "" || !Number.isFinite(value) || value < 0 || value > 1000) {
+        setError(`The delivery charge for ${town} must be a number of pounds from £0 to £1,000.`);
+        return;
+      }
+    }
+    setSaved(false);
+    save.mutate();
+  };
+
+  return (
+    <section
+      id="staff-shop-settings"
+      aria-labelledby="staff-shop-settings-heading"
+      className="mt-8 scroll-mt-36 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-4 sm:p-5"
+    >
+      <h2 id="staff-shop-settings-heading" className="font-display text-xl font-bold">
+        Shop settings — delivery charges &amp; collection (Simple Flow)
+      </h2>
+      <p className="mt-1 text-sm text-[var(--dim)]">
+        These are Madam&apos;s own settings for the simple checkout. The delivery charge for
+        the customer&apos;s town is added to their order <strong>before</strong> they pay, so
+        the total they see is the total they pay. Delivery stays free on orders over £100.
+        A Collection order never has a delivery charge.
+      </p>
+      {settings.isPending && <p className="mt-3 text-[var(--dim)]">Loading the Shop settings…</p>}
+      {settings.error && (
+        <p className="mt-3 text-[var(--dim)]">
+          The Shop settings could not be loaded.{" "}
+          <button type="button" className="underline" onClick={() => settings.refetch()}>
+            Try again
+          </button>
+        </p>
+      )}
+      {settings.data && (
+        <div className="mt-4 space-y-4">
+          <div>
+            <h3 className="font-display text-base font-bold">Delivery charge for each town (£)</h3>
+            <div className="mt-2 grid gap-3 sm:grid-cols-2">
+              {settings.data.settings.deliveryCharges.map((entry) => (
+                <div key={entry.town}>
+                  <label className={labelClass} htmlFor={`shop-charge-${entry.town}`}>
+                    {entry.town}
+                  </label>
+                  <input
+                    id={`shop-charge-${entry.town}`}
+                    className={inputClass}
+                    inputMode="decimal"
+                    value={charges[entry.town] ?? ""}
+                    onChange={(e) =>
+                      setCharges((prev) => ({ ...prev, [entry.town]: e.target.value }))
+                    }
+                  />
+                </div>
+              ))}
+            </div>
+            <p className="mt-2 text-sm text-[var(--dim)]">
+              Every town starts at £10.00. Change any town to Madam&apos;s own charge for that
+              area; £0.00 means delivery to that town is free.
+            </p>
+          </div>
+          <div>
+            <label className={labelClass} htmlFor="shop-collection-address">
+              Collection address (printed on Collection receipts)
+            </label>
+            <textarea
+              id="shop-collection-address"
+              className={inputClass}
+              rows={2}
+              value={collectionAddress}
+              onChange={(e) => setCollectionAddress(e.target.value)}
+              placeholder="The real address customers collect from"
+            />
+            <p className="mt-1 text-sm text-[var(--dim)]">
+              Until Madam puts the real collection address here, Collection receipts honestly
+              show that it is not set yet — put the real address in and save.
+            </p>
+          </div>
+          <div>
+            <label className={labelClass} htmlFor="shop-delivery-info">
+              Delivery day &amp; time wording (shown on receipts)
+            </label>
+            <textarea
+              id="shop-delivery-info"
+              className={inputClass}
+              rows={2}
+              value={deliveryInfo}
+              onChange={(e) => setDeliveryInfo(e.target.value)}
+              placeholder="e.g. Delivered Friday or Saturday of the delivery weekend"
+            />
+            <p className="mt-1 text-sm text-[var(--dim)]">
+              Madam&apos;s delivery days and times, in her own words. If a delivery slot is set
+              on an order itself, that slot shows on the receipt instead.
+            </p>
+          </div>
+          <FieldError message={error} />
+          {saved && (
+            <p role="status" className="text-sm font-semibold">
+              Saved — the Shop settings are live in the checkout now.
+            </p>
+          )}
+          <button type="button" className={primaryBtn} disabled={save.isPending} onClick={submit}>
+            {save.isPending ? "Saving…" : "Save Shop settings"}
+          </button>
+        </div>
+      )}
+    </section>
+  );
+}
+
 function StaffView({
   token,
   user,
@@ -11750,7 +12701,7 @@
             ["Staff quick search", "The search box at the very top of this staff page finds customers by name, email or phone, orders by reference or customer, and products by name — and its jump links take staff straight to creating an order for a customer, the orders dashboard, products & stock, the WhatsApp inbox, connection settings, accounts and the audit log in one tap. Searching is staff-only and audit-logged."],
             ["Customer reviews & likes", "Customers leave a star rating (1–5) and a written review on any product or combo, and a review of the overall service on the shop front; guests review with just their name, and a signed-in customer's review carries their account name. Every review starts as waiting-for-approval and appears on the shop only once staff approve it in the Customer reviews section below — staff can also remove a review completely, which deletes it and takes it out of the average rating. Each product card shows its average rating from approved reviews, its approved reviews, and a Like button: one like per product per customer browser, tapping again removes it."],
             ["Website traffic — Admin only", "The shop counts visits to the customer-facing pages (shop front, basket, Contact Us) and views of individual products and combos in its own database, using only an anonymous random marker from the visitor's browser — no third-party tracker, no names or personal details, and no link to any account. The figures (visits and unique visitors today, this week, this month and in total, the most-visited pages and the most-viewed products and combos) live in the Traffic section of the Admin page, for Admin accounts only; counting starts from when the feature was added."],
-            ["Guest ordering (before Stage 6)", "A customer who does not want to register can order from the basket with only a name, mobile/WhatsApp number and delivery town — no account is created and no password is asked. The server prices the order exactly like a staff-created order (current prices, cutting £2 per box, free delivery over £100, otherwise the charge stays “to be confirmed” for staff). The order appears here as a guest order with its unpaid/paid status, separate from every customer's private account, and staff can link it to a customer account from the order card if that guest later registers."],
+            ["Guest ordering (before Stage 6)", "A customer who does not want to register can order from the basket with only a name, mobile/WhatsApp number and delivery town — no password is asked at checkout. If the guest adds an email that is not already on an account, the shop creates their account at checkout (active straight away — there is no approval step) and keeps the order in it; the customer sets a password later through Forgot password. With no email, the order appears here as a guest order with its unpaid/paid status, separate from every customer's private account, and staff can link it to a customer account from the order card if that guest later registers."],
           ].map(([title, detail]) => (
             <li key={title} className="flex gap-3 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-4">
               <span aria-hidden="true" className="font-display text-lg font-extrabold text-[var(--accent)]">✓</span>
@@ -11794,6 +12745,8 @@
 
       <StaffEmail token={token} />
 
+      <StaffShopSettings token={token} />
+
       <section id="staff-accounts" aria-labelledby="accounts-heading" className="mt-8 scroll-mt-36">
         <h2 id="accounts-heading" className="font-display text-xl font-bold">
           Accounts and roles
diff -ruN a/runtime/db.ts b/runtime/db.ts
--- a/runtime/db.ts	2026-12-30 18:50:47.102072278 +0000
+++ b/runtime/db.ts	2026-12-30 18:50:47.103635024 +0000
@@ -1,7 +1,7 @@
 // The shop's own database for the standalone server: a local SQLite file
 // through libSQL — the same Drizzle driver family the Muse platform used
 // (its ctx.db was a libSQL database), with the shop's unchanged schema and
-// migrations 0001–0041.
+// migrations 0001–0042.
 
 import { createClient } from "@libsql/client";
 import { drizzle, type LibSQLDatabase } from "drizzle-orm/libsql";
diff -ruN a/server/src/actions.ts b/server/src/actions.ts
--- a/server/src/actions.ts	2026-12-30 18:50:47.057398617 +0000
+++ b/server/src/actions.ts	2026-12-30 18:50:47.059398617 +0000
@@ -86,11 +86,22 @@
 // Government Gateway login or hand the pack to their accountant.
 // Guest ordering (before Stage 6, at the owner's request): a customer who
 // does not want to register can order from the basket with only a name,
-// mobile/WhatsApp number and delivery town. No account is created and no
-// password is asked; the order is stored as a guest order (user_id null,
-// guest name/phone on the order) so it appears in the staff dashboard with
-// its unpaid/paid status, separate from every customer's private account,
-// until staff link it to an account if that guest later registers.
+// mobile/WhatsApp number and delivery town. No password is asked at
+// checkout. Auto-account (owner's instruction, 2026-12-30 evening): if
+// the guest gives an email address that does not already belong to an
+// account, an account is created for them at order placement — active
+// straight away (this codebase has no account-approval step; accounts
+// are live the moment they are created) — and the order is linked to
+// it, so the guest gets everything a registered customer gets. The
+// account is created with a random password nobody knows; the customer
+// claims it later through the ordinary "forgot password" code route on
+// the Sign in page (set a password, then sign in — their orders and
+// receipts are waiting in their account). If the email already belongs
+// to an account, no duplicate is created and the order stays a guest
+// order (staff can link it with staffLinkGuestOrder). With no email,
+// the order stays a guest order (user_id null, guest name/phone on the
+// order) and Find my receipt (order number + phone) is the way back to
+// it.
 //
 // Security model:
 //   - Passwords: PBKDF2-SHA256 (100k iterations) with a per-user random salt;
@@ -125,6 +136,11 @@
 
 const CUTTING_PENCE = 200; // £2 per box
 const FREE_DELIVERY_OVER_PENCE = 10000; // free delivery on orders over £100
+// Simple Flow (2026-12-30): the default delivery charge for a town with
+// no staff-set charge of its own — £10. Madam can set a different charge
+// per town in the Shop settings (shop_settings.delivery_charges); a
+// Collection order never has a delivery charge.
+const DEFAULT_DELIVERY_CHARGE_PENCE = 1000; // £10
 const WHATSAPP_NUMBER = "447506422783";
 const TOWNS = [
   "Ipswich",
@@ -1688,6 +1704,99 @@
   return inserted;
 }
 
+// ---------------------------------------------------------------------------
+// Simple Flow shop settings (2026-12-30): the single shop_settings row —
+// Madam's collection address, her delivery day/time wording, and the
+// per-town delivery charges. Same single-row settings pattern as the
+// WhatsApp / email settings.
+// ---------------------------------------------------------------------------
+
+type ShopSettingsRow = typeof schema.shopSettings.$inferSelect;
+
+async function ensureShopSettings(ctx: Ctx): Promise<ShopSettingsRow> {
+  const db = ctx.db<typeof schema>();
+  const [existing] = await db.select().from(schema.shopSettings).limit(1);
+  if (existing) return existing;
+  const [inserted] = await db.insert(schema.shopSettings).values({}).returning();
+  if (!inserted) throw new Error("Shop settings could not be prepared.");
+  return inserted;
+}
+
+// The stored charges are a JSON map of town -> pence. Anything unreadable
+// or missing falls back to the default charge, town by town — a bad
+// settings value must never break checkout.
+function deliveryChargesMap(row: ShopSettingsRow): Record<string, number> {
+  let parsed: unknown = null;
+  try {
+    parsed = JSON.parse(row.deliveryCharges) as unknown;
+  } catch {
+    parsed = null;
+  }
+  const map: Record<string, number> = {};
+  for (const town of TOWNS) {
+    const raw =
+      parsed !== null && typeof parsed === "object"
+        ? (parsed as Record<string, unknown>)[town]
+        : undefined;
+    map[town] =
+      typeof raw === "number" && Number.isInteger(raw) && raw >= 0 && raw <= 100000
+        ? raw
+        : DEFAULT_DELIVERY_CHARGE_PENCE;
+  }
+  return map;
+}
+
+const shopSettingsSchema = z.object({
+  collectionAddress: z.string(),
+  deliveryInfo: z.string(),
+  deliveryCharges: z.array(z.object({ town: z.string(), chargePence: z.number() })),
+  freeDeliveryOverPence: z.number(),
+  defaultDeliveryChargePence: z.number(),
+});
+
+function toShopSettings(
+  row: ShopSettingsRow,
+): z.infer<typeof shopSettingsSchema> {
+  const map = deliveryChargesMap(row);
+  return {
+    collectionAddress: row.collectionAddress,
+    deliveryInfo: row.deliveryInfo,
+    deliveryCharges: TOWNS.map((town) => ({
+      town,
+      chargePence: map[town] ?? DEFAULT_DELIVERY_CHARGE_PENCE,
+    })),
+    freeDeliveryOverPence: FREE_DELIVERY_OVER_PENCE,
+    defaultDeliveryChargePence: DEFAULT_DELIVERY_CHARGE_PENCE,
+  };
+}
+
+// The ONE delivery-charge rule for the simple checkout, used by guest
+// and signed-in order placement alike: Collection is always £0; a
+// delivery order over the free-delivery threshold is £0; anything else
+// pays its town's charge (default £10). Never null — the customer sees
+// the full total, delivery included, BEFORE they pay.
+function simpleDeliveryPence(args: {
+  fulfilment: string;
+  deliveryTown: string;
+  goodsPence: number;
+  charges: Record<string, number>;
+}): number {
+  if (args.fulfilment === "collection") return 0;
+  if (args.goodsPence > FREE_DELIVERY_OVER_PENCE) return 0;
+  return args.charges[args.deliveryTown] ?? DEFAULT_DELIVERY_CHARGE_PENCE;
+}
+
+// Phone comparison for the Find-my-receipt lookup: digits only, with a
+// UK trunk/country-code normalisation so "07506…", "+44 7506…" and
+// "447506…" all match the number on the order.
+function normalisePhoneDigits(value: string): string {
+  let digits = value.replace(/\D/g, "");
+  if (digits.startsWith("44") && digits.length >= 12) {
+    digits = `0${digits.slice(2)}`;
+  }
+  return digits;
+}
+
 async function ensureEmailAddresses(ctx: Ctx): Promise<EmailAddressRow[]> {
   const db = ctx.db<typeof schema>();
   const existing = await db
@@ -2166,6 +2275,22 @@
   // this order is marked Regular by staff/Admin, so staff see a Regular
   // badge on the order. Guests are never Regulars.
   customerIsRegular: z.boolean(),
+  // Simple Flow (2026-12-30): the order's place in the staff queue —
+  // 1, 2, 3 … in arrival order across all orders (0 when the caller did
+  // not compute it). Madam matches a collecting customer by this number,
+  // by the customer's name, by the order reference or by the receipt
+  // number.
+  queueNumber: z.number(),
+  // "delivery" or "collection" (Simple Flow): collection orders carry a
+  // Collection badge on the staff side and no delivery charge.
+  fulfilment: z.string(),
+  // The address the customer gave at checkout for THIS order (a guest's
+  // guestAddress, or a signed-in customer's deliveryAddress; "" when the
+  // order predates the Simple Flow — staff then use the account address).
+  orderAddress: z.string(),
+  // The latest receipt number issued for this order (RCT-…), or null
+  // until a payment has been made and a receipt issued.
+  receiptNumber: z.string().nullable(),
   // The way the customer chose to pay at the basket checkout ("" when
   // they did not choose there — e.g. a staff-keyed WhatsApp order).
   paymentChoice: z.string(),
@@ -2232,6 +2357,7 @@
 async function toStaffOrder(
   ctx: Ctx,
   row: OrderRow,
+  queueNumber = 0,
 ): Promise<z.infer<typeof staffOrderSchema>> {
   const db = ctx.db<typeof schema>();
   const customer =
@@ -2269,6 +2395,12 @@
     .select({ packed: schema.packingItems.packed })
     .from(schema.packingItems)
     .where(eq(schema.packingItems.orderId, row.id));
+  const [latestReceipt] = await db
+    .select({ number: schema.receipts.number })
+    .from(schema.receipts)
+    .where(eq(schema.receipts.orderId, row.id))
+    .orderBy(desc(schema.receipts.id))
+    .limit(1);
   return {
     id: row.id,
     reference: row.reference,
@@ -2288,6 +2420,10 @@
     paymentStatus: row.paymentStatus,
     isTestOrder: row.isTestOrder,
     customerIsRegular: isGuest ? false : (customer?.isRegular ?? false),
+    queueNumber,
+    fulfilment: row.fulfilment,
+    orderAddress: isGuest ? row.guestAddress : row.deliveryAddress,
+    receiptNumber: latestReceipt?.number || null,
     paymentChoice: row.paymentChoice,
     deliveryTown: row.deliveryTown,
     deliveryNote: row.deliveryNote,
@@ -2986,7 +3122,10 @@
   // charge stays; an order that was free only because it was over £100
   // goes back to "to be confirmed" if it drops to £100 or under.
   let deliveryPence: number | null;
-  if (goodsPence > FREE_DELIVERY_OVER_PENCE) {
+  if (order.fulfilment === "collection") {
+    // Simple Flow: a collection order never gains a delivery charge.
+    deliveryPence = 0;
+  } else if (goodsPence > FREE_DELIVERY_OVER_PENCE) {
     deliveryPence = 0;
   } else if (order.deliveryPence === 0 && order.totalPence - (order.deliveryPence ?? 0) > FREE_DELIVERY_OVER_PENCE) {
     deliveryPence = null;
@@ -4400,6 +4539,20 @@
 // secret, so a customer can never be charged twice for one invoice by
 // tapping Pay twice. Choosing card cancels any pay-on-delivery choice
 // still waiting, so an invoice has only one live payment path.
+// Auto-account (2026-12-30): an order placed by a guest at the basket
+// checkout carries the guest's name and mobile on the order itself —
+// only createGuestOrder ever sets them. Linking that order afterwards
+// (to the account auto-created at the same checkout, or by staff with
+// staffLinkGuestOrder) does not change who the order belongs to, so
+// the guest payment routes — reached by the invoice payment link,
+// which is the guest's own credential — keep recognising it via this
+// test instead of the invoice's userId alone. An order placed while
+// signed in never carries guest details, so an account customer's
+// invoice is still refused by those routes, exactly as before.
+function isGuestPlacedOrder(order: OrderRow): boolean {
+  return order.guestPhone.trim() !== "";
+}
+
 async function startCardCheckout(
   ctx: Ctx,
   args: {
@@ -8840,9 +8993,17 @@
             return row.status === "cancelled";
         }
       };
+      // Simple Flow: the staff queue number — every order's place in
+      // arrival order (1, 2, 3 …) across all orders, so the number a
+      // collecting customer quotes is the number Madam sees, whichever
+      // filter she is looking at.
+      const arrivalRows = [...rows].sort(
+        (a, b) => a.createdAt.getTime() - b.createdAt.getTime() || a.id - b.id,
+      );
+      const queueById = new Map(arrivalRows.map((row, index) => [row.id, index + 1]));
       const orders: z.infer<typeof staffOrderSchema>[] = [];
       for (const row of rows.filter(matches)) {
-        orders.push(await toStaffOrder(ctx, row));
+        orders.push(await toStaffOrder(ctx, row, queueById.get(row.id) ?? 0));
       }
       await audit(
         ctx,
@@ -9262,11 +9423,27 @@
 
   createGuestOrder: defineAction({
     description:
-      "Guest ordering (no account): places an order from the basket checkout with only the guest's name, mobile/WhatsApp number and delivery town — no account is created and no password is asked. The server prices every line from the products' current prices, checks stock, adds cutting at £2 per box, and applies the delivery rules (free over £100; at £100 or under the charge stays 'to be confirmed' for staff). The way the guest chose to pay at the checkout (card, Apple Pay, Google Pay, Klarna, Clearpay, PayPal or pay on delivery) is saved on the order, shown to staff on the order card, and carried through so the payment step opens with it already selected. Two ways to pay (2026-12-30): if the guest also chose Pay now (paymentTiming 'pay_now') with a card/online way, the automatic invoice is auto-approved at order placement (recorded as auto-approved at checkout, audit-logged) and the guest can pay immediately from the payment link returned in the response; otherwise the invoice stays a draft until staff approve it (Way 2), or the guest pays on delivery. The order is stored as a guest order (no account) so it appears in the staff dashboard as unpaid, separate from every customer's private account, and an order alert with its details is automatically created for the business WhatsApp number +44 7506 422783 through the Stage 4 system (simulated on staging). The deliveryNote carries anything the guest wrote in the basket's write-in box ('Anything else you need? Write it here'); it is stored on the order, shown to staff on the order card and included in the business WhatsApp alert. Audit-logged.",
+      "Guest ordering: places an order from the basket checkout with the guest's name, full address, mobile/WhatsApp number and — for delivery — their delivery town, all in the one checkout — no password is asked at checkout. Auto-account (owner's instruction, 2026-12-30): if the guest also gives an email address that does not already belong to an account, a customer account is created for them at placement — active straight away (accounts in this shop are live on creation; there is no approval queue) — and the order (with its invoice, payments and receipts) is linked to that account, so the guest gets everything a registered customer gets. The account's password is a random value nobody knows; the customer claims the account later through the ordinary forgot-password code route on the Sign in page. If the email already belongs to an account, no duplicate is made and the order stays a guest order. With no email, the order is a plain guest order as before. Simple Flow (2026-12-30): the customer chooses Delivery or Collection in the checkout; the server prices every line from the products' current prices, checks stock, adds cutting at £2 per box, and settles the delivery charge BEFORE the order is placed (the town's charge from the Shop settings, default £10; free over £100; always £0 for Collection), so the total the guest sees and pays includes delivery. The way the guest chose to pay at the checkout (card, Apple Pay, Google Pay, Klarna, Clearpay, PayPal or pay on delivery) is saved on the order, shown to staff on the order card, and carried through so the payment step opens with it already selected. Two ways to pay (2026-12-30): if the guest also chose Pay now (paymentTiming 'pay_now') with a card/online way, the automatic invoice is auto-approved at order placement (recorded as auto-approved at checkout, audit-logged) and the guest can pay immediately from the payment link returned in the response; otherwise the invoice stays a draft until staff approve it (Way 2), or the guest pays on delivery. The order appears in the staff dashboard as unpaid — under the guest's own new account when one was auto-created, otherwise as a guest order separate from every customer's private account — and an order alert with its details is automatically created for the business WhatsApp number +44 7506 422783 through the Stage 4 system (simulated on staging). The deliveryNote carries anything the guest wrote in the basket's write-in box ('Anything else you need? Write it here'); it is stored on the order, shown to staff on the order card and included in the business WhatsApp alert. Audit-logged.",
     request: z.object({
       guestName: z.string().trim().min(2).max(120),
       guestPhone: z.string().trim().min(7).max(30),
-      deliveryTown: z.string().trim().min(1).max(60),
+      // Simple Flow (2026-12-30): the guest's full address, asked at the
+      // same checkout as name and phone. Required for a delivery order;
+      // a collection order may leave it out.
+      guestAddress: z.string().trim().max(400).default(""),
+      // Auto-account (2026-12-30): the guest's email, OPTIONAL — never
+      // required to order. If it is a valid address that does not
+      // already belong to an account, an account is created for the
+      // guest at placement and the order is linked to it. An address
+      // that is not a valid email is simply ignored (checkout never
+      // fails over it); validation is done by hand in the handler, not
+      // by the schema, for exactly that reason.
+      guestEmail: z.string().trim().max(200).default(""),
+      // Simple Flow: "delivery" (default) or "collection". The town is
+      // chosen INSIDE the checkout now and is only needed for delivery;
+      // older clients that always send a town are unaffected.
+      fulfilment: z.enum(["delivery", "collection"]).default("delivery"),
+      deliveryTown: z.string().trim().max(60).default(""),
       items: z
         .array(
           z.object({
@@ -9289,13 +9466,24 @@
       deliveryPence: z.number().nullable(),
       payNow: z.boolean(),
       invoiceNumber: z.string().nullable(),
+      invoiceId: z.number().nullable(),
       paymentLink: z.string().nullable(),
+      // Auto-account (2026-12-30): true when this order created the
+      // guest a customer account (active straight away) and was linked
+      // to it; accountEmail is the address the account was created
+      // under. Both stay false/null for a plain guest order and when
+      // the email already belonged to an account.
+      accountCreated: z.boolean(),
+      accountEmail: z.string().nullable(),
     }),
     async handler(ctx, args) {
       const db = ctx.db<typeof schema>();
-      if (!TOWNS.includes(args.deliveryTown)) {
+      if (args.fulfilment === "delivery" && !TOWNS.includes(args.deliveryTown)) {
         throw new Error("Choose one of the delivery towns.");
       }
+      if (args.fulfilment === "delivery" && args.guestAddress.trim().length < 5) {
+        throw new Error("Enter your full address so we know where to deliver.");
+      }
       if (args.paymentTiming === "pay_later" && args.paymentChoice && args.paymentChoice !== "pay_on_delivery") {
         throw new Error(
           "Order now, pay later is for Decena Regular customers with an account — please choose Pay now, or pay on delivery.",
@@ -9348,8 +9536,19 @@
       }
       const cuttingPence = args.cuttingBoxes * CUTTING_PENCE;
       const goodsPence = itemsPence + cuttingPence;
-      const deliveryPence = goodsPence > FREE_DELIVERY_OVER_PENCE ? 0 : null;
-      const totalPence = goodsPence + (deliveryPence ?? 0);
+      // Simple Flow: the delivery charge is settled HERE, before the
+      // order is placed — the town's charge from the Shop settings
+      // (default £10), free over £100, always £0 for collection — so the
+      // total the guest sees and pays includes delivery. Never "to be
+      // confirmed" any more.
+      const shopSettingsRow = await ensureShopSettings(ctx);
+      const deliveryPence = simpleDeliveryPence({
+        fulfilment: args.fulfilment,
+        deliveryTown: args.deliveryTown,
+        goodsPence,
+        charges: deliveryChargesMap(shopSettingsRow),
+      });
+      const totalPence = goodsPence + deliveryPence;
       const reference = await nextOrderReference(ctx);
       const [order] = await db
         .insert(schema.orders)
@@ -9357,6 +9556,8 @@
           userId: null,
           guestName: args.guestName,
           guestPhone: args.guestPhone,
+          guestAddress: args.guestAddress,
+          fulfilment: args.fulfilment,
           reference,
           status: "new",
           source: "online",
@@ -9395,7 +9596,7 @@
         null,
         `Guest: ${args.guestName}`,
         "guest_order_created",
-        `Guest order ${reference} placed by ${args.guestName} (${args.guestPhone}) for delivery to ${args.deliveryTown} — ${lines.length} item line(s), total £${gbpText(totalPence)}. No account created.${
+        `Guest order ${reference} placed by ${args.guestName} (${args.guestPhone}) for delivery to ${args.deliveryTown} — ${lines.length} item line(s), total £${gbpText(totalPence)}.${
           args.paymentChoice
             ? ` At the basket checkout they chose to pay by ${checkoutChoiceLabel(args.paymentChoice)}.`
             : ""
@@ -9430,6 +9631,90 @@
         // The order is saved either way; staff can generate the invoice
         // from the order card.
       }
+      // Auto-account (owner's instruction, 2026-12-30 evening): "people
+      // that not registered, you just put account. Let them approve for
+      // them." If the guest gave an email that does not already belong
+      // to an account, create their account NOW — active straight away
+      // (this codebase has no approval/status field: an account is live
+      // the moment it is created, exactly like a self-registration) —
+      // and link this order, its invoice, payments and receipts to it
+      // (the same linking staffLinkGuestOrder does by hand), so the
+      // guest gets everything a registered customer gets. The password
+      // is a random value nobody knows — never the guest's name, phone
+      // or anything guessable, and nothing is emailed (the shop's email
+      // is simulated). The customer claims the account later through
+      // the ordinary forgot-password code route on the Sign in page:
+      // set a password, sign in, and this order is in their account.
+      // If the email already belongs to an account: no duplicate, no
+      // failure — the order stays a guest order (linking on an
+      // unverified typed email alone would let anyone drop orders into
+      // someone else's account; staff can link it by hand instead).
+      // A failure here never blocks the order itself.
+      let accountCreated = false;
+      let accountEmail: string | null = null;
+      let linkedUserId: number | null = null;
+      const guestEmail = args.guestEmail.trim().toLowerCase();
+      if (/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(guestEmail)) {
+        try {
+          const [existingUser] = await db
+            .select()
+            .from(schema.users)
+            .where(eq(schema.users.email, guestEmail))
+            .limit(1);
+          if (!existingUser) {
+            const salt = randomHex(16);
+            const passwordHash = await hashPassword(randomHex(32), salt);
+            const [newUser] = await db
+              .insert(schema.users)
+              .values({
+                fullName: args.guestName,
+                email: guestEmail,
+                phone: args.guestPhone,
+                address: args.guestAddress,
+                postcode: "",
+                passwordHash,
+                passwordSalt: salt,
+                role: "customer",
+                whatsappConsent: false,
+              })
+              .returning();
+            if (newUser) {
+              await db
+                .update(schema.orders)
+                .set({ userId: newUser.id, updatedAt: new Date() })
+                .where(eq(schema.orders.id, order.id));
+              await db
+                .update(schema.invoices)
+                .set({ userId: newUser.id })
+                .where(eq(schema.invoices.orderId, order.id));
+              await db
+                .update(schema.payments)
+                .set({ userId: newUser.id })
+                .where(eq(schema.payments.orderId, order.id));
+              await db
+                .update(schema.receipts)
+                .set({ userId: newUser.id })
+                .where(eq(schema.receipts.orderId, order.id));
+              accountCreated = true;
+              accountEmail = guestEmail;
+              linkedUserId = newUser.id;
+              await audit(
+                ctx,
+                newUser.id,
+                guestEmail,
+                "account_created_at_checkout",
+                `Account created automatically at guest checkout for ${args.guestName} (${args.guestPhone}) and approved/active straight away — no staff approval step exists or was needed. Guest order ${reference} linked to the account. The password is a random value nobody knows; the customer sets their own through the forgot-password code route on the Sign in page.`,
+              );
+            }
+          }
+        } catch {
+          // The order is saved either way; it simply stays a guest
+          // order, and Find my receipt still reaches it.
+          accountCreated = false;
+          accountEmail = null;
+          linkedUserId = null;
+        }
+      }
       // well: an automatic Stage 4 order alert is created for
       // +44 7506 422783, exactly like a registered customer's order. A
       // failure here never blocks the order itself.
@@ -9472,12 +9757,20 @@
         }
       }
       // Stage 9: the order confirmation also goes by email, alongside
-      // the WhatsApp alert. A guest order has no email address, so the
-      // send is recorded as failed with the fallback noted (the business
-      // WhatsApp alert and the guest's mobile). It never blocks the order.
+      // the WhatsApp alert. A guest order with no auto-created account
+      // has no email address, so the send is recorded as failed with
+      // the fallback noted (the business WhatsApp alert and the guest's
+      // mobile); with one, it is recorded against the account's email.
+      // Either way the send is simulated and never blocks the order.
       try {
         await sendOrderConfirmationEmail(ctx, {
-          order,
+          // When the auto-account step linked the order, the
+          // confirmation is recorded against that account's email (the
+          // send itself is simulated — email hosting is not connected);
+          // otherwise the order is a plain guest order and the send is
+          // recorded as failed with the WhatsApp/phone fallback, as
+          // before.
+          order: linkedUserId !== null ? { ...order, userId: linkedUserId } : order,
           itemsSummary: lines.map((line) => `${line.quantity} × ${line.name}`).join("; "),
           actorUserId: null,
           actorLabel: `Guest: ${args.guestName}`,
@@ -9496,17 +9789,25 @@
           guestInvoice !== null &&
           isPayNowOrder({ paymentTiming: args.paymentTiming, paymentChoice: args.paymentChoice }),
         invoiceNumber: guestInvoice?.number ?? null,
+        invoiceId: guestInvoice?.id ?? null,
         paymentLink: guestInvoice?.paymentLink ?? null,
+        accountCreated,
+        accountEmail,
       };
     },
   }),
 
   placeOrder: defineAction({
     description:
-      "Basket checkout (signed-in customer): places an order from the customer's own saved basket at the checkout step. The server reads the basket itself (never trusting the browser), prices every line from the products' current prices, checks stock, adds cutting at £2 per box, and applies the delivery rules (free over £100; at £100 or under the charge stays 'to be confirmed' for staff). The way the customer chose to pay at the checkout (card, Apple Pay, Google Pay, Klarna, Clearpay, PayPal or pay on delivery) is saved on the order, shown to staff on the order card, and carried through so the payment step opens with it already selected. Two ways to pay (2026-12-30): if the customer also chose Pay now (paymentTiming 'pay_now') with a card/online way, the automatic invoice is auto-approved at order placement (recorded as auto-approved at checkout, audit-logged) and the customer can pay immediately; otherwise the invoice stays a draft until staff approve it (Way 2), or the customer pays on delivery. The order starts 'new' and 'unpaid', its first invoice version is created automatically (Stage 6), an order alert is created for the business WhatsApp number +44 7506 422783 through the Stage 4 system (simulated on staging), and the customer's basket is emptied. The deliveryNote carries anything the customer wrote in the basket's write-in box ('Anything else you need? Write it here' — an item they could not find, a swap, or their order in their own words); it is stored on the order, shown to staff on the order card and included in the business WhatsApp alert. Audit-logged.",
+      "Basket checkout (signed-in customer): places an order from the customer's own saved basket at the checkout step. The server reads the basket itself (never trusting the browser), prices every line from the products' current prices, checks stock, adds cutting at £2 per box, and — Simple Flow (2026-12-30) — settles the delivery charge BEFORE the order is placed, exactly as for guests: the customer chooses Delivery or Collection and gives the address for this order in the one checkout; the town's charge comes from the Shop settings (default £10), free over £100, always £0 for Collection, included in the total before they pay. The way the customer chose to pay at the checkout (card, Apple Pay, Google Pay, Klarna, Clearpay, PayPal or pay on delivery) is saved on the order, shown to staff on the order card, and carried through so the payment step opens with it already selected. Two ways to pay (2026-12-30): if the customer also chose Pay now (paymentTiming 'pay_now') with a card/online way, the automatic invoice is auto-approved at order placement (recorded as auto-approved at checkout, audit-logged) and the customer can pay immediately; otherwise the invoice stays a draft until staff approve it (Way 2), or the customer pays on delivery. The order starts 'new' and 'unpaid', its first invoice version is created automatically (Stage 6), an order alert is created for the business WhatsApp number +44 7506 422783 through the Stage 4 system (simulated on staging), and the customer's basket is emptied. The deliveryNote carries anything the customer wrote in the basket's write-in box ('Anything else you need? Write it here' — an item they could not find, a swap, or their order in their own words); it is stored on the order, shown to staff on the order card and included in the business WhatsApp alert. Audit-logged.",
     request: z.object({
       token: z.string().min(1),
-      deliveryTown: z.string().trim().min(1).max(60),
+      // Simple Flow (2026-12-30): the town is chosen inside the checkout
+      // and is only needed for delivery; deliveryAddress is the address
+      // for THIS order (empty falls back to the account address).
+      fulfilment: z.enum(["delivery", "collection"]).default("delivery"),
+      deliveryTown: z.string().trim().max(60).default(""),
+      deliveryAddress: z.string().trim().max(400).default(""),
       cuttingBoxes: z.number().int().min(0).max(200).default(0),
       deliveryNote: z.string().trim().max(500).default(""),
       paymentChoice: checkoutPaymentChoiceEnum,
@@ -9520,6 +9821,7 @@
       deliveryPence: z.number().nullable(),
       payNow: z.boolean(),
       invoiceNumber: z.string().nullable(),
+      invoiceId: z.number().nullable(),
       paymentLink: z.string().nullable(),
     }),
     async handler(ctx, args) {
@@ -9534,7 +9836,7 @@
           "Order now, pay later is for Decena Regular customers — please choose Pay now, or pay on delivery.",
         );
       }
-      if (!TOWNS.includes(args.deliveryTown)) {
+      if (args.fulfilment === "delivery" && !TOWNS.includes(args.deliveryTown)) {
         throw new Error("Choose one of the delivery towns.");
       }
       const basketRows = await db
@@ -9579,13 +9881,25 @@
       }
       const cuttingPence = args.cuttingBoxes * CUTTING_PENCE;
       const goodsPence = itemsPence + cuttingPence;
-      const deliveryPence = goodsPence > FREE_DELIVERY_OVER_PENCE ? 0 : null;
-      const totalPence = goodsPence + (deliveryPence ?? 0);
+      // Simple Flow: delivery charge settled at placement, exactly as
+      // for guests — town charge from the Shop settings (default £10),
+      // free over £100, £0 for collection; included in the total before
+      // the customer pays.
+      const shopSettingsRow = await ensureShopSettings(ctx);
+      const deliveryPence = simpleDeliveryPence({
+        fulfilment: args.fulfilment,
+        deliveryTown: args.deliveryTown,
+        goodsPence,
+        charges: deliveryChargesMap(shopSettingsRow),
+      });
+      const totalPence = goodsPence + deliveryPence;
       const reference = await nextOrderReference(ctx);
       const [order] = await db
         .insert(schema.orders)
         .values({
           userId: user.id,
+          deliveryAddress: args.deliveryAddress,
+          fulfilment: args.fulfilment,
           reference,
           status: "new",
           source: "online",
@@ -9728,6 +10042,7 @@
           placedInvoice !== null &&
           isPayNowOrder({ paymentTiming: args.paymentTiming, paymentChoice: args.paymentChoice }),
         invoiceNumber: placedInvoice?.number ?? null,
+        invoiceId: placedInvoice?.id ?? null,
         paymentLink: placedInvoice?.paymentLink ?? null,
       };
     },
@@ -9825,6 +10140,9 @@
           paymentStatus: z.string(),
           totalPence: z.number(),
           deliveryTown: z.string(),
+          // Simple Flow: the order's latest receipt number ("" until a
+          // receipt exists) — staff can search by it too.
+          receiptNumber: z.string(),
         }),
       ),
       products: z.array(
@@ -9843,6 +10161,18 @@
       const staff = await requireStaff(ctx, args.token);
       const needle = args.query.trim().toLowerCase();
       const digits = needle.replace(/\D/g, "");
+      // Simple Flow: orders are also findable by RECEIPT number — load
+      // the receipt numbers once and match orders against them.
+      const receiptRows = await db
+        .select({ orderId: schema.receipts.orderId, number: schema.receipts.number })
+        .from(schema.receipts)
+        .orderBy(desc(schema.receipts.id));
+      const receiptByOrder = new Map<number, string>();
+      for (const receipt of receiptRows) {
+        if (!receiptByOrder.has(receipt.orderId)) {
+          receiptByOrder.set(receipt.orderId, receipt.number);
+        }
+      }
 
       // Customers — by name, email or phone (digits compared without spaces).
       const userRows = await db
@@ -9875,6 +10205,8 @@
       const orders = orderRows
         .filter((o) => {
           if (o.reference.toLowerCase().includes(needle)) return true;
+          const receiptNumber = receiptByOrder.get(o.id);
+          if (receiptNumber && receiptNumber.toLowerCase().includes(needle)) return true;
           if (o.userId === null) {
             if (o.guestName.toLowerCase().includes(needle)) return true;
             if (o.guestPhone.toLowerCase().includes(needle)) return true;
@@ -9901,6 +10233,7 @@
               paymentStatus: o.paymentStatus,
               totalPence: o.totalPence,
               deliveryTown: o.deliveryTown,
+              receiptNumber: receiptByOrder.get(o.id) ?? "",
             };
           }
           const cust = userById.get(o.userId);
@@ -9913,6 +10246,7 @@
             paymentStatus: o.paymentStatus,
             totalPence: o.totalPence,
             deliveryTown: o.deliveryTown,
+            receiptNumber: receiptByOrder.get(o.id) ?? "",
           };
         });
 
@@ -10757,7 +11091,7 @@
 
   chooseGuestPayOnDelivery: defineAction({
     description:
-      "Stage 7 (guest, no account): a guest chooses pay on delivery — cash or card at the door — for their guest order's approved invoice, identified by the secure payment link on the invoice itself, which is the guest's credential. This is the separate non-Stripe option, the guest twin of the signed-in customer's choice: no payment is taken now, the order stays unpaid, and it is marked Paid only when staff record the delivery payment. Choosing it cancels any open card checkout for the invoice; repeating the choice returns the existing record (updating cash/card if it changed). Only a guest invoice (no account) can be paid this way — an account customer's invoice is refused, so the link can never be used on someone else's account.",
+      "Stage 7 (guest, no account): a guest chooses pay on delivery — cash or card at the door — for their guest order's approved invoice, identified by the secure payment link on the invoice itself, which is the guest's credential. This is the separate non-Stripe option, the guest twin of the signed-in customer's choice: no payment is taken now, the order stays unpaid, and it is marked Paid only when staff record the delivery payment. Choosing it cancels any open card checkout for the invoice; repeating the choice returns the existing record (updating cash/card if it changed). Only a guest-placed order's invoice can be paid this way (including one since linked to the guest's own auto-created account) — an invoice for an order placed while signed in is refused, so the link can never be used on someone else's account.",
     request: z.object({
       paymentLink: z.string().trim().min(10).max(400),
       choice: z.enum(["cash", "card"]),
@@ -10773,14 +11107,19 @@
       if (!invoice) {
         throw new Error("That payment link was not recognised. Check the link on your invoice message and try again, or message Decena on WhatsApp and we will send it again.");
       }
-      if (invoice.userId !== null) {
-        throw new Error("That invoice belongs to a customer with an account — they pay from their own account, where only they can reach it.");
-      }
       const [order] = await db
         .select()
         .from(schema.orders)
         .where(eq(schema.orders.id, invoice.orderId))
         .limit(1);
+      // Auto-account (2026-12-30): the test is whether the ORDER was
+      // placed by a guest, not whether the invoice has since been
+      // linked to the guest's own auto-created account — the link is
+      // the guest's credential either way. An invoice for an order
+      // placed while signed in is still refused here.
+      if (!order || !isGuestPlacedOrder(order)) {
+        throw new Error("That invoice belongs to a customer with an account — they pay from their own account, where only they can reach it.");
+      }
       const payment = await choosePayOnDeliveryInternal(ctx, {
         invoice,
         choice: args.choice,
@@ -10795,7 +11134,7 @@
 
   getGuestPaymentInfo: defineAction({
     description:
-      "Stage 7 (guest, no account): looks up a guest invoice by its secure payment link — the link is the guest's credential — so the guest payment panel can show which invoice the link belongs to and open the payment with the way the guest chose to pay at the basket checkout already selected. Returns found=false for an unrecognised link instead of throwing, and never returns anything about an account customer's invoice (an account invoice's link is refused here — account customers pay from their own account). Read-only; nothing is written or audit-logged.",
+      "Stage 7 (guest, no account): looks up a guest invoice by its secure payment link — the link is the guest's credential — so the guest payment panel can show which invoice the link belongs to and open the payment with the way the guest chose to pay at the basket checkout already selected. Returns found=false for an unrecognised link instead of throwing, and never returns anything about an invoice for an order placed while signed in (its link is refused here — account customers pay from their own account); a guest-placed order stays reachable by its link even after it is linked to the guest's own auto-created account. Read-only; nothing is written or audit-logged.",
     request: z.object({
       paymentLink: z.string().trim().min(10).max(400),
     }),
@@ -10824,13 +11163,16 @@
         .from(schema.invoices)
         .where(eq(schema.invoices.paymentLink, args.paymentLink))
         .limit(1);
-      if (!invoice || invoice.userId !== null) return empty;
+      if (!invoice) return empty;
       const [order] = await db
         .select()
         .from(schema.orders)
         .where(eq(schema.orders.id, invoice.orderId))
         .limit(1);
-      if (!order) return empty;
+      // Auto-account (2026-12-30): guest-placed orders stay reachable
+      // by their link even after linking to the guest's own account;
+      // orders placed while signed in are still refused here.
+      if (!order || !isGuestPlacedOrder(order)) return empty;
       return {
         found: true,
         invoiceNumber: invoice.number,
@@ -10842,6 +11184,210 @@
       };
     },
   }),
+
+  getShopSettings: defineAction({
+    description:
+      "Simple Flow (2026-12-30), public: the shop's simple-checkout settings a customer needs before paying — the delivery charge for each town (default £10, set by Madam in the Shop settings), the free-delivery threshold, Madam's delivery day/time wording, and the collection address shown on Collection receipts. No private data: exactly what the checkout and receipt pages display.",
+    request: z.object({}),
+    response: z.object({ settings: shopSettingsSchema }),
+    async handler(ctx) {
+      const row = await ensureShopSettings(ctx);
+      return { settings: toShopSettings(row) };
+    },
+  }),
+
+  staffGetShopSettings: defineAction({
+    description:
+      "Staff only (Simple Flow, 2026-12-30): returns the Shop settings — the per-town delivery charges (default £10 each), the collection address printed on Collection receipts, and Madam's delivery day/time wording for receipts.",
+    request: z.object({ token: z.string().min(1) }),
+    response: z.object({ settings: shopSettingsSchema }),
+    async handler(ctx, args) {
+      await requireStaff(ctx, args.token);
+      const row = await ensureShopSettings(ctx);
+      return { settings: toShopSettings(row) };
+    },
+  }),
+
+  staffUpdateShopSettings: defineAction({
+    description:
+      "Staff only (Simple Flow, 2026-12-30): saves the Shop settings — a delivery charge in pence for every delivery town (0 is allowed; free delivery over £100 still applies on top), the collection address printed on Collection receipts (Madam's real collection address — until she sets it, receipts carry the clearly-marked not-set placeholder), and the delivery day/time wording shown on receipts. Audit-logged.",
+    request: z.object({
+      token: z.string().min(1),
+      collectionAddress: z.string().trim().max(400),
+      deliveryInfo: z.string().trim().max(400),
+      deliveryCharges: z
+        .array(
+          z.object({
+            town: z.string().min(1).max(60),
+            chargePence: z.number().int().min(0).max(100000),
+          }),
+        )
+        .min(1)
+        .max(20),
+    }),
+    response: z.object({ settings: shopSettingsSchema }),
+    async handler(ctx, args) {
+      const db = ctx.db<typeof schema>();
+      const staff = await requireStaff(ctx, args.token);
+      const map: Record<string, number> = {};
+      for (const entry of args.deliveryCharges) {
+        if (!TOWNS.includes(entry.town)) {
+          throw new Error(`"${entry.town}" is not one of the delivery towns.`);
+        }
+        map[entry.town] = entry.chargePence;
+      }
+      const current = await ensureShopSettings(ctx);
+      const [updated] = await db
+        .update(schema.shopSettings)
+        .set({
+          collectionAddress: args.collectionAddress,
+          deliveryInfo: args.deliveryInfo,
+          deliveryCharges: JSON.stringify(map),
+          updatedAt: new Date(),
+        })
+        .where(eq(schema.shopSettings.id, current.id))
+        .returning();
+      if (!updated) throw new Error("The Shop settings could not be saved. Please try again.");
+      await audit(
+        ctx,
+        staff.id,
+        staff.email,
+        "shop_settings_updated",
+        `Shop settings (Simple Flow) saved. Collection address: ${args.collectionAddress === "" ? "not set" : args.collectionAddress}. Delivery info: ${args.deliveryInfo === "" ? "not set" : args.deliveryInfo}. Delivery charges: ${TOWNS.map((town) => `${town} ${gbpText(map[town] ?? DEFAULT_DELIVERY_CHARGE_PENCE)}`).join(", ")} (free over £100).`,
+      );
+      ctx.invalidateQueries();
+      return { settings: toShopSettings(updated) };
+    },
+  }),
+
+  findMyReceipt: defineAction({
+    description:
+      "Simple Flow (2026-12-30), public with proof: a customer finds their receipt with their ORDER NUMBER plus the PHONE NUMBER they ordered with — both must match the order, so the receipt can never be pulled up by order number alone. Returns the receipt view: the itemised lines, the totals (delivery included), whether it is Paid or still to pay, the receipt number once a payment has been made, Madam's delivery day/time wording (or her set delivery slot) for a delivery order, and the collection address for a collection order. For an unpaid guest order it also returns the invoice payment link and id so the customer can pay from here — the link is only released against the matching phone number. Nothing is written; no email or text is sent (the shop's email is not connected — the receipt is shown here, on screen).",
+    request: z.object({
+      reference: z.string().trim().min(3).max(40),
+      phone: z.string().trim().min(7).max(30),
+    }),
+    response: z.object({
+      found: z.boolean(),
+      receipt: z
+        .object({
+          reference: z.string(),
+          receiptNumber: z.string().nullable(),
+          invoiceNumber: z.string().nullable(),
+          invoiceId: z.number().nullable(),
+          paymentLink: z.string().nullable(),
+          isGuest: z.boolean(),
+          customerName: z.string(),
+          fulfilment: z.string(),
+          deliveryTown: z.string(),
+          deliverySlot: z.string(),
+          deliveryInfo: z.string(),
+          collectionAddress: z.string(),
+          status: z.string(),
+          paymentStatus: z.string(),
+          items: z.array(orderItemSchema),
+          itemsPence: z.number(),
+          cuttingBoxes: z.number(),
+          cuttingPence: z.number(),
+          deliveryPence: z.number().nullable(),
+          totalPence: z.number(),
+          createdAt: z.string(),
+        })
+        .nullable(),
+    }),
+    async handler(ctx, args) {
+      const db = ctx.db<typeof schema>();
+      const [order] = await db
+        .select()
+        .from(schema.orders)
+        .where(eq(schema.orders.reference, args.reference.trim().toUpperCase()))
+        .limit(1);
+      if (!order) return { found: false, receipt: null };
+      let orderPhone = order.guestPhone;
+      let customerName = order.guestName || "Guest customer";
+      if (order.userId !== null) {
+        const [customer] = await db
+          .select()
+          .from(schema.users)
+          .where(eq(schema.users.id, order.userId))
+          .limit(1);
+        orderPhone = customer?.phone ?? "";
+        customerName = customer?.fullName ?? "Customer";
+      }
+      if (
+        normalisePhoneDigits(orderPhone) === "" ||
+        normalisePhoneDigits(orderPhone) !== normalisePhoneDigits(args.phone)
+      ) {
+        return { found: false, receipt: null };
+      }
+      const itemRows = await db
+        .select()
+        .from(schema.orderItems)
+        .where(eq(schema.orderItems.orderId, order.id))
+        .orderBy(asc(schema.orderItems.id));
+      const [latestReceipt] = await db
+        .select()
+        .from(schema.receipts)
+        .where(eq(schema.receipts.orderId, order.id))
+        .orderBy(desc(schema.receipts.id))
+        .limit(1);
+      const invoiceRows = await db
+        .select()
+        .from(schema.invoices)
+        .where(eq(schema.invoices.orderId, order.id))
+        .orderBy(desc(schema.invoices.version));
+      const currentInvoice =
+        invoiceRows.find((row) => row.status === "approved" || row.status === "sent") ??
+        invoiceRows[0] ??
+        null;
+      const settings = await ensureShopSettings(ctx);
+      return {
+        found: true,
+        receipt: {
+          reference: order.reference,
+          receiptNumber: latestReceipt?.number || null,
+          invoiceNumber: currentInvoice?.number ?? null,
+          invoiceId: currentInvoice?.id ?? null,
+          // The payment link is the guest's own credential and is only
+          // released here against their matching phone number, and only
+          // while the order is unpaid. Auto-account (2026-12-30): a
+          // guest-placed order keeps its link here even after it is
+          // linked to the guest's own auto-created account — it is
+          // still the same guest reaching their own order with the
+          // phone they ordered with. Orders placed while signed in
+          // never release their link here.
+          paymentLink:
+            (order.userId === null || isGuestPlacedOrder(order)) &&
+            order.paymentStatus !== "paid"
+              ? (currentInvoice?.paymentLink ?? null)
+              : null,
+          isGuest: order.userId === null || isGuestPlacedOrder(order),
+          customerName,
+          fulfilment: order.fulfilment,
+          deliveryTown: order.deliveryTown,
+          deliverySlot: order.deliverySlot,
+          deliveryInfo: settings.deliveryInfo,
+          collectionAddress: settings.collectionAddress,
+          status: order.status,
+          paymentStatus: order.paymentStatus,
+          items: itemRows.map((item) => ({
+            id: item.id,
+            productId: item.productId,
+            name: item.name,
+            quantity: item.quantity,
+            unitPricePence: item.unitPricePence,
+            lineTotalPence: item.lineTotalPence,
+          })),
+          itemsPence: order.itemsPence,
+          cuttingBoxes: order.cuttingBoxes,
+          cuttingPence: order.cuttingPence,
+          deliveryPence: order.deliveryPence,
+          totalPence: order.totalPence,
+          createdAt: order.createdAt.toISOString(),
+        },
+      };
+    },
+  }),
 
   staffRecordDeliveryPayment: defineAction({
     description:
diff -ruN a/server/src/schema.ts b/server/src/schema.ts
--- a/server/src/schema.ts	2026-12-30 18:50:47.061009950 +0000
+++ b/server/src/schema.ts	2026-12-30 18:50:47.064398617 +0000
@@ -259,6 +259,18 @@
   userId: integer("user_id"),
   guestName: text("guest_name").notNull().default(""),
   guestPhone: text("guest_phone").notNull().default(""),
+  // Simple Flow (2026-12-30): the address the customer gave at checkout.
+  // guestAddress is a guest's full address; deliveryAddress is a signed-in
+  // customer's address for THIS order (their account address is the
+  // fallback when it is empty). fulfilment is "delivery" or "collection":
+  // a collection order has no delivery charge, is flagged Collection for
+  // staff, and its receipt shows the shop's collection address instead of
+  // a delivery time. Older orders default to "delivery".
+  guestAddress: text("guest_address").notNull().default(""),
+  deliveryAddress: text("delivery_address").notNull().default(""),
+  fulfilment: text("fulfilment", { enum: ["delivery", "collection"] })
+    .notNull()
+    .default("delivery"),
   reference: text("reference").notNull(),
   status: text("status", {
     enum: ["new", "confirmed", "packing", "out_for_delivery", "delivered", "cancelled"],
@@ -802,6 +814,32 @@
   updatedAt: integer("updated_at", { mode: "timestamp_ms" })
     .notNull()
     .$defaultFn(() => new Date()),
+});
+
+// Simple Flow shop settings (2026-12-30): a single row holding the three
+// things Madam sets for the simple checkout —
+//   collectionAddress: the address printed on a Collection order's
+//     receipt, where the customer comes to collect. The default is a
+//     clearly-marked placeholder for Madam to replace; it is NOT a real
+//     address and must never be presented as one.
+//   deliveryInfo: Madam's delivery day/time wording for receipts (for
+//     example "Deliveries go out Friday and Saturday of the delivery
+//     weekend"). Empty until Madam sets it.
+//   deliveryCharges: JSON map of delivery town -> charge in pence.
+//     Towns with no entry use the default £10 (1000). Free delivery on
+//     orders over £100 is a separate standing rule, not stored here.
+export const shopSettings = sqliteTable("shop_settings", {
+  id: integer("id").primaryKey({ autoIncrement: true }),
+  collectionAddress: text("collection_address")
+    .notNull()
+    .default(
+      "COLLECTION ADDRESS NOT SET YET — Madam: set the collection address in Staff → Shop settings (Simple Flow).",
+    ),
+  deliveryInfo: text("delivery_info").notNull().default(""),
+  deliveryCharges: text("delivery_charges").notNull().default("{}"),
+  updatedAt: integer("updated_at", { mode: "timestamp_ms" })
+    .notNull()
+    .$defaultFn(() => new Date()),
 });
 
 export const emailAddresses = sqliteTable("email_addresses", {
PATCHEOF
echo "== PATCH (dry run) =="
patch -p1 --fuzz=0 --batch --dry-run < /tmp/simple.patch || { echo "SIMPLE-STOP: patch dry run failed — server files differ from the expected baseline; backups kept, nothing changed"; exit 1; }
echo "== PATCH (apply) =="
patch -p1 --fuzz=0 --batch < /tmp/simple.patch || { echo "SIMPLE-STOP: patch failed mid-apply — restore from the .bak-simple backups"; exit 1; }
grep -c "findMyReceipt" server/src/actions.ts
grep -c "account_created_at_checkout" server/src/actions.ts
grep -c "shopSettings" server/src/schema.ts

echo "== MIGRATION 0042 =="
cat > drizzle/0042_simple_flow.sql <<'SQLEOF'
ALTER TABLE `orders` ADD COLUMN `guest_address` text DEFAULT '' NOT NULL;
--> statement-breakpoint
ALTER TABLE `orders` ADD COLUMN `delivery_address` text DEFAULT '' NOT NULL;
--> statement-breakpoint
ALTER TABLE `orders` ADD COLUMN `fulfilment` text DEFAULT 'delivery' NOT NULL;
--> statement-breakpoint
CREATE TABLE `shop_settings` (
	`id` integer PRIMARY KEY AUTOINCREMENT NOT NULL,
	`collection_address` text DEFAULT 'COLLECTION ADDRESS NOT SET YET — Madam: set the collection address in Staff → Shop settings (Simple Flow).' NOT NULL,
	`delivery_info` text DEFAULT '' NOT NULL,
	`delivery_charges` text DEFAULT '{}' NOT NULL,
	`updated_at` integer NOT NULL
);
SQLEOF
python3 - <<'MIGPYEOF'
import json, time
p = "drizzle/meta/_journal.json"
j = json.load(open(p))
last = j["entries"][-1]
assert last["tag"].startswith("0041"), "journal last entry is not 0041: %s" % last["tag"]
assert not any(e["tag"] == "0042_simple_flow" for e in j["entries"])
j["entries"].append({"idx": 41, "version": "6", "when": int(time.time() * 1000), "tag": "0042_simple_flow", "breakpoints": True})
json.dump(j, open(p, "w"), indent=2)
print("journal updated: 0042 added")
MIGPYEOF
if [ $? -ne 0 ]; then echo "SIMPLE-STOP: journal update failed"; exit 1; fi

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
echo "SIMPLE-DONE"
