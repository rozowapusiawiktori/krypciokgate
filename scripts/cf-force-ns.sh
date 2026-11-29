#!/usr/bin/env bash
# Wymuszenie innej pary NS: usuwa strefe, czeka na pelne wyczyszczenie,
# tworzy ponownie i porownuje NS. Powtarza, az NS beda inne niz wyjsciowe.
set -uo pipefail

F=/opt/krypciokgate/banita.env
E=$(grep -m1 '^CLOUDFLARE_EMAIL=' "$F" | cut -d= -f2-)
K=$(grep -m1 '^CLOUDFLARE_API_KEY=' "$F" | cut -d= -f2-)
DOMAIN="${1:?podaj domene}"
API=https://api.cloudflare.com/client/v4
if printf '%s' "$K" | grep -q '^cfat_'; then
	H=(-H "Authorization: Bearer $K" -H "Content-Type: application/json")
else
	H=(-H "X-Auth-Email: $E" -H "X-Auth-Key: $K" -H "Content-Type: application/json")
fi

zone_id() { curl -s "$API/zones?name=$DOMAIN" "${H[@]}" | python3 -c 'import sys,json;r=json.load(sys.stdin);print((r.get("result") or [{}])[0].get("id") or "")'; }
zone_ns()  { local z; z=$(zone_id); [ -z "$z" ] && { echo ""; return; }; curl -s "$API/zones/$z" "${H[@]}" | python3 -c 'import sys,json;print(" ".join(json.load(sys.stdin).get("result",{}).get("name_servers") or []))'; }

ZID=$(zone_id)
[ -z "$ZID" ] && { echo "Brak strefy $DOMAIN"; exit 1; }
OLD_NS=$(zone_ns)
echo "ID=$ZID  NS=$OLD_NS"

curl -s "$API/zones/$ZID/dns_records?per_page=100" "${H[@]}" | python3 -c "
import sys,json
for r in json.load(sys.stdin).get('result') or []:
    print(json.dumps({k:r[k] for k in ('type','name','content','proxied','ttl') if k in r}))
" > /tmp/r.txt
SSL=$(curl -s "$API/zones/$ZID/settings/ssl" "${H[@]}" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("result",{}).get("value","flexible"))')
echo "Rekordow: $(wc -l < /tmp/r.txt)  SSL=$SSL"

NEW_NS=""
for try in 1 2 3 4 5; do
	echo "--- proba $try ---"
	# usun rekordy i strefe
	curl -s "$API/zones/$ZID/dns_records?per_page=100" "${H[@]}" | python3 -c "
import sys,json
for r in json.load(sys.stdin).get('result') or []: print(r['id'])
" | while read -r rid; do curl -s -X DELETE "$API/zones/$ZID/dns_records/$rid" "${H[@]}" > /dev/null; done
	curl -s -X DELETE "$API/zones/$ZID" "${H[@]}" > /dev/null
	for _ in $(seq 1 30); do [ -z "$(zone_id)" ] && break; sleep 2; done
	sleep 20
	NZID=$(curl -s -X POST "$API/zones" "${H[@]}" --data "{\"name\":\"$DOMAIN\"}" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("result",{}).get("id") or "")')
	[ -z "$NZID" ] && { echo "blad tworzenia"; continue; }
	sleep 3
	NEW_NS=$(curl -s "$API/zones/$NZID" "${H[@]}" | python3 -c 'import sys,json;print(" ".join(json.load(sys.stdin).get("result",{}).get("name_servers") or []))')
	echo "nowe NS: $NEW_NS"
	ZID=$NZID
	[ "$NEW_NS" != "$OLD_NS" ] && [ -n "$NEW_NS" ] && break
done

echo "--- odtwarzam rekordy ---"
while IFS= read -r line; do
	[ -z "$line" ] && continue
	curl -s -X POST "$API/zones/$ZID/dns_records" "${H[@]}" --data "$line" \
		| python3 -c 'import sys,json;r=json.load(sys.stdin);print("  rekord:", "OK" if r.get("success") else r.get("errors"))'
done < /tmp/r.txt

curl -s -X PATCH "$API/zones/$ZID/settings/ssl" "${H[@]}" --data "{\"value\":\"$SSL\"}" > /dev/null
curl -s -X PATCH "$API/zones/$ZID/settings/browser_check" "${H[@]}" --data '{"value":"off"}' > /dev/null

echo "STARE_NS=$OLD_NS"
echo "NOWE_NS=$NEW_NS"
[ "$OLD_NS" = "$NEW_NS" ] && echo "UWAGA: NS bez zmian" || echo "OK: NS zmienione"
rm -f /tmp/r.txt
