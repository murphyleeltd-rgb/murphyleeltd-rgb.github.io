#!/bin/bash
# domainsfix.sh — Decena PART 2 domain switch: serve the shop on
# decenafood.co.uk + www.decenafood.co.uk from murphylee-1
# (prepared 2026-12-30; NOT run anywhere; NOT published).
#
# !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
# GATE — DO NOT RUN THIS SCRIPT until ALL of these are true:
#   1. Madam has given her explicit Part 2 approval for the switch
#      (decenafood.co.uk is HER live customer site; Part 1 approval
#      for live keys did NOT cover this).
#   2. The GoDaddy DNS changes in DNS-CHECKLIST.md (same folder) are
#      DONE: apex A -> 138.199.224.204, www A -> 138.199.224.204.
#      This script re-checks resolution itself and stops with
#      DOMAINFIX-STOP if DNS has not moved.
#   3. decenafood.conf (same folder as this script) has been
#      downloaded to the server alongside this script — the script
#      stops if it cannot find it.
# !!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!
#
# What it does, in order:
#   1. DNS CHECK: decenafood.co.uk and www.decenafood.co.uk must
#      resolve to this server (138.199.224.204). If either does not,
#      DOMAINFIX-STOP and NOTHING is changed.
#   2. BACKUP: an existing /etc/nginx/sites-available/decenafood is
#      copied to decenafood.bak-domainfix first.
#   3. BOOTSTRAP: a temporary HTTP-only site for the two names is
#      installed and nginx reloaded, so certbot's nginx plugin can
#      answer the Let's Encrypt challenge on port 80. (For these few
#      minutes the domain answers with a short holding message.)
#   4. CERTIFICATE: certbot certonly --nginx for BOTH names
#      (certonly, so certbot does not rewrite the mirrored config).
#      If a valid cert already exists it is kept. If certbot fails,
#      the bootstrap site is rolled back (removed, or the backup
#      restored) and the script stops with DOMAINFIX-STOP.
#      The account is registered without an email, exactly how the
#      shop.mleetalk.com certificate was obtained on this server;
#      renewal is by certbot's automatic timer either way.
#   5. INSTALL: decenafood.conf -> sites-available/decenafood,
#      symlinked into sites-enabled, nginx -t, reload. A failed
#      nginx -t triggers the same rollback and DOMAINFIX-STOP.
#   6. SELF-TESTS (real domain names, pinned to this server so the
#      result does not depend on anyone's DNS cache):
#        https://decenafood.co.uk/            expect 200
#        https://www.decenafood.co.uk/        expect 200
#        http://decenafood.co.uk/             expect 301
#        unsigned POST /payments/webhook      expect 400
#        payments module health (127.0.0.1:8323) expect {"ok":true}
#        https://shop.mleetalk.com/           expect 200
#          (proves the existing shop site was not harmed)
#      The https tests also prove the right certificate is served:
#      curl verifies the certificate against the domain name, so a
#      wrong certificate shows up as 000, not 200.
#
# REVERSING THE SWITCH: put the two GoDaddy records back (see
# DNS-CHECKLIST.md, Rollback) and, on the server, remove the
# sites-enabled/decenafood symlink (and sites-available/decenafood),
# then nginx -t && systemctl reload nginx. The Netlify site is never
# touched by this script.
#
# NO secret is printed anywhere in this script's output — only DNS
# answers (public), file names and HTTP codes. DOMAINFIX-DONE at the
# end means every step ran; whether each test passed is what the
# printed codes say — read them.
set -u

SERVER_IP=138.199.224.204
APEX=decenafood.co.uk
WWW=www.decenafood.co.uk
AVAIL=/etc/nginx/sites-available/decenafood
ENABLED=/etc/nginx/sites-enabled/decenafood
CERT_DIR=/etc/letsencrypt/live/$APEX

stop() { echo "DOMAINFIX-STOP: $1"; exit 1; }

reload_nginx() {
  systemctl reload nginx 2>/dev/null || nginx -s reload 2>/dev/null
}

rollback() {
  echo "== ROLLBACK =="
  rm -f "$ENABLED"
  if [ -f "$AVAIL.bak-domainfix" ]; then
    cp "$AVAIL.bak-domainfix" "$AVAIL"
    if [ "$WAS_ENABLED" = "yes" ]; then ln -sf "$AVAIL" "$ENABLED"; fi
    echo "restored the previous decenafood site config from decenafood.bak-domainfix"
  else
    rm -f "$AVAIL"
    echo "removed the decenafood site installed by this run (there was none before it)"
  fi
  if nginx -t; then reload_nginx && echo "nginx reloaded on the rolled-back config"; fi
}

echo "== PRE-CHECKS =="
[ "$(id -u)" = "0" ] || stop "must run as root; nothing changed"
command -v nginx >/dev/null || stop "nginx not found on this server; nothing changed"
command -v certbot >/dev/null || stop "certbot not found on this server; nothing changed"
command -v curl >/dev/null || stop "curl not found on this server; nothing changed"

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
CONF_SRC=""
for c in "$SCRIPT_DIR/decenafood.conf" "./decenafood.conf" "/root/decenafood.conf"; do
  if [ -f "$c" ]; then CONF_SRC="$c"; break; fi
