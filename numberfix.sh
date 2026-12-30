#!/bin/bash
# numberfix.sh — Decena shop NUMBERED ADMIN & STAFF PAGES (owner's
# direction, 2026-12-30 late evening, after the decenafood.co.uk
# domain switch went live: scrolling the Admin page looking for where
# staff are registered was too hard — he wants every part of the
# Admin page and the Staff page numbered ON THE PAGES THEMSELVES, in
# page order, like the numbered list made for the radio station, so
# Madam can say "go to number 10" and everybody knows where to go).
#
# WHAT CHANGES — text only, in client/src/App.tsx. Every section
# heading on the ADMIN page and the STAFF page, and the quick-link
# button labels at the top of both pages, gain a "Number N — "
# prefix, numbered in the order the sections stand on the page:
#
#   ADMIN:  1 the page title (Admin — management, reports & staff
#           records), 2 Prices, 3 Payments (Stripe), 4 Site settings
#           (WhatsApp Community link), 5 Sales reports, 6 Tax Year,
#           7 Traffic, 8 Reports & complaints, 9 All documents,
#           10 Accounts (search, roles, staff records & delete —
#           where Madam taps "Make staff"), 11 Move to our own
#           server — export.
#   STAFF:  1 Find it fast (staff quick search), 2 Dashboard (orders,
#           packing & deliveries — the "Create order for a customer"
#           and "Orders dashboard" quick links point here too),
#           3 Order changes & deliveries (Stage 10), 4 Invoices,
#           5 Products & stock, 6 Customer reviews, 7 WhatsApp
#           (inbox, connection settings), 8 Email (settings, inbox,
#           log), 9 Shop settings (delivery charges & collection),
#           10 Accounts and roles, 11 Audit log.
#
# WHAT DOES NOT CHANGE: the customer shop front, the basket, the
# checkout and every customer page carry NO numbers and are not
# touched at all (the owner's words: "Don't give a shop anything as a
# number"). No behaviour, no data, no prices, no settings change —
# headings and button labels only. The descriptive help/about text
# inside the shop that talks about the pages is NOT numbered either;
# the patch targets only the rendered section headings (each anchored
# on its unique heading id) and the two quick-link label arrays. For
# "Reports & complaints" only the static words are prefixed — the
# live "(N new)" count that follows them is untouched.
#
# Applies a unified patch (generated from the exact pre-change
# baseline: the local shop copy = server files after emailfix) with
# patch --fuzz=0 after a dry run; backs up the file it touches first
# (including the database, if present); rebuilds/restarts;
# self-tests. Stops safe (NUMBERFIX-STOP) if anything does not match.
# Prints no secrets. Ends NUMBERFIX-DONE.
set -u
cd /root/decena-shop/shop-app || { echo "NUMBERFIX-STOP: no shop dir"; exit 1; }

echo "== PRE-CHECKS =="
command -v patch >/dev/null || { echo "NUMBERFIX-STOP: patch command not found"; exit 1; }
grep -q "Admin — management, reports &amp; staff records (Stage 8)" client/src/App.tsx || { echo "NUMBERFIX-STOP: Admin page title missing in client App.tsx — baseline mismatch, nothing changed"; exit 1; }
grep -q "Find it fast — staff quick search" client/src/App.tsx || { echo "NUMBERFIX-STOP: staff quick search heading missing in client App.tsx — baseline mismatch, nothing changed"; exit 1; }
if grep -q "Number 1 — Admin — management" client/src/App.tsx || grep -q "Number 1 — Find it fast" client/src/App.tsx; then echo "NUMBERFIX-STOP: numbered headings already present — not applying twice"; exit 1; fi

echo "== BACKUPS =="
cp client/src/App.tsx client/src/App.tsx.bak-numberfix && echo "backed up client/src/App.tsx"
[ -f data/shop.db ] && cp data/shop.db data/shop.db.bak-numberfix && echo "backed up data/shop.db"

cat > /tmp/numberfix.patch <<'PATCHEOF'
--- a/client/src/App.tsx	2026-12-30 23:57:44.320872034 +0000
+++ b/client/src/App.tsx	2026-12-30 23:57:44.322261870 +0000
@@ -7213,7 +7213,7 @@
     <section id="staff-products" aria-labelledby="staff-products-heading" className="mt-8 scroll-mt-36">
       <div className="flex flex-wrap items-center justify-between gap-3">
         <h2 id="staff-products-heading" className="font-display text-xl font-bold">
-          Products &amp; stock (Stage 3)
+          Number 5 — Products &amp; stock (Stage 3)
         </h2>
         <button type="button" className={primaryBtn} onClick={() => startAdd()}>
           Add a product
