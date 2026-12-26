import sys
from collections import Counter

ENV_PATH = "/root/mlee-radio/.env"
URL = "wss://mlee-global-radio-97bg756u.livekit.cloud"

def join_parts(path):
    with open(path) as f:
        lines = [ln.strip() for ln in f if ln.strip()]
    if len(lines) < 3:
        return None, len(lines)
    width = Counter(len(x) for x in lines).most_common(1)[0][0]
    same = [x for x in lines if len(x) == width]
    if same:
        lines = same
    out = []
    for i in range(width):
        out.append(Counter(x[i] for x in lines).most_common(1)[0][0])
    return "".join(out), len(lines)

def set_env(name, value):
    try:
        with open(ENV_PATH) as f:
            rows = f.read().splitlines()
    except FileNotFoundError:
        rows = []
    alt = name.replace("_", "-")
    rows = [r for r in rows if not r.startswith(name + "=") and not r.startswith(alt + "=")]
    rows.append(name + "=" + value)
    with open(ENV_PATH, "w") as f:
        f.write("\n".join(rows) + "\n")

set_env("LIVEKIT_URL", URL)
print("URL SET")
for name, path in (("LIVEKIT_API_SECRET", "/root/lkparts.txt"), ("LIVEKIT_API_KEY", "/root/lkkey.txt")):
    try:
        value, n = join_parts(path)
    except FileNotFoundError:
        print(name + ": NO FILE")
        continue
    if value is None:
        print(name + ": NOT ENOUGH COPIES " + str(n))
        continue
    set_env(name, value)
    print(name + ": COPIES USED " + str(n) + " JOINED LENGTH " + str(len(value)))
