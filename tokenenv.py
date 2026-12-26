#!/usr/bin/env python3
"""Write the joined WhatsApp token into the radio .env — never prints the token.

Reads /root/token-joined.txt (produced by tokenjoin.py), then sets in
/root/mlee-radio/.env:
  WHATSAPP_ACCESS_TOKEN=<joined token>
  WHATSAPP_PHONE_NUMBER_ID=1568273243031883
  WHATSAPP_VERIFY_TOKEN=<word from argv[1], if given>
Prints only line names and the token length.
"""
import pathlib
import sys

joined = pathlib.Path("/root/token-joined.txt")
env_path = pathlib.Path("/root/mlee-radio/.env")

if not joined.exists():
    print("NO_JOINED_FILE")
    raise SystemExit(1)
token = joined.read_text().strip()
if len(token) < 50:
    print("TOKEN_TOO_SHORT len=%d" % len(token))
    raise SystemExit(1)

lines = []
if env_path.exists():
    lines = env_path.read_text().splitlines()

def set_key(lines, key, value):
    out, done = [], False
    for ln in lines:
        if ln.startswith(key + "="):
            if not done:
                out.append(key + "=" + value)
                done = True
        else:
            out.append(ln)
    if not done:
        out.append(key + "=" + value)
    return out

lines = set_key(lines, "WHATSAPP_ACCESS_TOKEN", token)
lines = set_key(lines, "WHATSAPP_PHONE_NUMBER_ID", "1568273243031883")
if len(sys.argv) > 1 and sys.argv[1]:
    lines = set_key(lines, "WHATSAPP_VERIFY_TOKEN", sys.argv[1].strip())
env_path.write_text("\n".join(lines) + "\n")
print("ENV_WRITTEN token_len=%d" % len(token))