done
[ -n "$CONF_SRC" ] || stop "decenafood.conf not found next to this script (or in the current folder, or /root) — download it alongside domainsfix.sh; nothing changed"
echo "config source: $CONF_SRC"
grep -q "server_name $APEX $WWW;" "$CONF_SRC" || stop "$CONF_SRC does not carry the expected server_name line for $APEX — wrong file; nothing changed"

echo "== DNS CHECK (both names must resolve to $SERVER_IP) =="
resolve_a() {
  if command -v dig >/dev/null; then
    dig +short A "$1" @8.8.8.8 2>/dev/null | grep -E '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' | sort -u
  else
    getent ahostsv4 "$1" 2>/dev/null | awk '{print $1}' | sort -u
  fi
}
for d in "$APEX" "$WWW"; do
  IPS=$(resolve_a "$d" | tr '\n' ' ')
  echo "$d currently resolves to: ${IPS:-nothing found}"
  case " $IPS " in
    *" $SERVER_IP "*) echo "$d: OK — points at this server" ;;
    *) stop "$d does not resolve to $SERVER_IP yet — do the GoDaddy DNS changes in DNS-CHECKLIST.md first and wait for them to show; nothing changed" ;;
  esac
done

echo "== BACKUP =="
WAS_ENABLED=no
if [ -e "$ENABLED" ] || [ -L "$ENABLED" ]; then WAS_ENABLED=yes; fi
if [ -f "$AVAIL" ]; then
  cp "$AVAIL" "$AVAIL.bak-domainfix" && echo "backed up existing $AVAIL to $AVAIL.bak-domainfix"
else
  echo "no existing $AVAIL (first install of the decenafood site)"
fi

echo "== BOOTSTRAP HTTP SITE (only so certbot can verify the names) =="
cat > "$AVAIL" << 'EOF'
server {
    listen 80;
    listen [::]:80;
    server_name decenafood.co.uk www.decenafood.co.uk;
    location / {
        default_type text/plain;
        return 200 "Decena Food Services - the shop is moving to its new home, back in a moment.\n";
    }
}
EOF
ln -sf "$AVAIL" "$ENABLED"
nginx -t || { rollback; stop "nginx -t failed on the bootstrap config — rolled back"; }
reload_nginx || { rollback; stop "nginx reload failed on the bootstrap config — rolled back"; }
echo "bootstrap site live on port 80"

echo "== CERTIFICATE (Let's Encrypt, both names) =="
if [ -f "$CERT_DIR/fullchain.pem" ]; then
  echo "a certificate for $APEX already exists in $CERT_DIR — keeping it"
else
  if certbot certonly --nginx -d "$APEX" -d "$WWW" --non-interactive --agree-tos --register-unsafely-without-email; then
    echo "certificate issued for $APEX and $WWW"
  else
    rollback
    stop "certbot failed — rolled back; no decenafood site was left installed (DNS can be put back per DNS-CHECKLIST.md if needed)"
  fi
fi
[ -f "$CERT_DIR/fullchain.pem" ] || { rollback; stop "no certificate file at $CERT_DIR/fullchain.pem after certbot — rolled back"; }

echo "== INSTALL THE REAL SITE CONFIG =="
cp "$CONF_SRC" "$AVAIL" && echo "installed $CONF_SRC as $AVAIL"
ln -sf "$AVAIL" "$ENABLED"
nginx -t || { rollback; stop "nginx -t failed on the real config — rolled back"; }
reload_nginx || { rollback; stop "nginx reload failed on the real config — rolled back"; }
echo "decenafood site installed and nginx reloaded"

echo "== SELF-TESTS (expect 200 / 200 / 301 / 400 / ok:true / 200) =="
curl -s --max-time 15 -o /dev/null -w "HTTPS-APEX: %{http_code}\n" --resolve "$APEX:443:127.0.0.1" "https://$APEX/"
curl -s --max-time 15 -o /dev/null -w "HTTPS-WWW: %{http_code}\n" --resolve "$WWW:443:127.0.0.1" "https://$WWW/"
curl -s --max-time 15 -o /dev/null -w "HTTP-APEX: %{http_code}\n" --resolve "$APEX:80:127.0.0.1" "http://$APEX/"
curl -s --max-time 15 -o /dev/null -w "WEBHOOK-UNSIGNED: %{http_code}\n" -X POST --resolve "$APEX:443:127.0.0.1" "https://$APEX/payments/webhook" -d '{}'
H=$(curl -s --max-time 15 http://127.0.0.1:8323/health || true)
echo "PAYMENTS-HEALTH: $H"
curl -s --max-time 15 -o /dev/null -w "EXISTING-SHOP shop.mleetalk.com: %{http_code}\n" --resolve "shop.mleetalk.com:443:127.0.0.1" "https://shop.mleetalk.com/"
echo "DOMAINFIX-DONE"
