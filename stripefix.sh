#!/usr/bin/env bash
# stripefix.sh — AI Murphy checkout fix on murphylee-1.
# The fault: _real_http_post in stripe_client.py used urlopen, which
# RAISES urllib.error.HTTPError on any Stripe error reply (4xx), so
# Stripe's real error message never reached create_checkout_session
# and customers only saw "(HTTPError)".
# This script patches that one function to catch HTTPError and return
# Stripe's status + body, backs up the original file first, compiles,
# restarts the ai-murphy service and health-checks it.
# Prints no secrets. Ends with STRIPEFIX-DONE or STRIPEFIX-STOP.
set -u

F="/root/ai-murphy/app/aimurphy/stripe_client.py"

stop() { echo "STRIPEFIX-STOP: $1"; exit 1; }

[ -f "$F" ] || stop "stripe_client.py not found at $F"

cp "$F" "$F.bak-$(date +%Y%m%d-%H%M%S)" || stop "backup failed"
echo "backup made"

python3 - "$F" <<'PYEOF'
import sys
p = sys.argv[1]
s = open(p, encoding="utf-8").read()
if "urllib.error" in s:
    print("already patched - nothing changed")
    sys.exit(0)
if "import urllib.parse\n" not in s:
    print("STRIPEFIX-STOP: import block not found")
    sys.exit(1)
s = s.replace("import urllib.parse\n",
              "import urllib.error\nimport urllib.parse\n", 1)
old = (
    '    req = urllib.request.Request(url, data=data, headers=headers, method="POST")\n'
    '    with urllib.request.urlopen(req, timeout=timeout) as resp:\n'
    '        return resp.status, resp.read()\n'
)
new = (
    '    req = urllib.request.Request(url, data=data, headers=headers, method="POST")\n'
    '    try:\n'
    '        with urllib.request.urlopen(req, timeout=timeout) as resp:\n'
    '            return resp.status, resp.read()\n'
    '    except urllib.error.HTTPError as exc:\n'
    '        return exc.code, exc.read()\n'
)
if old not in s:
    print("STRIPEFIX-STOP: original function body not found - no change made")
    sys.exit(1)
s = s.replace(old, new, 1)
open(p, "w", encoding="utf-8").write(s)
print("patched")
PYEOF
[ $? -eq 0 ] || stop "patch step failed (original restored from backup is alongside)"

python3 -m py_compile "$F" || stop "patched file does not compile - restore the .bak file"
echo "compiles ok"

systemctl restart ai-murphy || stop "service restart failed"
sleep 2
HEALTH="$(curl -s http://127.0.0.1:8340/health || true)"
echo "health: $HEALTH"
[ "$HEALTH" = '{"ok": true}' ] || stop "health check did not return ok"

echo "STRIPEFIX-DONE"
