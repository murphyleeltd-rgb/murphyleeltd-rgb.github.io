#!/bin/bash
# listfix.sh — Decena shop front PRICE-LIST RESTYLE (owner-approved
# 2026-12-31: Madam approved the simple price-list style of the sample
# page she was shown, and Deejay confirmed changing the LIVE shop
# front to that style, keeping the basket and card payment working
# exactly as now). Runs AFTER numberfix, stagefix, stagefix2, eyefix,
# stagefix3 and stagefix4 (all deployed 2026-12-31). CLIENT FILE ONLY
# — no server change, no data change, no price change, no Staff or
# Admin change.
#
# WHAT CHANGES (client/src/App.tsx, ShopView + one new component):
#   - The customer shop-front product listing changes from picture
#     cards in a grid to the approved plain price list: products stay
#     grouped under the same department headings in the same order,
#     ONE LINE per product — bold product name, its size/pack note
#     (the product description, exactly as the card showed it), and
#     its price — with the sample's dotted leader between the text
#     and the price, Decena's dark burgundy branding and CSS variables
#     kept, phone-first.
#   - Offer products (a second printed designer price) get the
#     sample treatment: the second price struck through beside the
#     price that is charged, and — for the products flagged
#     priceToConfirm — the sample's "Price confirmed when you order"
#     note under the name.
#   - Department jump links (the sample's section chips) are added at
#     the foot of the "This week's prices" header, in the grouped
#     view; each department section gains the matching anchor id.
#   - Everything else is wired exactly as today: the same live
#     product data (nothing hard-coded), the same search and
#     department filtering, the same Add to basket button wording and
#     Stepper calling the same basket logic, the same sticky basket
#     bar, checkout, sign-in, and every other page and section.
#     ProductCard itself is NOT changed — it still renders the
#     Combos page.
#
# WHAT DOES NOT CHANGE: server/src/actions.ts and every other file,
# the database, any product, price, stock or setting, the stagefix4
# identifiers (storage keys and their carry-over migration,
# displayCode, the normalisers), Staff/Admin, the basket, checkout
# and account pages, and any customer-visible wording outside the
# product listing itself. The row drops the card's photo/video, the
# long offer explanation box and the allergen block from the front
# listing only; full allergen information still shows in the basket
# for every line before checkout.
#
# Applies a unified patch (generated from the exact post-stagefix4
# local source) with patch --fuzz=0 after a dry run; checks the 2
# baseline MD5s first; backs up App.tsx and the database;
# rebuilds/restarts; self-tests. Stops safe (LISTFIX-STOP) if
# anything does not match. Prints no secrets. Ends LISTFIX-DONE.
set -u
cd /root/decena-shop/shop-app || { echo "LISTFIX-STOP: no shop dir"; exit 1; }

echo "== PRE-CHECKS =="
command -v patch >/dev/null || { echo "LISTFIX-STOP: patch command not found"; exit 1; }
APP_MD5=$(md5sum client/src/App.tsx | awk '{print $1}')
ACT_MD5=$(md5sum server/src/actions.ts | awk '{print $1}')
echo "client App.tsx md5: $APP_MD5"
echo "server actions.ts md5: $ACT_MD5"
[ "$APP_MD5" = "a461f1054771b3c60ee6248e1831916c" ] || { echo "LISTFIX-STOP: client App.tsx baseline mismatch — nothing changed"; exit 1; }
[ "$ACT_MD5" = "bc6a8661092eb94fc1452b205b43aa21" ] || { echo "LISTFIX-STOP: server actions.ts baseline mismatch — nothing changed"; exit 1; }
if grep -q 'function ProductRow' client/src/App.tsx; then echo "LISTFIX-STOP: listfix already applied — not applying twice"; exit 1; fi

echo "== BACKUPS =="
cp client/src/App.tsx client/src/App.tsx.bak-listfix && echo "backed up client/src/App.tsx"
[ -f data/shop.db ] && cp data/shop.db data/shop.db.bak-listfix && echo "backed up data/shop.db"