@@ -7915,7 +7915,7 @@
   return (
     <section id="staff-whatsapp" aria-labelledby="staff-whatsapp-heading" className="mt-8 scroll-mt-36">
       <h2 id="staff-whatsapp-heading" className="font-display text-xl font-bold">
-        WhatsApp — private inbox &amp; notifications (Stage 4)
+        Number 7 — WhatsApp — private inbox &amp; notifications (Stage 4)
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         One shared staff inbox for private one-to-one customer conversations — customers are
@@ -8394,18 +8394,18 @@
 }
 
 const STAFF_QUICK_LINKS: { label: string; target: string; primary?: boolean }[] = [
-  { label: "Create order for a customer", target: "staff-create-order", primary: true },
-  { label: "Orders dashboard", target: "staff-dashboard" },
-  { label: "Order changes & deliveries (Stage 10)", target: "staff-stage10" },
-  { label: "Products & stock", target: "staff-products" },
-  { label: "Customer reviews", target: "staff-reviews" },
-  { label: "WhatsApp inbox", target: "staff-whatsapp-inbox" },
-  { label: "Connection settings", target: "staff-whatsapp-settings" },
-  { label: "Email settings", target: "staff-email-settings" },
-  { label: "Email inbox", target: "staff-email-inbox" },
-  { label: "Email log", target: "staff-email-log" },
-  { label: "Accounts", target: "staff-accounts" },
-  { label: "Audit log", target: "staff-audit" },
+  { label: "Number 2 — Create order for a customer", target: "staff-create-order", primary: true },
+  { label: "Number 2 — Orders dashboard", target: "staff-dashboard" },
+  { label: "Number 3 — Order changes & deliveries (Stage 10)", target: "staff-stage10" },
+  { label: "Number 5 — Products & stock", target: "staff-products" },
+  { label: "Number 6 — Customer reviews", target: "staff-reviews" },
+  { label: "Number 7 — WhatsApp inbox", target: "staff-whatsapp-inbox" },
+  { label: "Number 7 — Connection settings", target: "staff-whatsapp-settings" },
+  { label: "Number 8 — Email settings", target: "staff-email-settings" },
+  { label: "Number 8 — Email inbox", target: "staff-email-inbox" },
+  { label: "Number 8 — Email log", target: "staff-email-log" },
+  { label: "Number 10 — Accounts", target: "staff-accounts" },
+  { label: "Number 11 — Audit log", target: "staff-audit" },
 ];
 
 function StaffQuickSearch({
@@ -8434,7 +8434,7 @@
       className="mt-6 scroll-mt-36 rounded-[var(--radius)] border-2 border-[var(--accent)] bg-[var(--surface)] p-4 sm:p-5"
     >
       <h2 id="staff-quick-search-heading" className="font-display text-xl font-bold">
-        Find it fast — staff quick search
+        Number 1 — Find it fast — staff quick search
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Type a customer name, email or phone number, an order reference like DF-1001, a
@@ -10118,7 +10118,7 @@
   return (
     <section id="staff-dashboard" aria-labelledby="staff-dashboard-heading" className="mt-8 scroll-mt-36">
       <h2 id="staff-dashboard-heading" className="font-display text-xl font-bold">
-        Dashboard — orders, packing &amp; deliveries
+        Number 2 — Dashboard — orders, packing &amp; deliveries
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Everything in one place: new and changed orders, what is unpaid and paid, what needs
@@ -10299,7 +10299,7 @@
   return (
     <section id="staff-invoices" aria-labelledby="staff-invoices-heading" className="mt-8 scroll-mt-36">
       <h2 id="staff-invoices-heading" className="font-display text-xl font-bold">
-        Invoices — automatic billing (Stage 6)
+        Number 4 — Invoices — automatic billing (Stage 6)
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Every invoice version for every order, newest first. Drafts wait for approval; approved
@@ -10491,7 +10491,7 @@
   return (
     <section id="admin-payments" aria-labelledby="admin-payments-heading" className="mt-8 scroll-mt-36">
       <h2 id="admin-payments-heading" className="font-display text-xl font-bold">
-        Payments — Stripe settings &amp; payments (Stage 7)
+        Number 3 — Payments — Stripe settings &amp; payments (Stage 7)
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Payment settings live here on the Admin page, for the owners only — the payment keys
@@ -11125,7 +11125,7 @@
   return (
     <section id="staff-email" aria-labelledby="staff-email-heading" className="mt-8 scroll-mt-36">
       <h2 id="staff-email-heading" className="font-display text-xl font-bold">
-        Email — settings, inbox &amp; notifications (Stage 9)
+        Number 8 — Email — settings, inbox &amp; notifications (Stage 9)
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         The business email addresses, the Contact Us inbox, and every email the shop sends —
@@ -11562,7 +11562,7 @@
   return (
     <section id="staff-reviews" aria-labelledby="staff-reviews-heading" className="mt-8 scroll-mt-36">
       <h2 id="staff-reviews-heading" className="font-display text-xl font-bold">
-        Customer reviews — approve or remove
+        Number 6 — Customer reviews — approve or remove
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Customers leave star ratings and reviews on products and combos, and reviews of the
@@ -12187,7 +12187,7 @@
   return (
     <section id="staff-stage10" aria-labelledby="staff-stage10-heading" className="mt-8 scroll-mt-36">
       <h2 id="staff-stage10-heading" className="font-display text-xl font-bold">
-        Order changes &amp; deliveries (Stage 10)
+        Number 3 — Order changes &amp; deliveries (Stage 10)
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Customers and guests can change an order any time BEFORE they pay — the change goes
@@ -12467,7 +12467,7 @@
       className="mt-8 scroll-mt-36 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-4 sm:p-5"
     >
       <h2 id="staff-shop-settings-heading" className="font-display text-xl font-bold">
-        Shop settings — delivery charges &amp; collection (Simple Flow)
+        Number 9 — Shop settings — delivery charges &amp; collection (Simple Flow)
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         These are Madam&apos;s own settings for the simple checkout. The delivery charge for
@@ -12817,7 +12817,7 @@
 
       <section id="staff-accounts" aria-labelledby="accounts-heading" className="mt-8 scroll-mt-36">
         <h2 id="accounts-heading" className="font-display text-xl font-bold">
-          Accounts and roles
+          Number 10 — Accounts and roles
         </h2>
         <p className="mt-1 text-sm text-[var(--dim)]">
           The word beside each account — Customer, Staff or Admin — just shows their role; it is
@@ -12960,7 +12960,7 @@
 
       <section id="staff-audit" aria-labelledby="audit-heading" className="mt-8 scroll-mt-36">
         <h2 id="audit-heading" className="font-display text-xl font-bold">
-          Audit log
+          Number 11 — Audit log
         </h2>
         <p className="mt-1 text-sm text-[var(--dim)]">Newest first. This log is append-only.</p>
         {audit.isPending && <p className="mt-3 text-[var(--dim)]">Loading the audit log…</p>}
@@ -13810,7 +13810,7 @@
   return (
     <section id="admin-reports" aria-labelledby="admin-reports-heading" className="mt-8 scroll-mt-36">
       <h2 id="admin-reports-heading" className="font-display text-xl font-bold">
-        Sales reports — Admin only
+        Number 5 — Sales reports — Admin only
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Daily, weekly, monthly and annual sales, outstanding payments, refunds, best sellers,
@@ -14706,7 +14706,7 @@
   return (
     <section id="admin-tax" aria-labelledby="admin-tax-heading" className="mt-10 scroll-mt-36">
       <h2 id="admin-tax-heading" className="font-display text-xl font-bold">
-        Tax Year — automatic, Ready for HMRC (Admin only)
+        Number 6 — Tax Year — automatic, Ready for HMRC (Admin only)
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         The UK tax year runs 6 April to 5 April. The shop works these figures out by itself from
@@ -15118,7 +15118,7 @@
   return (
     <section id="admin-documents" aria-labelledby="admin-documents-heading" className="mt-10 scroll-mt-36">
       <h2 id="admin-documents-heading" className="font-display text-xl font-bold">
-        All documents — invoices &amp; receipts (Admin only)
+        Number 9 — All documents — invoices &amp; receipts (Admin only)
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Every invoice and receipt in the shop, across every customer and guest order — the
@@ -15234,7 +15234,7 @@
   return (
     <section id="admin-accounts" aria-labelledby="admin-accounts-heading" className="mt-10 scroll-mt-36">
       <h2 id="admin-accounts-heading" className="font-display text-xl font-bold">
-        Accounts — search, roles, staff records &amp; delete (Admin only)
+        Number 10 — Accounts — search, roles, staff records &amp; delete (Admin only)
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Search for a staff member (or any account) by name, email or phone number, or use the
@@ -15523,7 +15523,7 @@
   return (
     <section id="admin-traffic" aria-labelledby="admin-traffic-heading" className="mt-8 scroll-mt-36">
       <h2 id="admin-traffic-heading" className="font-display text-xl font-bold">
-        Traffic — how many people use the website (Admin only)
+        Number 7 — Traffic — how many people use the website (Admin only)
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Visits to the customer-facing shop pages, counted in the shop&apos;s own database —
@@ -15787,7 +15787,7 @@
       className="mt-8 rounded-[var(--radius)] border border-[var(--border)] bg-[var(--surface)] p-5"
     >
       <h2 id="admin-reports-complaints-heading" className="font-display text-2xl font-bold">
-        Reports &amp; complaints — management only{newCount > 0 ? ` (${newCount} new)` : ""}
+        Number 8 — Reports &amp; complaints — management only{newCount > 0 ? ` (${newCount} new)` : ""}
       </h2>
       <p className="mt-1 text-sm text-[var(--dim)]">
         Every report and complaint a customer sends from the Contact Us page comes here, to
@@ -16347,7 +16347,7 @@
   return (
     <section id="admin-catalogue" aria-labelledby="admin-catalogue-heading" className="mt-8 scroll-mt-36">
       <h2 id="admin-catalogue-heading" className="font-display text-xl font-bold">
-        Prices — change any price here
+        Number 2 — Prices — change any price here
       </h2>
       <p className="mt-1 text-[var(--dim)]">
         This is the owners’ Prices place — every product in the shop is listed below with its
@@ -16777,7 +16777,7 @@
   return (
     <section id="admin-site-settings" aria-labelledby="admin-site-settings-heading" className="mt-8 scroll-mt-36">
       <h2 id="admin-site-settings-heading" className="font-display text-xl font-bold">
-        Site settings — WhatsApp Community link
+        Number 4 — Site settings — WhatsApp Community link
       </h2>
       <p className="mt-1 text-[var(--dim)]">
         Paste your WhatsApp Community invite link here, and the shop front’s “Join our WhatsApp
@@ -17152,7 +17152,7 @@
   return (
     <section id="admin-server-move" aria-labelledby="admin-server-move-heading" className="mt-10 scroll-mt-36">
       <h2 id="admin-server-move-heading" className="font-display text-xl font-bold">
-        Move to our own server — export
+        Number 11 — Move to our own server — export
       </h2>
       <p className="mt-1 text-[var(--dim)]">
         The owners are moving this shop to their own server. This area prepares the move
@@ -17319,7 +17319,7 @@
   return (
     <div>
       <div>
-        <h1 className="font-display text-3xl font-extrabold">Admin — management, reports &amp; staff records (Stage 8)</h1>
+        <h1 className="font-display text-3xl font-extrabold">Number 1 — Admin — management, reports &amp; staff records (Stage 8)</h1>
         <p className="mt-1 text-[var(--dim)]">
           Signed in as Admin ({user.email}). This page is for Decena management only — the
           owners and CEO. Ordinary staff cannot open it: the server checks for an Admin account
@@ -17331,16 +17331,16 @@
       </div>
       <div className="mt-4 flex flex-wrap gap-2">
         {[
-          { label: "Prices — change any price", target: "admin-catalogue" },
-          { label: "Payment settings — Stripe", target: "admin-payments" },
-          { label: "WhatsApp Community link", target: "admin-site-settings" },
-          { label: "Sales reports", target: "admin-reports" },
-          { label: "Tax Year — Ready for HMRC", target: "admin-tax" },
-          { label: "Traffic", target: "admin-traffic" },
-          { label: "Reports & complaints", target: "admin-reports-complaints" },
-          { label: "All documents", target: "admin-documents" },
-          { label: "Accounts, search & staff records", target: "admin-accounts" },
-          { label: "Move to our own server — export", target: "admin-server-move" },
+          { label: "Number 2 — Prices — change any price", target: "admin-catalogue" },
+          { label: "Number 3 — Payment settings — Stripe", target: "admin-payments" },
+          { label: "Number 4 — WhatsApp Community link", target: "admin-site-settings" },
+          { label: "Number 5 — Sales reports", target: "admin-reports" },
+          { label: "Number 6 — Tax Year — Ready for HMRC", target: "admin-tax" },
+          { label: "Number 7 — Traffic", target: "admin-traffic" },
+          { label: "Number 8 — Reports & complaints", target: "admin-reports-complaints" },
+          { label: "Number 9 — All documents", target: "admin-documents" },
+          { label: "Number 10 — Accounts, search & staff records", target: "admin-accounts" },
+          { label: "Number 11 — Move to our own server — export", target: "admin-server-move" },
         ].map((link) => (
           <button
             key={link.target}
PATCHEOF
echo "== PATCH (dry run) =="
patch -p1 --fuzz=0 --batch --dry-run < /tmp/numberfix.patch || { echo "NUMBERFIX-STOP: patch dry run failed — server files differ from the expected baseline; backups kept, nothing changed"; exit 1; }
echo "== PATCH (apply) =="
patch -p1 --fuzz=0 --batch < /tmp/numberfix.patch || { echo "NUMBERFIX-STOP: patch failed mid-apply — restore from the .bak-numberfix backups"; exit 1; }
grep -c "Number 1 — Admin — management" client/src/App.tsx
grep -c "Number 10 — Accounts — search" client/src/App.tsx
grep -c "Number 1 — Find it fast" client/src/App.tsx
grep -c "Number 11 — Audit log" client/src/App.tsx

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
echo "NUMBERFIX-DONE"
