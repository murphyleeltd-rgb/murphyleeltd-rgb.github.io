#!/bin/bash
# Decena shop: put Madam's pasted Stripe test keys into .env
# The owner pastes each key into a plain capture file first:
#   cat > /tmp/k.txt   (paste secret key, Enter, Ctrl+D)
#   cat > /tmp/p.txt   (paste publishable key, Enter, Ctrl+D)
# This script reads those files and writes the values onto the
# STRIPE_SECRET_KEY= and STRIPE_PUBLISHABLE_KEY= lines of .env.
# It prints prefixes and counts only, never a full key.
set -e
cd /root/decena-shop/shop-app
k=$(tr -d '[:space:]' < /tmp/k.txt)
p=$(tr -d '[:space:]' < /tmp/p.txt)
if [ -z "$k" ] || [ -z "$p" ]; then
  echo "MISSING KEY - one of the pasted files is empty"
  exit 1
fi
sed -i "s|^STRIPE_SECRET_KEY=.*|STRIPE_SECRET_KEY=$k|" .env
sed -i "s|^STRIPE_PUBLISHABLE_KEY=.*|STRIPE_PUBLISHABLE_KEY=$p|" .env
chmod 600 .env
echo "secret line now starts with:"
grep -o "^STRIPE_SECRET_KEY=sk" .env || echo "secret prefix NOT found"
echo "publishable line now starts with:"
grep -o "^STRIPE_PUBLISHABLE_KEY=pk" .env || echo "publishable prefix NOT found"
echo "webhook line still empty (1 means yes):"
grep -c "^STRIPE_WEBHOOK_SECRET=$" .env
rm -f /tmp/k.txt /tmp/p.txt
echo "DONE"
