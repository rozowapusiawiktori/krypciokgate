#!/usr/bin/env bash
# Wymuszenie nowej pary NS: usun strefe, poczekaj az zniknie, utworz ponownie.
# Cloudflare przydziela wtedy inna losowa pare NS.
set -uo pipefail

F=/opt/krypciokgate/banita.env
E=$(grep -m1 '^CLOUDFLARE_EMAIL=' "$F" | cut -d= -f2-)
K=$(grep -m1 '^CLOUDFLARE_API_KEY=' "$F" | cut -d= -f2-)
DOMAIN="${1:?podaj domene}"
API=https://api.cloudflare.com/client/v4
H=(-H "X-Auth-Email: $E" -H "X-Auth-Key: $K" -H "Content-Type: application/json")

zone_id() { curl -s "$API/zones?name=$DOMAIN" "${H[@]}" | python3 -c 'import sys,json;r=json.load(sys.stdin);print((r.get("result") or [{}])[0].get("id") or "")'; }
zone_ns()  { curl -s "$API/zones/$(zone_id)" "${H[@]}" | python3 -c 'import sys,json;z=json.load(sys.stdin).get("result",{});print(" ".join(z.get("name_servers") or []))'; }

OLD_NS=$(zone_ns)
ZID=$(zone_id)
[ -z "$ZID" ] && { echo "Brak strefy $DOMAIN"; exit 1; }
echo "ID=$ZID  NS=$OLD_NS"

curl -s "$API/zones/$ZID/dns_records?per_page=100" "${H[@]}" > /tmp/r.json
python3 -c "
import json
for r in json.load(open('/tmp/r.json')).get('result') or []:
    print(json.dumps({k:r[k] for k in ('type','name','content','proxied','ttl') if k in r}))
" > /tmp/r.txt
SSL=$(curl -s "$API/zones/$ZID/settings/ssl" "${H[@]}" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("result",{}).get("value","flexible"))')
echo "Rekordow: $(wc -l < /tmp/r.txt)  SSL=$SSL"

# 1. usun wszystkie rekordy
curl -s "$API/zones/$ZID/dns_records?per_page=100" "${H[@]}" | python3 -c "
import sys,json
for r in json.load(sys.stdin).get('result') or []: print(r['id'])
" | while read -r rid; do curl -s -X DELETE "$API/zones/$ZID/dns_records/$rid" "${H[@]}" > /dev/null; done

# 2. usun strefe i czekaj az zniknie
curl -s -X DELETE "$API/zones/$ZID" "${H[@]}" | head -c 120; echo
for i in $(seq 1 20); do [ -z "$(zone_id)" ] && break; sleep 2; done
echo "Strefa usunieta (po ${i}x2s)"

# 3. utworz od nowa
sleep 3
NEW=$(curl -s -X POST "$API/zones" "${H[@]}" --data "{\"name\":\"$DOMAIN\",\"jump_start\":false}")
NZID=$(echo "$NEW" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("result",{}).get("id") or "")')
[ -z "$NZID" ] && { echo "BLAD: $NEW"; exit 1; }
echo "Nowa strefa: $NZID"

while IFS= read -r line; do
  [ -z "$line" ] && continue
  curl -s -X POST "$API/zones/$NZID/dns_records" "${H[@]}" --data "$line" \
    | python3 -c 'import sys,json;r=json.load(sys.stdin);print("  rekord:", "OK" if r.get("success") else r.get("errors"))'
done < /tmp/r.txt

curl -s -X PATCH "$API/zones/$NZID/settings/ssl" "${H[@]}" --data "{\"value\":\"$SSL\"}" > /dev/null
curl -s -X PATCH "$API/zones/$NZID/settings/browser_check" "${H[@]}" --data '{"value":"off"}' > /dev/null

NEW_NS=$(curl -s "$API/zones/$NZID" "${H[@]}" | python3 -c 'import sys,json;print(" ".join(json.load(sys.stdin).get("result",{}).get("name_servers") or []))')
echo "STARE_NS=$OLD_NS"
echo "NOWE_NS=$NEW_NS"
[ "$OLD_NS" = "$NEW_NS" ] && echo "UWAGA: NS bez zmian" || echo "OK: NS zmienione"
rm -f /tmp/r.txt /tmp/r.json
