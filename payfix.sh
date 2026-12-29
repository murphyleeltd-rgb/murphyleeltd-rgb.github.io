#!/bin/sh
# payfix.sh - fixes the Decena payments 502 found by paydiag.sh.
# Cause: the shop front listens on 0.0.0.0:8330 (reachable through Docker's
# published port), but the Stripe payment module listens on 127.0.0.1:8323
# INSIDE the container only, so Docker/nginx connections to 8323 are reset.
# Fix: bind the module to 0.0.0.0 inside the container. It stays private:
# docker-compose publishes 8323 to the host's 127.0.0.1 only, and nginx is
# the only public route in. Then rebuild, restart, and self-test.
F=/root/decena-shop/shop-app/runtime/stripe-bridge.ts
echo "== BEFORE =="
grep -n 'server.listen' "$F" || { echo "LISTEN-LINE-NOT-FOUND - STOP"; exit 1; }
sed -i 's/server\.listen(config\.port, "127\.0\.0\.1"/server.listen(config.port, "0.0.0.0"/' "$F"
sed -i 's/payment module listening on 127\.0\.0\.1:/payment module listening on 0.0.0.0:/' "$F"
echo "== AFTER =="
grep -n 'server.listen' "$F"
grep -q 'server.listen(config.port, "0.0.0.0"' "$F" || { echo "EDIT-DID-NOT-LAND - STOP"; exit 1; }
echo "== REBUILD + RESTART =="
cd /root/decena-shop/shop-app && docker compose up -d --build
echo "== WAIT FOR PAYMENTS HEALTH =="
OK=""
for i in $(seq 1 45); do
  H=$(curl -s http://127.0.0.1:8323/health)
  if [ -n "$H" ]; then echo "HEALTH: $H"; OK=1; break; fi
  sleep 2
done
if [ -z "$OK" ]; then echo "HEALTH: NO ANSWER"; fi
echo "== WEBHOOK UNSIGNED TEST (expect 400) =="
curl -s -o /dev/null -w 'WEBHOOK-UNSIGNED: %{http_code}\n' -X POST http://127.0.0.1:8323/payments/webhook -H 'Content-Type: application/json' -d '{}'
echo "== SHOP FRONT TEST (expect 200) =="
curl -s -o /dev/null -w 'SHOP-8330: %{http_code}\n' http://127.0.0.1:8330/
echo "PAYFIX-DONE"