cat > /tmp/listfix.patch <<'PATCHEOF'
--- a/client/src/App.tsx
+++ b/client/src/App.tsx
@@ -1557,6 +1557,25 @@
               : `${totalMatches} match${totalMatches === 1 ? "" : "es"} for “${search.trim()}” — shown below.`
             : `Showing ${visibleProducts.length} of ${products.filter((p) => !p.isCombo && DESIGNER_CATEGORY_SLUGS.includes(p.category)).length} products`}
         </p>
+        {category === "all" && needle === "" && (
+          <nav aria-label="Jump to a department" className="mt-3 flex flex-wrap gap-2">
+            {DESIGNER_CATEGORY_ORDER.map((slug) => {
+              const count = products.filter(
+                (p) => !p.isCombo && p.category === slug,
+              ).length;
+              if (count === 0) return null;
+              return (
+                <a
+                  key={slug}
+                  href={`#dept-${slug}`}
+                  className="rounded-full border border-[var(--border)] bg-[var(--surface)] px-3 py-1.5 text-sm font-semibold"
+                >
+                  {categoryName(slug)}
+                </a>
+              );
+            })}
+          </nav>
+        )}
       </section>
 
       {visibleCombos.length > 0 && (
@@ -1588,19 +1607,23 @@
               const group = visibleProducts.filter((p) => p.category === slug);
               if (group.length === 0) return null;
               return (
-                <section key={slug} aria-label={categoryName(slug)} className="mt-8">
+                <section
+                  key={slug}
+                  id={`dept-${slug}`}
+                  aria-label={categoryName(slug)}
+                  className="mt-8 scroll-mt-36"
+                >
                   <div className="flex flex-wrap items-end justify-between gap-2 border-b border-[var(--border)] pb-2">
                     <h2 className="font-designer text-2xl font-bold">{categoryName(slug)}</h2>
                     <p className="text-sm text-[var(--dim)]">
                       {group.length} item{group.length === 1 ? "" : "s"}
                     </p>
                   </div>
-                  <div className="mt-4 grid gap-4 sm:grid-cols-2">
+                  <div className="divide-y divide-[var(--border)]">
                     {group.map((product) => (
-                      <ProductCard
+                      <ProductRow
                         key={product.id}
                         product={product}
-                        categoryName={categoryName(product.category)}
                         qty={quantities[product.id] ?? 0}
                         onQty={(qty) => setQty(product, qty)}
                       />
@@ -1615,12 +1638,11 @@
             <h2 id="products-heading" className="font-designer text-2xl font-bold">
               This week’s prices
             </h2>
-            <div className="mt-4 grid gap-4 sm:grid-cols-2">
+            <div className="mt-2 divide-y divide-[var(--border)]">
               {visibleProducts.map((product) => (
-                <ProductCard
+                <ProductRow
                   key={product.id}
                   product={product}
-                  categoryName={categoryName(product.category)}
                   qty={quantities[product.id] ?? 0}
                   onQty={(qty) => setQty(product, qty)}
                 />
@@ -1775,6 +1797,88 @@
     </article>
   );
 }
+
+// Shop front price-list row (listfix, 2026-12-31): the owners approved
+// the simple price-list style of the sample page Madam was shown — one
+// line per product (bold name, its size/pack note, its price) grouped
+// under the department headings — instead of the old picture cards.
+// The row is fed by exactly the same live product data as the card was:
+// the price shown is pricePence (the price the basket charges); a
+// product with a second printed designer price shows that price struck
+// through beside it, and a product whose price is still Madam's to
+// confirm carries the sample's "Price confirmed when you order" note.
+// The basket controls are the card's own: the same Add button wording
+// and the same Stepper, calling the same onQty. Stock is called out
+// only when it matters (out of stock, or nearly gone). Product photos
+// and videos, the offer explanation box and the allergen block are not
+// part of the plain list; the full allergen information still shows in
+// the basket for every line before checkout, and the card itself is
+// unchanged on the Combos page.
+function ProductRow({
+  product,
+  qty,
+  onQty,
+}: {
+  product: Product;
+  qty: number;
+  onQty: (qty: number) => void;
+}) {
+  const viewRef = useRecordProductView(product.slug);
+  return (
+    <article ref={viewRef} id={`product-${product.slug}`} className="scroll-mt-36 py-3">
+      <div className="flex items-baseline gap-2">
+        <div className="min-w-0">
+          <h3 className="font-display text-base font-bold">{product.name}</h3>
+          {product.description && (
+            <p className="mt-0.5 text-sm text-[var(--dim)]">{product.description}</p>
+          )}
+          {product.priceToConfirm && (
+            <p className="mt-0.5 text-[13px] font-semibold text-[var(--orange)]">
+              Price confirmed when you order
+            </p>
+          )}
+        </div>
+        <span
+          aria-hidden="true"
+          className="min-w-3 flex-1 -translate-y-1 border-b-2 border-dotted border-[var(--border)]"
+        />
+        <p className="whitespace-nowrap text-right font-display text-base font-bold">
+          {product.offerPricePence !== null && (
+            <s className="mr-1.5 text-sm font-normal text-[var(--dim)]">
+              {gbp(product.offerPricePence)}
+            </s>
+          )}
+          {gbp(product.pricePence)}
+        </p>
+      </div>
+      {product.stock <= 5 && (
+        <p className="mt-1 text-[13px]">
+          <StockNote product={product} />
+        </p>
+      )}
+      {qty === 0 ? (
+        <button
+          type="button"
+          onClick={() => onQty(1)}
+          disabled={product.stock <= 0}
+          className="mt-2 rounded-full bg-[var(--accent)] px-4 py-2 font-display text-sm font-bold text-[var(--on-accent)] disabled:opacity-40"
+        >
+          Add to basket — 1 tap
+        </button>
+      ) : (
+        <div className="mt-2 flex items-center justify-between">
+          <span className="text-sm font-semibold">In your basket</span>
+          <Stepper
+            label={`Quantity of ${product.name}`}
+            value={qty}
+            onChange={onQty}
+            max={product.stock}
+          />
+        </div>
+      )}
+    </article>
+  );
+}
 
 function ProductCard({
   product,
PATCHEOF
echo "== PATCH (dry run) =="
patch -p1 --fuzz=0 --batch --dry-run < /tmp/listfix.patch || { echo "LISTFIX-STOP: patch dry run failed — server files differ from the expected baseline; backups kept, nothing changed"; exit 1; }
echo "== PATCH (apply) =="
patch -p1 --fuzz=0 --batch < /tmp/listfix.patch || { echo "LISTFIX-STOP: patch failed mid-apply — restore from the .bak-listfix backups"; exit 1; }
echo "post-patch counts:"
echo -n "ProductRow in client App.tsx (expect 3: definition + 2 listings): "
grep -o "ProductRow" client/src/App.tsx | wc -l
echo -n "function ProductCard still present (expect 1, Combos page): "
grep -o "function ProductCard" client/src/App.tsx | wc -l
echo -n "Price confirmed when you order (expect 2: note + comment): "
grep -o "Price confirmed when you order" client/src/App.tsx | wc -l
echo -n "staging anywhere in client App.tsx (expect 15, unchanged by listfix): "
grep -o "staging" client/src/App.tsx | wc -l
echo -n "decena-staging- in client App.tsx (expect 3, stagefix4 migration block only): "
grep -o "decena-staging-" client/src/App.tsx | wc -l
echo -n "displayCode in client App.tsx (stagefix4 identifier, expect >= 1): "
grep -o "displayCode" client/src/App.tsx | wc -l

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
echo "LISTFIX-DONE"
