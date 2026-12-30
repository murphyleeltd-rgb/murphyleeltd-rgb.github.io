#!/bin/bash
# smtpset.sh — Decena shop GMAIL SMTP SETUP (2026-12-30 night, after
# emailfix went live: the shop gained a real SMTP transport in
# server/src/actions.ts, but no SMTP settings existed in the server
# .env, so the shop kept its staging simulation and no real email
# could leave it).
#
# The owner pastes the Google App Password for decenauk@gmail.com
# into a capture file himself first (the usual sitting discipline:
# open the capture, paste, close it — the value never travels through
# chat and is never shown to anyone):
#
#     tee /tmp/sp.txt        (owner pastes, then Ctrl+C)
#
# Then this script is run. What it does, in order:
#   1. CAPTURE: reads /tmp/sp.txt and strips ALL whitespace (Google
#      shows an app password in spaced groups of 4). If the file is
#      missing, or nothing is left after stripping, or the result is
#      not exactly 16 lowercase letters, it prints SMTPSET-STOP and
#      exits changing NOTHING.
#   2. BACKUP: copies the shop .env to .env.bak-smtpset.
#   3. WRITE: removes any existing SMTP_HOST / SMTP_PORT /
#      SMTP_SECURE / SMTP_USER / SMTP_PASS / SMTP_FROM lines from
#      .env, then appends exactly the Gmail settings:
#        SMTP_HOST=smtp.gmail.com
#        SMTP_PORT=465
#        SMTP_SECURE=true
#        SMTP_USER=decenauk@gmail.com
#        SMTP_PASS=<the stripped app password>
#      SMTP_FROM is deliberately left unset (the shop's own From
#      handling then applies, exactly as emailfix built it).
#   4. Deletes /tmp/sp.txt and unsets the value from memory.
#   5. RESTART + SELF-TESTS: docker compose up -d (the same restart
#      emailfix uses), then the payments health check, the unsigned
#      webhook POST (expect 400) and the shop front (expect 200).
#   6. REAL SMTP PROOF: inside the shop container, using the app's
#      own nodemailer and the container's own environment, it runs
#      transporter.verify() (prints SMTP-AUTH-OK or SMTP-AUTH-FAIL)
#      and then sends ONE real test email from decenauk@gmail.com to
#      decenauk@gmail.com (prints SMTP-TEST-SENT with the mail
#      server's message id, or the honest failure). The proof reads
#      the password from the container environment only — it is never
#      passed on a command line.
#
# NO password or .env value is printed anywhere in this script's
# output — only setting names and set/not-set state. SMTPSET-DONE at
# the end means the settings were written, the shop restarted and
# every test above ran; whether Gmail accepted the sign-in and the
# test email is what the SMTP-AUTH / SMTP-TEST lines say — read them.
set -u
cd /root/decena-shop/shop-app || { echo "SMTPSET-STOP: no shop dir"; exit 1; }

echo "== CAPTURE CHECK (the value itself is never printed) =="
CAP=/tmp/sp.txt
if [ ! -f "$CAP" ]; then echo "SMTPSET-STOP: $CAP not found — the app password capture is missing; nothing changed"; exit 1; fi
PASS=$(tr -d '[:space:]' < "$CAP" | tr 'A-Z' 'a-z')
if [ -z "$PASS" ]; then echo "SMTPSET-STOP: $CAP is empty after removing spaces — nothing changed"; exit 1; fi
if ! [[ "$PASS" =~ ^[a-z]{16}$ ]]; then echo "SMTPSET-STOP: captured value is not exactly 16 lowercase letters after removing spaces (shape error) — nothing changed"; exit 1; fi
echo "capture shape OK: 16 lowercase letters"

echo "== BACKUP =="
[ -f .env ] || { echo "SMTPSET-STOP: no .env in the shop dir — nothing changed"; exit 1; }
cp .env .env.bak-smtpset && echo "backed up .env to .env.bak-smtpset"

echo "== WRITE SMTP SETTINGS (values are never printed) =="
grep -v -E '^(SMTP_HOST|SMTP_PORT|SMTP_SECURE|SMTP_USER|SMTP_PASS|SMTP_FROM)=' .env > .env.smtpset.tmp || true
{
  printf '%s\n' 'SMTP_HOST=smtp.gmail.com'
  printf '%s\n' 'SMTP_PORT=465'
  printf '%s\n' 'SMTP_SECURE=true'
  printf '%s\n' 'SMTP_USER=decenauk@gmail.com'
  printf 'SMTP_PASS=%s\n' "$PASS"
} >> .env.smtpset.tmp
cat .env.smtpset.tmp > .env
rm -f .env.smtpset.tmp
for V in SMTP_HOST SMTP_PORT SMTP_SECURE SMTP_USER SMTP_PASS; do
  if grep -q "^$V=." .env; then echo "$V: set in .env"; else echo "$V: MISSING in .env"; fi
done
if grep -q '^SMTP_FROM=' .env; then echo "SMTP_FROM: still present in .env (unexpected)"; else echo "SMTP_FROM: unset (as intended)"; fi

echo "== DELETE CAPTURE =="
rm -f "$CAP" && echo "deleted $CAP"
unset PASS

echo "== RESTART =="
docker compose up -d
echo "== WAIT FOR PAYMENTS HEALTH =="
for i in $(seq 1 30); do
  H=$(curl -s http://127.0.0.1:8323/health || true)
  echo "try $i: $H"
  case "$H" in *true*) break;; esac
  sleep 2
done
echo "== WEBHOOK UNSIGNED TEST (expect 400) =="
curl -s -o /dev/null -w "WEBHOOK-UNSIGNED: %{http_code}\n" -X POST http://127.0.0.1:8323/payments/webhook -d '{}'
echo "== SHOP FRONT TEST (expect 200) =="
curl -s -o /dev/null -w "SHOP-8330: %{http_code}\n" http://127.0.0.1:8330/

echo "== SMTP PROOF (inside the shop container, using its own nodemailer + environment; credentials are never printed) =="
docker compose exec -T shop bun -e '
import nodemailer from "nodemailer";
const t = nodemailer.createTransport({
  host: process.env.SMTP_HOST,
  port: Number(process.env.SMTP_PORT),
  secure: String(process.env.SMTP_SECURE).toLowerCase() === "true",
  auth: { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS },
  connectionTimeout: 15000,
  greetingTimeout: 15000,
  socketTimeout: 20000,
});
const code = (e) => String((e && e.code) || "ERROR").replace(/[^A-Za-z0-9_-]/g, "");
let ok = true;
try {
  await t.verify();
  console.log("SMTP-AUTH-OK");
} catch (e) {
  ok = false;
  console.log("SMTP-AUTH-FAIL (" + code(e) + ")");
}
if (ok) {
  try {
    const info = await t.sendMail({
      from: process.env.SMTP_USER,
      to: process.env.SMTP_USER,
      subject: "Decena Shop email test",
      text: "This is a test email from the Decena shop server. It proves the shop can now send real email through the Decena Gmail account — the same route order confirmations and receipts use. No action is needed.",
    });
    console.log("SMTP-TEST-SENT " + (info.messageId || "(no message id returned)"));
  } catch (e) {
    console.log("SMTP-TEST-FAIL (" + code(e) + ")");
  }
} else {
  console.log("SMTP-TEST-FAIL (not attempted — the sign-in check failed)");
}
t.close();
' || echo "SMTP-PROOF: could not run inside the container — the SMTP-AUTH / SMTP-TEST lines above are missing, so real sending is NOT proven"
echo "SMTPSET-DONE"
