#!/usr/bin/env python3
"""Rebuild the WhatsApp token from the pasted copies in /root/tokenparts.txt.

The console flips letter case on paste, so copies arrive case-inverted.
Take the copies of the most common length, find the character positions
where they disagree, and try every combination at those positions (and the
case-swapped form of each) against the Graph API. Writes the first valid
token to /root/token-joined.txt (mode 600).
Prints only status words and counts - never the token itself.
"""
import itertools
import json
import os
import sys
import urllib.request
from collections import Counter

SRC = "/root/tokenparts.txt"
DST = "/root/token-joined.txt"
MAX_DISAGREE = 5


def load_copies():
    import re

    with open(SRC, "r", errors="replace") as fh:
        lines = [re.sub(r"[^A-Za-z0-9]", "", ln) for ln in fh]
    return [ln for ln in lines if len(ln) >= 50]


def modal_group(copies):
    by_len = Counter(len(c) for c in copies)
    best_len = by_len.most_common(1)[0][0]
    return [c for c in copies if len(c) == best_len]


def candidates(group):
    base = list(group[0])
    disagree = []
    for i in range(len(base)):
        chars = sorted({c[i] for c in group})
        if len(chars) > 1:
            disagree.append((i, chars))
    if len(disagree) > MAX_DISAGREE:
        return None, len(disagree)
    pools = [chars for _, chars in disagree]
    seen = set()
    out = []
    for combo in itertools.product(*pools):
        cand = base[:]
        for (i, _), ch in zip(disagree, combo):
            cand[i] = ch
        s = "".join(cand)
        for form in (s, s.swapcase()):
            if form not in seen:
                seen.add(form)
                out.append(form)
    return out, len(disagree)


def check(token):
    req = urllib.request.Request(
        "https://graph.facebook.com/v21.0/me",
        headers={"Authorization": "Bearer " + token},
    )
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            data = json.loads(resp.read().decode("utf-8", "replace"))
        return bool(data.get("id"))
    except Exception:
        return False


def main():
    if not os.path.exists(SRC):
        print("NO_FILE")
        return 1
    copies = load_copies()
    if len(copies) < 1:
        print("TOO_FEW_COPIES found=%d" % len(copies))
        return 1
    for c in copies:
        for form in (c, c.swapcase()):
            if check(form):
                with open(DST, "w") as fh:
                    fh.write(form + "\n")
                os.chmod(DST, 0o600)
                print(
                    "TOKEN_OK copies=%d diffs=0 tried_len=%d"
                    % (len(copies), len(form))
                )
                return 0
    group = modal_group(copies)
    cands, ndis = candidates(group)
    if cands is None:
        print("TOO_MANY_DIFFS diffs=%d copies=%d" % (ndis, len(group)))
        return 1
    for cand in cands:
        if check(cand):
            with open(DST, "w") as fh:
                fh.write(cand + "\n")
            os.chmod(DST, 0o600)
            print(
                "TOKEN_OK copies=%d diffs=%d tried_len=%d"
                % (len(group), ndis, len(cand))
            )
            return 0
    print("TOKEN_INVALID copies=%d diffs=%d" % (len(group), ndis))
    return 1


if __name__ == "__main__":
    sys.exit(main())
