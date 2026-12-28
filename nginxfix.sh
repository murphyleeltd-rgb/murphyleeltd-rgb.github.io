#!/bin/bash
# Decena shop: put shop.mleetalk.com live on murphylee-1 (nginx + HTTPS cert).
# Prepared by Shagun 2026-12-28. Safe to re-run.
set -e
CONF=/root/decena-shop/nginx/decena-shop-proof.conf

echo "STEP 1: fill in the real subdomain"
sed -i 's/shop\.PROOF-SUBDOMAIN\.EXAMPLE/shop.mleetalk.com/g' "$CONF"
grep -c 'shop.mleetalk.com' "$CONF"

echo "STEP 2: temporary HTTP-only site for the certificate check"
mkdir -p /var/www/html
cat > /etc/nginx/sites-available/decena-shop-temp <<'EOF'
server {
    listen 80;
    listen [::]:80;
    server_name shop.mleetalk.com;
    location /.well-known/acme-challenge/ { root /var/www/html; }
    location / {
        proxy_pass http://127.0.0.1:8330;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
EOF
ln -sf /etc/nginx/sites-available/decena-shop-temp /etc/nginx/sites-enabled/decena-shop-temp
nginx -t
systemctl reload nginx

echo "STEP 3: get the HTTPS certificate"
certbot certonly --webroot -w /var/www/html -d shop.mleetalk.com --non-interactive --agree-tos -m murphyleeltd@gmail.com

echo "STEP 4: install the full HTTPS site"
cp "$CONF" /etc/nginx/sites-available/decena-shop
ln -sf /etc/nginx/sites-available/decena-shop /etc/nginx/sites-enabled/decena-shop
rm -f /etc/nginx/sites-enabled/decena-shop-temp
nginx -t
systemctl reload nginx

echo "NGINXFIX-DONE"
