#!/usr/bin/env python3
"""Majority-vote joiner for the WhatsApp token capture.

Reads /root/tokenparts.txt (several pasted copies of the token, one per
line), takes the most common character at each position across the
copies (repairs single-copy paste corruption such as "_" arriving as
"-"), writes the joined value to /root/token-joined.txt (mode 600) for
the follow-up step, and prints ONLY the joined length. The value is
never printed, logged or shown.
"""
import collections
import os
import sys

SRC = "/root/tokenparts.txt"
DST = "/root/token-joined.txt"


def main():
    with open(SRC, "r", encoding="utf-8", errors="replace") as fh:
        lines = [ln.strip() for ln in fh]
    copies = [ln for ln in lines if ln]
    if len(copies) < 3:
        print("ERROR: need at least 3 copies, found %d" % len(copies))
        return 1
    lengths = collections.Counter(len(c) for c in copies)
    target_len = lengths.most_common(1)[0][0]
    usable = [c for c in copies if len(c) == target_len]
    joined_chars = []
    for pos in range(target_len):
        votes = collections.Counter(c[pos] for c in usable)
        joined_chars.append(votes.most_common(1)[0][0])
    joined = "".join(joined_chars)
    fd = os.open(DST, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as out:
        out.write(joined)
    print("COPIES USED %d" % len(usable))
    print("JOINED LENGTH %d" % len(joined))
    return 0


if __name__ == "__main__":
    sys.exit(main())
