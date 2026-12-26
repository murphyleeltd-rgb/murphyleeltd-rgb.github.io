import collections, sys
lines = [l.strip() for l in open('/root/keyparts.txt') if l.strip()]
lines = ['sk_live_' + l[8:] if l.startswith('sk-live-') else l for l in lines]
lines = [l for l in lines if l.startswith('sk_live_')]
if len(lines) < 3:
    print('NOT ENOUGH COPIES:', len(lines)); sys.exit(1)
L = max(len(l) for l in lines)
out = []
for i in range(L):
    chars = [l[i] for l in lines if len(l) > i]
    out.append(collections.Counter(chars).most_common(1)[0][0])
key = ''.join(out)
with open('/root/mlee-radio/.env', 'a') as f:
    f.write('STRIPE-SECRET-KEY=' + key + '\n')
print('COPIES USED:', len(lines))
print('JOINED LENGTH:', len(key))
