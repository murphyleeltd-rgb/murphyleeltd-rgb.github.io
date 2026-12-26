#!/bin/bash
sed -i /STRIPE-SECRET-KEY/d /root/mlee-radio/.env
python3 /root/keyjoin.py
shred -u /root/keyparts.txt 2>/dev/null || rm -f /root/keyparts.txt
grep -c STRIPE-SECRET-KEY /root/mlee-radio/.env
