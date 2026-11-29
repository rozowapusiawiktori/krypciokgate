#!/usr/bin/env bash
# Zmiana NS-ów strefy: usun strefe i utworz ja ponownie (CF przydziela nowa pare NS),
# nastepnie odtworz rekordy DNS i ustawienia. Wypisuje nowe NS-y.
set -euo pipefail

F=/opt/krypciokgate/banita.env
E=$(grep -m1 '^CLOUDFLARE_EMAIL=' "$F" | cut -d= -f2-)
K=$(grep -m1 '^CLOUDFLARE_API_KEY=' "$F" | cut -d= -f2-)
DOMAIN="${1:?podaj domene}"
API=https://api.cloudflare.com/client/v4
H=(-H "X-Auth-Email: $E" -H "X-Auth-Key: $K" -H "Content-Type: application/json")

ZID=$(curl -s "$API/zones?name=$DOMAIN" "${H[@]}" | python3 -c 'import sys,json;r=json.load(sys.stdin);print((r.get("result") or [{}])[0].get("id") or "")')
if [ -z "$ZID" ]; then echo "Brak strefy $DOMAIN"; exit 1; fi
echo "Stara strefa: $ZID"

curl -s "$API/zones/$ZID/dns_records?per_page=100" "${H[@]}" > /tmp/recs.json
python3 - <<'PY' > /tmp/recs.txt
import json
d=json.load(open('/tmp/recs.json'))
for r in d.get('result') or []:
    print(json.dumps({k:r[k] for k in ('type','name','content','proxied','ttl') if k in r}))
PY
echo "Rekordow do odtworzenia: $(wc -l < /tmp/recs.txt)"

# zapamietaj ustawienia
SSL=$(curl -s "$API/zones/$ZID/settings/ssl" "${H[@]}" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("result",{}).get("value","flexible"))')

echo "-- usuwam strefe --"
curl -s -X DELETE "$API/zones/$ZID" "${H[@]}" | head -c 160; echo

echo "-- tworze nowa strefe --"
NEW=$(curl -s -X POST "$API/zones" "${H[@]}" --data "{\"name\":\"$DOMAIN\",\"jump_start\":false}")
NZID=$(echo "$NEW" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("result",{}).get("id") or "")')
if [ -z "$NZID" ]; then echo "Blad tworzenia: $NEW"; exit 1; fi
echo "Nowa strefa: $NZID"

echo "-- odtwarzam rekordy --"
while IFS= read -r line; do
  [ -z "$line" ] && continue
  curl -s -X POST "$API/zones/$NZID/dns_records" "${H[@]}" --data "$line" \
    | python3 -c 'import sys,json;r=json.load(sys.stdin);print("  ", ("OK" if r.get("success") else r.get("errors")))'
done < /tmp/recs.txt

curl -s -X PATCH "$API/zones/$NZID/settings/ssl" "${H[@]}" --data "{\"value\":\"$SSL\"}" > /dev/null
curl -s -X PATCH "$API/zones/$NZID/settings/always_use_https" "${H[@]}" --data '{"value":"on"}' > /dev/null || true
curl -s -X PATCH "$API/zones/$NZID/settings/browser_check" "${H[@]}" --data '{"value":"off"}' > /dev/null || true

echo "-- NOWE NS --"
curl -s "$API/zones/$NZID" "${H[@]}" | python3 -c 'import sys,json;r=json.load(sys.stdin);z=r.get("result",{});print("\n".join(z.get("name_servers") or []));print("STATUS",z.get("status"))'
rm -f /tmp/recs.txt /tmp/recs.json
