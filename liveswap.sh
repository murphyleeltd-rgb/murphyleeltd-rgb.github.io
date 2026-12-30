#!/bin/bash
# liveswap.sh — install Madam's LIVE Stripe keys + LIVE webhook secret
# from her capture files into the shop .env. Built 2026-12-30 for the
# console case-flip problem: pasted keys can land with letter case
# inverted (small letters arriving as capitals). This script tries
# each captured value AS IT LANDED and CASE-SWAPPED, validates the
# secret-key candidates against Stripe /v1/balance, and writes ONLY
# the set Stripe accepts (HTTP 200). The publishable key and webhook
# secret get the SAME transform that won for the secret key, because
# the console flip hits every paste the same way. Prefix dash damage
# (sk-live- for sk_live_) is repaired on every candidate, the same as
# livefix.sh. Values are never printed. Captures are deleted after a
# successful write. Ends LIVESWAP-DONE.
set -u
cd /root/decena-shop/shop-app || { echo "LIVESWAP-STOP: no shop dir"; exit 1; }
for f in /tmp/lk.txt /tmp/lp.txt /tmp/lw.txt; do
  [ -s "$f" ] || { echo "LIVESWAP-STOP: missing $f"; exit 1; }
done
RAW_SK=$(tr -d ' \t\r\n' < /tmp/lk.txt)
RAW_PK=$(tr -d ' \t\r\n' < /tmp/lp.txt)
RAW_WH=$(tr -d ' \t\r\n' < /tmp/lw.txt)
swapcase() { printf '%s' "$1" | tr 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz' 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ'; }
fixprefix() {
  printf '%s' "$1" | sed 's/^sk-live-/sk_live_/' | sed 's/^SK-LIVE-/sk_live_/' | sed 's/^pk-live-/pk_live_/' | sed 's/^PK-LIVE-/pk_live_/' | sed 's/^whsec-/whsec_/' | sed 's/^WHSEC-/whsec_/'
}
SK_A=$(fixprefix "$RAW_SK")
SK_B=$(fixprefix "$(swapcase "$RAW_SK")")
WINNER=""
for CAND in "$SK_A" "$SK_B"; do
  case "$CAND" in sk_live_*) ;; *) continue;; esac
  CODE=$(curl -s -o /dev/null -w "%{http_code}" -u "$CAND:" https://api.stripe.com/v1/balance)
  echo "STRIPE-STATUS: $CODE"
  if [ "$CODE" = "200" ]; then WINNER="$CAND"; break; fi
done
if [ -z "$WINNER" ]; then echo "LIVESWAP-STOP: Stripe accepted neither form of the secret key; nothing written"; exit 1; fi
if [ "$WINNER" = "$SK_A" ]; then
  SK="$SK_A"; PK=$(fixprefix "$RAW_PK"); WH=$(fixprefix "$RAW_WH")
  echo "FORM: as-captured"
else
  SK="$SK_B"; PK=$(fixprefix "$(swapcase "$RAW_PK")"); WH=$(fixprefix "$(swapcase "$RAW_WH")")
  echo "FORM: case-swapped"
fi
case "$PK" in pk_live_*) ;; *) echo "LIVESWAP-STOP: publishable key shape wrong; nothing written"; exit 1;; esac
case "$WH" in whsec_*) ;; *) echo "LIVESWAP-STOP: webhook secret shape wrong; nothing written"; exit 1;; esac
SK="$SK" PK="$PK" WH="$WH" python3 - <<'PYEOF'
import os
path = ".env"
lines = open(path).read().splitlines()
vals = {
    "STRIPE_SECRET_KEY": os.environ["SK"],
    "STRIPE_PUBLISHABLE_KEY": os.environ["PK"],
    "STRIPE_WEBHOOK_SECRET": os.environ["WH"],
}
out = []
seen = set()
for line in lines:
    replaced = False
    for key, val in vals.items():
        if line.startswith(key + "="):
            out.append(key + "=" + val)
            seen.add(key)
            replaced = True
            break
    if not replaced:
        out.append(line)
for key, val in vals.items():
    if key not in seen:
        out.append(key + "=" + val)
open(path, "w").write("\n".join(out) + "\n")
print("ENV-WRITTEN")
PYEOF
rm -f /tmp/lk.txt /tmp/lp.txt /tmp/lw.txt
echo "CAPTURES-DELETED"
docker compose up -d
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
echo "LIVESWAP-DONE"
