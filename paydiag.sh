#!/bin/sh
# paydiag.sh - READ-ONLY diagnosis of the Decena shop payments door (502).
# Prints container state, listening ports, local test codes, log lines and
# .env variable NAMES + key lengths/prefixes only. Never prints a key value.
# Changes nothing.
ENV=/root/decena-shop/shop-app/.env
echo "== CONTAINERS =="
docker ps -a --format '{{.Names}} | {{.Status}} | {{.Ports}}' | grep -iE 'shop|stripe' || echo "none found"
echo "== HOST LISTENERS 8323/8330 =="
ss -ltn | grep -E ':(8323|8330)' || echo "NONE LISTENING"
echo "== LOCAL TEST: shop front 8330 =="
curl -s -o /dev/null -w 'SHOP-8330: %{http_code}\n' http://127.0.0.1:8330/
echo "== LOCAL TEST: payments 8323 webhook =="
curl -s -o /dev/null -w 'PAY-8323: %{http_code}\n' -X POST http://127.0.0.1:8323/payments/webhook -H 'Content-Type: application/json' -d '{}'
echo "== ENV VARIABLE NAMES (names only) =="
grep -o '^[A-Za-z_][A-Za-z0-9_]*' "$ENV" | sort
echo "== KEY SHAPES (prefix + length only) =="
for V in STRIPE_SECRET_KEY STRIPE_WEBHOOK_SECRET STRIPE_PUBLISHABLE_KEY; do
  VAL=$(grep "^$V=" "$ENV" | head -n 1 | cut -d= -f2- | tr -d ' \t\r')
  if [ -z "$VAL" ]; then echo "$V: MISSING"; else
    case "$VAL" in
      sk_test_*) P=sk_test_ ;; sk_live_*) P=sk_live_ ;;
      pk_test_*) P=pk_test_ ;; pk_live_*) P=pk_live_ ;;
      whsec_*) P=whsec_ ;; *) P=OTHER ;;
    esac
    echo "$V: prefix=$P len=${#VAL}"
  fi
done
echo "== SHOP CONTAINER LOG (stripe/payments lines) =="
docker logs --tail 400 shop-app-shop-1 2>&1 | grep -inE 'stripe|8323|webhook|payment|error|fail|refus|listen' | tail -40
echo "== NGINX ERRORS (payments) =="
grep -E '8323|payments' /var/log/nginx/error.log 2>/dev/null | tail -8 || echo "no nginx error log lines"
echo "PAYDIAG-DONE"
