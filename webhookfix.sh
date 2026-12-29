#!/bin/sh
# webhookfix.sh - writes Madam's Stripe TEST webhook signing secret from the
# capture file /tmp/w.txt onto the STRIPE_WEBHOOK_SECRET= line of the shop .env.
# Prints only a match count, never the value. Deletes the capture file.
set -e
W=$(head -n 1 /tmp/w.txt | tr -d ' \t\r')
case "$W" in whsec-*) W="whsec_${W#whsec-}" ;; esac
if [ -z "$W" ]; then echo "EMPTY - STOP"; exit 1; fi
case "$W" in whsec_*) ;; *) echo "NOT-A-WEBHOOK-SECRET - STOP"; exit 1;; esac
echo "LEN: ${#W}"
sed -i "s|^STRIPE_WEBHOOK_SECRET=.*|STRIPE_WEBHOOK_SECRET=$W|" /root/decena-shop/shop-app/.env
chmod 600 /root/decena-shop/shop-app/.env
grep -c "^STRIPE_WEBHOOK_SECRET=whsec_" /root/decena-shop/shop-app/.env
rm -f /tmp/w.txt
echo "WEBHOOKFIX-DONE"
