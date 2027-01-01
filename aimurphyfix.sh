#!/usr/bin/env bash
# aimurphyfix.sh — put the public name aimurphy.mleetalk.com in front of
# the AI Murphy service on murphylee-1 (127.0.0.1:8340), with a padlock.
# Pattern follows the Decena domain switch (domainsfix.sh): prove the
# service locally, add the nginx name, then the Let's Encrypt padlock,
# then verify over https. Ends with AIMURPHYFIX-DONE, or stops with
# AIMURPHYFIX-STOP and the reason.
set -u

NAME="aimurphy.mleetalk.com"
IP="138.199.224.204"
SITE="/etc/nginx/sites-available/ai-murphy"
LINK="/etc/nginx/sites-enabled/ai-murphy"

stop() { echo "AIMURPHYFIX-STOP: $1"; exit 1; }

echo "== PRE-CHECK: DNS for $NAME =="
RESOLVED="$(getent hosts "$NAME" | awk '{print $1}' | head -n1)"
echo "resolved: ${RESOLVED:-<nothing>}"
[ "$RESOLVED" = "$IP" ] || stop "DNS does not point at this server yet (got '${RESOLVED:-nothing}')"

echo "== PRE-CHECK: service on 127.0.0.1:8340 =="
curl -sf http://127.0.0.1:8340/health >/dev/null || stop "ai-murphy service not healthy on 8340"
echo "service healthy"

echo "== WRITE HTTP SITE =="
cat > "$SITE" <<'EOF'
server {
    listen 80;
    listen [::]:80;

    server_name aimurphy.mleetalk.com;

    location / {
        proxy_pass http://127.0.0.1:8340;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    # Stripe webhook: the app verifies the signature against the RAW
    # body, so nginx passes the body through untouched.
    location = /webhook {
        proxy_pass http://127.0.0.1:8340;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header Stripe-Signature $http_stripe_signature;
        proxy_request_buffering off;
    }
}
EOF
ln -sf "$SITE" "$LINK"
nginx -t || { rm -f "$LINK"; stop "nginx config test failed"; }
systemctl reload nginx || service nginx reload || stop "nginx reload failed"
echo "http site live"

echo "== PADLOCK (certbot) =="
if [ -f "/etc/letsencrypt/live/$NAME/fullchain.pem" ]; then
  echo "certificate already exists - skipping issue"
else
  certbot --nginx -d "$NAME" --non-interactive --agree-tos -m murphyleeltd@gmail.com || stop "certbot failed"
fi
nginx -t || stop "nginx config test failed after certbot"
systemctl reload nginx || service nginx reload || stop "nginx reload failed after certbot"

echo "== VERIFY =="
sleep 2
HEALTH="$(curl -s "https://$NAME/health" || true)"
echo "https health: $HEALTH"
[ "$HEALTH" = '{"ok": true}' ] || stop "https health check did not return ok"
HOME_CODE="$(curl -s -o /dev/null -w '%{http_code}' "https://$NAME/")"
echo "https home: $HOME_CODE"
[ "$HOME_CODE" = "200" ] || stop "https home not 200"
WH_CODE="$(curl -s -o /dev/null -w '%{http_code}' -X POST "https://$NAME/webhook")"
echo "https webhook unsigned: $WH_CODE (expect 400)"
[ "$WH_CODE" = "400" ] || stop "webhook unsigned test not 400"
echo "AIMURPHYFIX-DONE"
