#!/bin/sh
# keycheck.sh - tests the shop's Stripe TEST keys from the shop .env against
# Stripe itself. Prints only the secret key length, which prefix pattern each
# key matches, and Stripe's HTTP status. Never prints a key value.
ENV=/root/decena-shop/shop-app/.env
K=$(grep '^STRIPE_SECRET_KEY=' "$ENV" | head -n 1 | cut -d= -f2- | tr -d ' \t\r')
P=$(grep -i 'publishable' "$ENV" | head -n 1 | cut -d= -f2- | tr -d ' \t\r')
if [ -z "$K" ]; then echo "NO-SECRET-KEY - STOP"; exit 1; fi
echo "KEYLEN: ${#K}"
case "$K" in
  sk_test_*) echo "SK-PREFIX: GOOD" ;;
  sk-test-*) echo "SK-PREFIX: MANGLED" ;;
  *) echo "SK-PREFIX: OTHER" ;;
esac
case "$P" in
  pk_test_*) echo "PK-PREFIX: GOOD" ;;
  pk-test-*) echo "PK-PREFIX: MANGLED" ;;
  "") echo "PK: NOT-FOUND" ;;
  *) echo "PK-PREFIX: OTHER" ;;
esac
CODE=$(curl -s -o /dev/null -w '%{http_code}' -u "$K:" https://api.stripe.com/v1/balance)
echo "STRIPE-STATUS: $CODE"
echo "KEYCHECK-DONE"
