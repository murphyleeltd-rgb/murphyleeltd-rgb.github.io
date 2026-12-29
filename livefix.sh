#!/bin/bash
# livefix.sh — install Madam's LIVE Stripe keys + LIVE webhook secret
# from her own capture files into the shop .env, validate the live
# secret against Stripe BEFORE writing anything, restart, self-test.
# Captures (pasted by Madam herself, one at a time):
#   /tmp/lk.txt  live secret key       (sk_live_...)
#   /tmp/lp.txt  live publishable key  (pk_live_...)
#   /tmp/lw.txt  live webhook secret   (whsec_...)
# Console paste can bend "_" into "-", so the prefixes are repaired the
# same way as the test keys. Values are never printed. Captures are
# deleted. Ends LIVEFIX-DONE.
set -u
cd /root/decena-shop/shop-app || { echo "LIVEFIX-STOP: no shop dir"; exit 1; }
for f in /tmp/lk.txt /tmp/lp.txt /tmp/lw.txt; do
  [ -s "$f" ] || { echo "LIVEFIX-STOP: missing $f"; exit 1; }
done
SK=$(tr -d ' \t\r\n' < /tmp/lk.txt | sed 's/^sk-live-/sk_live_/')
PK=$(tr -d ' \t\r\n' < /tmp/lp.txt | sed 's/^pk-live-/pk_live_/')
WH=$(tr -d ' \t\r\n' < /tmp/lw.txt | sed 's/^whsec-/whsec_/')
case "$SK" in sk_live_*) ;; *) echo "LIVEFIX-STOP: secret key shape wrong"; exit 1;; esac
case "$PK" in pk_live_*) ;; *) echo "LIVEFIX-STOP: publishable key shape wrong"; exit 1;; esac
case "$WH" in whsec_*) ;; *) echo "LIVEFIX-STOP: webhook secret shape wrong"; exit 1;; esac
CODE=$(curl -s -o /dev/null -w "%{http_code}" -u "$SK:" https://api.stripe.com/v1/balance)
echo "STRIPE-STATUS: $CODE"
if [ "$CODE" != "200" ]; then echo "LIVEFIX-STOP: Stripe did not accept the live secret key; nothing written"; exit 1; fi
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
echo "LIVEFIX-DONE"
