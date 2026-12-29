#!/bin/sh
# keyfix.sh - repairs the shop's Stripe TEST keys in the shop .env.
# The console paste bent the underscore in each key prefix into a dash
# (sk-test- instead of sk_test_). This script fixes the prefix of the
# secret and publishable keys, proves the repaired secret key against
# Stripe BEFORE writing anything, and only then writes both keys back.
# It prints only a status code and KEYFIX-DONE. Never prints a key value.
ENV=/root/decena-shop/shop-app/.env
K=$(grep '^STRIPE_SECRET_KEY=' "$ENV" | head -n 1 | cut -d= -f2- | tr -d ' \t\r')
PLINE=$(grep -i 'publishable' "$ENV" | head -n 1)
PNAME=$(printf '%s' "$PLINE" | cut -d= -f1)
P=$(printf '%s' "$PLINE" | cut -d= -f2- | tr -d ' \t\r')
case "$K" in
  sk-test-*) K2="sk_test_${K#sk-test-}" ;;
  sk_test_*) K2="$K" ;;
  *) echo "SK-UNKNOWN - STOP"; exit 1 ;;
esac
CODE=$(curl -s -o /dev/null -w '%{http_code}' -u "$K2:" https://api.stripe.com/v1/balance)
echo "STRIPE-STATUS: $CODE"
if [ "$CODE" != "200" ]; then echo "NOT-WRITING - STOP"; exit 1; fi
sed -i "s|^STRIPE_SECRET_KEY=.*|STRIPE_SECRET_KEY=$K2|" "$ENV"
case "$P" in
  pk-test-*) P2="pk_test_${P#pk-test-}"
    sed -i "s|^$PNAME=.*|$PNAME=$P2|" "$ENV"
    echo "PK: FIXED" ;;
  pk_test_*) echo "PK: ALREADY-GOOD" ;;
  "") echo "PK: NOT-FOUND" ;;
  *) echo "PK: OTHER - LEFT-ALONE" ;;
esac
echo "KEYFIX-DONE"
