#!/bin/bash
# logcheck.sh — read-only: show the shop container's recent logs and the
# nginx error log, so the webhook 500 error can be seen. Changes nothing.
echo "=== LOGCHECK START ==="
echo "--- container last 40 minutes of logs ---"
docker logs --since 40m shop-app-shop-1 2>&1 | tail -n 120
echo "--- nginx error log (last 20 lines) ---"
tail -n 20 /var/log/nginx/error.log 2>/dev/null
echo "=== LOGCHECK-DONE ==="
