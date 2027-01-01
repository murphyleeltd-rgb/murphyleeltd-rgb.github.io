#!/usr/bin/env bash
# keyfix.sh — replace AI Murphy's Stripe secret key on murphylee-1.
# Shows only the LENGTH of the old and new keys, never the values.
# Tests the pasted key against Stripe BEFORE saving it; if Stripe
# rejects it, nothing is changed. Backs up the env file first,
# restarts ai-murphy and health-checks it.
# Ends with KEYFIX-DONE or KEYFIX-STOP.
set -u

ENVF="/root/ai-murphy/ai-murphy.env"

stop() { echo "KEYFIX-STOP: $1"; exit 1; }

[ -f "$ENVF" ] || stop "env file not found"

OLDKEY="$(grep '^STRIPE_SECRET_KEY=' "$ENVF" | head -1 | cut -d= -f2- | tr -d ' \r\n')"
echo "old key length: ${#OLDKEY}"

read -s -p "Paste the new key, then press Enter: " NEWKEY
echo
NEWKEY="$(printf %s "$NEWKEY" | tr -d ' \r\n')"
echo "new key length: ${#NEWKEY}"

case "$NEWKEY" in
  sk_live_*) ;;
  *) stop "that does not start like a live secret key - nothing changed" ;;
esac
[ "${#NEWKEY}" -ge 100 ] || stop "that looks too short for a secret key - nothing changed"

RESP="$(curl -s -u "$NEWKEY:" https://api.stripe.com/v1/balance || true)"
case "$RESP" in
  *'"livemode": true'*|*'"livemode":true'*) echo "Stripe accepted the new key" ;;
  *) printf 'Stripe reply: %s\n' "$RESP" | head -c 300; echo; stop "Stripe did not accept that key - nothing changed" ;;
esac

cp "$ENVF" "$ENVF.bak-$(date +%Y%m%d-%H%M%S)" || stop "backup failed"
echo "backup made"

NEWKEY="$NEWKEY" python3 - "$ENVF" <<'PYEOF'
import os, sys
p = sys.argv[1]
new = os.environ["NEWKEY"].strip()
lines = open(p, encoding="utf-8").read().splitlines()
out = []
done = False
for ln in lines:
    if ln.startswith("STRIPE_SECRET_KEY="):
        out.append("STRIPE_SECRET_KEY=" + new)
        done = True
    else:
        out.append(ln)
if not done:
    out.append("STRIPE_SECRET_KEY=" + new)
open(p, "w", encoding="utf-8").write("\n".join(out) + "\n")
print("env file updated")
PYEOF
[ $? -eq 0 ] || stop "env update failed"
chmod 600 "$ENVF"

systemctl restart ai-murphy || stop "service restart failed"
sleep 2
HEALTH="$(curl -s http://127.0.0.1:8340/health || true)"
echo "health: $HEALTH"
[ "$HEALTH" = '{"ok": true}' ] || stop "health check did not return ok"

echo "KEYFIX-DONE"
